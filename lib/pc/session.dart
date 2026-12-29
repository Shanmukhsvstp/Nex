import 'dart:async';
import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:xml/xml.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'speaker.dart' if (dart.library.js_interop) 'web_speaker.dart';

const maxFileBytes = 25 * 1024 * 1024;
typedef Line = ({String kind, String content});
typedef Approval = ({String id, String text});

Uri pcAddress(String address) {
  final parts = address.trim().split('.');
  if (parts.length != 4 ||
      parts.any(
        (s) =>
            !RegExp(r'^(0|[1-9][0-9]{0,2})$').hasMatch(s) || int.parse(s) > 255,
      )) {
    throw const FormatException(
      'Enter your PC’s Wi-Fi or Tailscale IPv4 address.',
    );
  }
  final a = int.parse(parts[0]), b = int.parse(parts[1]);
  if (!(a == 10 ||
      a == 127 ||
      a == 192 && b == 168 ||
      a == 172 && b >= 16 && b <= 31 ||
      a == 100 && b >= 64 && b <= 127)) {
    throw const FormatException('Use a private Wi-Fi or Tailscale address.');
  }
  return Uri(scheme: 'http', host: address.trim(), port: 8765);
}

class PcSession extends ChangeNotifier {
  final _speaker = PcSpeaker();
  final lines = <Line>[];
  final _approvals = <String, Timer>{};
  final pending = <Approval>[];
  String status = 'Offline';
  bool ready = false, sending = false, replying = false;
  String? micMode;
  bool get handsFreeActive => micMode == 'live' && _stream != null;
  final voiceLevel = ValueNotifier<double>(0);
  Timer? _decay;

  void _meter(Uint8List bytes) {
    if (_closed) return;
    final pcm = ByteData.sublistView(bytes);
    int peak = 0;
    for (int i = 0; i + 1 < bytes.length; i += 8) {
      final magnitude = pcm.getInt16(i, Endian.little).abs();
      if (magnitude > peak) peak = magnitude;
    }
    final level = (peak / 12000).clamp(0.0, 1.0);
    if (level <= voiceLevel.value) return;
    voiceLevel.value = level;
    _decay ??= Timer.periodic(const Duration(milliseconds: 50), (timer) {
      voiceLevel.value *= .74;
      if (voiceLevel.value < .02) {
        voiceLevel.value = 0;
        timer.cancel();
        _decay = null;
      }
    });
  }

  int _epoch = 0, _capture = 0, _audio = 0;
  Timer? _retry, _handshake;
  http.Client? _client;
  WebSocketChannel? _socket;
  Uri? _base;
  String? _token;
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _stream;
  Future<void> _playback = Future.value();
  bool _closed = false, _merge = false;
  bool get paired => _base != null;
  void _update() {
    if (!_closed) notifyListeners();
  }

  void pair(Uri base, String token) {
    disconnect();
    _base = base;
    _token = token;
    _connect();
  }

  Future<void> _connect() async {
    final epoch = ++_epoch;
    final base = _base!;
    final client = _client = http.Client();
    status = 'Connecting…';
    _update();
    try {
      final request = http.Request('GET', base.resolve('/health'))
        ..followRedirects = false;
      final health = await _request(request, client);
      if (epoch != _epoch) return;
      if (health['ok'] != true || health['ready'] != true) {
        _lost(epoch, 'PC paused');
        return;
      }
      final socket = _socket = WebSocketChannel.connect(
        base.replace(scheme: 'ws', path: '/ws'),
      );
      _handshake = Timer(
        const Duration(seconds: 10),
        () => _lost(epoch, 'Connection timed out'),
      );
      socket.stream.listen(
        (event) {
          if (epoch != _epoch) return;
          try {
            _receive(event);
          } catch (_) {
            _lost(epoch, 'Invalid server message');
          }
        },
        onError: (_) => _lost(epoch, 'Connection lost'),
        onDone: () => _lost(
          epoch,
          socket.closeCode == 4401 ? 'Token rejected' : 'Connection lost',
          retry: socket.closeCode != 4401,
        ),
      );
      await socket.ready;
      if (epoch == _epoch) socket.sink.add(jsonEncode({'token': _token}));
    } on _Denied {
      _lost(epoch, 'Token rejected', retry: false);
    } catch (_) {
      _lost(epoch, 'PC unreachable');
    }
  }

  Future<Map<String, dynamic>> _request(
    http.BaseRequest request,
    http.Client client,
  ) async {
    request.headers['Authorization'] = 'Bearer $_token';
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(Duration(seconds: request.method == 'GET' ? 8 : 90));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw _Denied();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const FormatException();
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  void _lost(int epoch, String reason, {bool retry = true}) {
    if (epoch != _epoch) return;
    _reset();
    status = retry ? '$reason · Retrying…' : reason;
    if (retry) {
      _retry = Timer(const Duration(seconds: 5), _connect);
    } else {
      _token = null;
      _base = null;
    }
    _update();
  }

  void _reset() {
    ++_epoch;
    _handshake?.cancel();
    _retry?.cancel();
    ready = sending = replying = _merge = false;
    stopMic();
    _flush();
    _client?.close();
    _client = null;
    _socket?.sink.close();
    _socket = null;
    for (final timer in _approvals.values) {
      timer.cancel();
    }
    _approvals.clear();
    pending.clear();
  }

  void disconnect() {
    _reset();
    _token = null;
    _base = null;
    status = 'Offline';
    lines.clear();
    _update();
  }

  void _send(Map<String, dynamic> frame) {
    if (ready) _socket!.sink.add(jsonEncode(frame));
  }

  void _receive(dynamic event) {
    if (event is List<int>) {
      if (!ready || event.isEmpty || event.length.isOdd) return;
      final generation = _audio;
      _playback = _playback
          .then((_) async {
            if (generation == _audio) {
              final chunk = Uint8List.fromList(event);
              _meter(chunk);
              await _speaker.play(chunk);
            }
          })
          .catchError((_) {
            if (generation == _audio) {
              status = 'Audio playback unavailable';
              _update();
            }
          });
      return;
    }
    final data = jsonDecode(event as String) as Map<String, dynamic>;
    final type = data['type'];
    if (!ready && type != 'ready') return;
    switch (type) {
      case 'ready':
        if (data['mic_rate'] != 16000 || data['voice_rate'] != 44100) {
          _lost(_epoch, 'Unsupported audio format', retry: false);
          return;
        }
        _handshake?.cancel();
        ready = true;
        status = 'Connected';
      case 'user':
        final text = data['text'] as String;
        if (lines.isEmpty || lines.last != (kind: 'user', content: text)) {
          lines.add((kind: 'user', content: text));
        }
        _merge = false;
        replying = true;
      case 'text':
      case 'show':
        final text = data['text'] as String;
        final previous = _merge && lines.isNotEmpty && lines.last.kind == type
            ? lines.removeLast().content
            : '';
        lines.add((kind: type as String, content: previous + text));
        _merge = replying = true;
      case 'canvas':
        final old = data['add'] == true
            ? lines.where((x) => x.kind == 'canvas').lastOrNull?.content
            : null;
        final svg = data['svg'] as String;
        final view = data['view'] ?? '0 0 800 600';
        if (!RegExp(r'^[0-9 .,-]+$').hasMatch(view)) return;
        final document = old == null
            ? '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$view" fill="#e8e8ef">$svg</svg>'
            : '${old.substring(0, old.length - 6)}$svg</svg>';
        if (document.length > 500000 ||
            RegExp(
              r'<!|<image|<script|<foreignObject|https?://(?!www.w3.org/2000/svg)|data:|href\s*=',
              caseSensitive: false,
            ).hasMatch(document)) {
          return;
        }
        try {
          final parsed = XmlDocument.parse(document);
          if (parsed.descendants.whereType<XmlElement>().any(
            (element) =>
                const {
                  'image',
                  'script',
                  'foreignobject',
                }.contains(element.name.local.toLowerCase()) ||
                element.attributes.any(
                  (attr) => attr.name.local.toLowerCase() == 'href',
                ),
          )) {
            return;
          }
        } on XmlException {
          return;
        }
        if (old != null) {
          lines.removeAt(lines.lastIndexWhere((x) => x.kind == 'canvas'));
        }
        lines.add((kind: 'canvas', content: document));
      case 'confirm':
        final id = data['id'] as String;
        if (_approvals.containsKey(id)) return;
        pending.add((id: id, text: data['text'] as String));
        _approvals[id] = Timer(
          const Duration(seconds: 30),
          () => answer(id, false),
        );
      case 'stop_audio':
        _flush();
      case 'done':
        _merge = replying = false;
      case 'error':
        lines.add((kind: 'error', content: data['message'] as String));
        _merge = replying = false;
      default:
        return;
    }
    _update();
  }

  void answer(String id, bool yes) {
    if (!_approvals.containsKey(id)) return;
    _approvals.remove(id)!.cancel();
    pending.removeWhere((x) => x.id == id);
    _send({'type': 'confirm', 'id': id, 'yes': yes});
    _update();
  }

  Future<bool> send(String text, List<XFile> files) async {
    if (!ready || sending || text.trim().isEmpty && files.isEmpty) return false;
    final epoch = _epoch;
    sending = true;
    _update();
    try {
      final ids = <String>[];
      for (final file in files) {
        if (await file.length() > maxFileBytes) {
          if (epoch == _epoch) status = 'File too large · 25 MB maximum';
          return false;
        }
      }
      for (final file in files) {
        if (epoch != _epoch) return false;
        final request = http.MultipartRequest('POST', _base!.resolve('/files'))
          ..followRedirects = false;
        final size = await file.length();
        if (epoch != _epoch) return false;
        request.files.add(
          http.MultipartFile(
            'file',
            file.openRead(),
            size,
            filename: file.name,
          ),
        );
        final response = await _request(request, _client!);
        ids.add(response['id'] as String);
      }
      if (epoch != _epoch) return false;
      _send({'type': 'text', 'text': text, 'files': ids});
      lines.add((
        kind: 'user',
        content: text.isNotEmpty ? text : files.map((f) => f.name).join(', '),
      ));
      _merge = false;
      replying = true;
      status = 'Connected';
      return true;
    } catch (_) {
      if (epoch == _epoch) status = 'Send failed · Draft kept';
      return false;
    } finally {
      if (epoch == _epoch) {
        sending = false;
        _update();
      }
    }
  }

  void _flush() {
    _audio++;
    _playback = _playback.then((_) => _speaker.stop()).catchError((_) {});
  }

  void clearTranscript() {
    lines.clear();
    _merge = false;
    _update();
  }

  void interrupt() {
    _flush();
    _send({'type': 'interrupt'});
  }

  Future<void> startMic(String mode) async {
    if (!ready || micMode != null) return;
    final id = ++_capture;
    micMode = mode;
    _update();
    final mic = _recorder = AudioRecorder();
    try {
      if (!await mic.hasPermission()) throw StateError('Permission denied');
      if (id != _capture) return;
      final stream = await mic.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          numChannels: 1,
          sampleRate: 16000,
          echoCancel: true,
          noiseSuppress: true,
        ),
      );
      if (id != _capture) return;
      _send({'type': 'mic_start', 'mode': mode});
      _stream = stream.listen(
        (chunk) {
          if (id == _capture && ready) {
            _meter(chunk);
            _socket!.sink.add(chunk);
          }
        },
        onError: (_) => stopMic(),
        onDone: stopMic,
      );
      _update();
    } catch (_) {
      if (id == _capture) {
        status = 'Microphone unavailable';
        stopMic();
      }
    }
  }

  void stopMic() {
    ++_capture;
    final mic = _recorder;
    if (mic == null) return;
    _recorder = null;
    if (_stream != null && ready) _send({'type': 'mic_stop'});
    _stream?.cancel();
    _stream = null;
    mic.dispose();
    micMode = null;
    _update();
  }

  @override
  void dispose() {
    _closed = true;
    _decay?.cancel();
    voiceLevel.dispose();
    disconnect();
    super.dispose();
  }
}

class _Denied implements Exception {}

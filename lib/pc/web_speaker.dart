import 'dart:typed_data';
import 'dart:js_interop';
import 'dart:math';
import 'package:web/web.dart' as web;

class PcSpeaker {
  web.AudioContext? _context;
  double _next = 0;
  Future<void> play(Uint8List pcm) async {
    final ctx = _context ??= web.AudioContext();
    final data = ByteData.sublistView(pcm);
    final buffer = ctx.createBuffer(1, pcm.length ~/ 2, 44100);
    final samples = buffer.getChannelData(0).toDart;
    for (int i = 0; i < samples.length; i++) {
      samples[i] = data.getInt16(i * 2, Endian.little) / 32768;
    }
    final source = ctx.createBufferSource()..buffer = buffer;
    source.connect(ctx.destination);
    _next = max(_next, ctx.currentTime);
    source.start(_next);
    _next += buffer.duration;
  }

  Future<void> stop() async {
    _next = 0;
    final old = _context;
    _context = null;
    if (old != null) await old.close().toDart;
  }
}

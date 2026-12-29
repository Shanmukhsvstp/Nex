import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex/pc/session.dart';

Future<void> waitFor(PcSession pc, bool Function() condition) async {
  if (condition()) return;
  final done = Completer<void>();
  void changed() {
    if (condition() && !done.isCompleted) done.complete();
  }

  pc.addListener(changed);
  try {
    await done.future.timeout(const Duration(seconds: 5));
  } finally {
    pc.removeListener(changed);
  }
}

void main() {
  test('accept only private PC addresses and Tailscale', () {
    for (final address in [
      '192.168.0.1',
      '10.8.0.7',
      '172.31.255.254',
      '100.80.1.25',
    ]) {
      expect(pcAddress(address).port, 8765);
    }
    for (final address in [
      '8.8.8.8',
      '100.128.0.1',
      '10.2.3.500',
      '127.0.0.1@foo',
      'http://10.0.0.1',
    ]) {
      expect(() => pcAddress(address), throwsFormatException);
    }
  });

  test(
    'HTTP health, upload, socket authentication, streaming and consent',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final pc = PcSession();
      addTearDown(() async {
        pc.dispose();
        await server.close(force: true);
      });
      final frames = StreamController<Map>();
      final messages = StreamIterator(frames.stream);
      late WebSocket socket;
      server.listen((req) async {
        if (req.uri.path == '/ws') {
          socket = await WebSocketTransformer.upgrade(req);
          socket.listen((event) => frames.add(jsonDecode(event as String)));
          return;
        }
        expect(req.headers.value('authorization'), 'Bearer example');
        if (req.uri.path == '/health') {
          req.response.write('{"ok":true,"ready":true}');
        } else {
          expect(req.uri.path, '/files');
          final body = await utf8.decoder.bind(req).join();
          expect(body, contains('name="file"'));
          expect(body, contains('file bytes'));
          req.response.write('{"id":"42","name":"x.txt"}');
        }
        await req.response.close();
      });
      pc.pair(Uri.parse('http://127.0.0.1:${server.port}'), 'example');
      expect(await messages.moveNext(), true);
      expect(messages.current, {'token': 'example'});
      socket.add('{"type":"ready","mic_rate":16000,"voice_rate":44100}');
      await waitFor(pc, () => pc.ready);
      final file = XFile.fromData(
        Uint8List.fromList(utf8.encode('file bytes')),
        name: 'x.txt',
      );
      expect(await pc.send('hello', [file]), true);
      expect(await messages.moveNext(), true);
      expect(messages.current, {
        'type': 'text',
        'text': 'hello',
        'files': ['42'],
      });
      for (final frame in [
        {'type': 'user', 'text': 'hello'},
        {'type': 'text', 'text': 'Answer '},
        {'type': 'text', 'text': 'here'},
        {'type': 'say', 'text': 'hidden'},
        {'type': 'show', 'text': '**info**'},
        {'type': 'canvas', 'svg': '<circle/>'},
        {'type': 'canvas', 'svg': '<rect/>', 'add': true},
        {'type': 'confirm', 'id': 'a', 'text': 'Proceed?'},
        {'type': 'done'},
      ]) {
        socket.add(jsonEncode(frame));
      }
      await waitFor(pc, () => !pc.replying);
      expect(pc.lines.map((l) => l.kind), ['user', 'text', 'show', 'canvas']);
      expect(pc.lines[1].content, 'Answer here');
      expect(pc.lines.last.content, contains('<circle/><rect/>'));
      expect(pc.pending.single.id, 'a');
      pc.answer('a', false);
      expect(await messages.moveNext(), true);
      expect(messages.current, {'type': 'confirm', 'id': 'a', 'yes': false});
      pc.interrupt();
      expect(await messages.moveNext(), true);
      expect(messages.current, {'type': 'interrupt'});
      await socket.close(4401);
      await waitFor(pc, () => !pc.ready);
      expect(pc.status, 'Token rejected');
      await messages.cancel();
      await frames.close();
    },
    timeout: const Timeout(Duration(seconds: 15)),
  );
}

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:crypto/crypto.dart';
import 'package:nex/voice/download.dart';

void main() {
  test(
    'corrupt download is discarded, retry succeeds and offline startup reuses verified file',
    () async {
      final dir = await Directory.systemTemp.createTemp('voice');
      addTearDown(() => dir.delete(recursive: true));
      final target = File('${dir.path}/model');
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      int hits = 0;
      final data = [1, 2, 3];
      server.listen((request) {
        request.response.add(++hits == 1 ? [0] : data);
        request.response.close();
      });
      final port = server.port;
      final updates = <String>[];
      Future<void> run() => installModel(
        target,
        updates.add,
        url: 'http://127.0.0.1:$port/model',
        hash: sha256.convert(data).toString(),
      );
      await expectLater(run(), throwsFormatException);
      expect(dir.listSync(), isEmpty);
      await run();
      expect(await target.readAsBytes(), data);
      expect(updates.last, 'Verifying voice model…');
      await server.close();
      await run();
      expect(hits, 2);
    },
  );
}

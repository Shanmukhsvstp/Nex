import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

const modelHash =
    '0d92ee34668d8eb24a02df4e7869fd4bde661220a137e045f29e4a0c85eb4004';
const modelUrl =
    'https://huggingface.co/MCplayer/voxblink2_samresnet100_ft/'
    'resolve/main/models/voxblink2_samresnet100_ft/avg_model.onnx';

Future<File> modelFile() async =>
    File('${(await getApplicationSupportDirectory()).path}/$modelHash.onnx');

Future<bool> _valid(String path, String hash) => Isolate.run(
  () async =>
      (await sha256.bind(File(path).openRead()).first).toString() == hash,
);

Future<void> installModel(
  File target,
  void Function(String) report, {
  String url = modelUrl,
  String hash = modelHash,
}) async {
  if (await target.exists()) {
    report('Verifying voice model…');
    if (await _valid(target.path, hash)) return;
    await target.delete();
  }
  final part = File('${target.path}.part');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    report('Downloading voice model · 201 MB');
    final request = await client
        .getUrl(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Model unavailable');
    }
    int received = 0, last = -1;
    final sink = part.openWrite();
    try {
      await sink.addStream(
        response.timeout(const Duration(seconds: 25)).map((chunk) {
          received += chunk.length;
          if (received > 230000000) {
            throw const FormatException('Oversized model');
          }
          final mb = received ~/ 1000000;
          if (mb != last) {
            last = mb;
            report('Downloading voice model · $mb / 201 MB');
          }
          return chunk;
        }),
      );
    } finally {
      await sink.close();
    }
    report('Verifying voice model…');
    if (!await _valid(part.path, hash)) {
      throw const FormatException('Checksum mismatch');
    }
    await part.rename(target.path);
  } finally {
    client.close(force: true);
    if (await part.exists()) await part.delete();
  }
}

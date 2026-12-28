import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data' show Float32List;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:onnxruntime_v2/onnxruntime_v2.dart';

import 'features.dart';
import 'speaker.dart';

const modelPath = 'assets/voice/avg_model.onnx';
const modelHash =
    '0d92ee34668d8eb24a02df4e7869fd4bde661220a137e045f29e4a0c85eb4004';

/// A single isolate owns all native handles for the life of the call screen.
class VoiceEngine {
  Future<SendPort>? _worker;

  Future<SendPort> _start() async {
    final assets = await AssetManifest.loadFromAssetBundle(rootBundle);
    if (!assets.listAssets().contains(modelPath)) {
      throw StateError('Model missing from bundle');
    }
    final startup = ReceivePort();
    try {
      await Isolate.spawn(
        _run,
        (startup.sendPort, RootIsolateToken.instance!),
        onError: startup.sendPort,
        onExit: startup.sendPort,
      );
      final result = await startup.first;
      if (result is! SendPort) throw StateError('Voice model unavailable');
      return result;
    } finally {
      startup.close();
    }
  }

  Future<void> prepare() async {
    await (_worker ??= _start());
  }

  Future<Sample?> extract(Float32List audio) async {
    final port = await (_worker ??= _start());
    final response = ReceivePort();
    try {
      port.send((response.sendPort, audio));
      final result = await response.first.timeout(const Duration(seconds: 45));
      if (result is String) throw StateError(result);
      return result as Sample?;
    } finally {
      response.close();
    }
  }

  Future<void> dispose() async {
    try {
      (await _worker)?.send(null);
    } catch (_) {
      // Startup failed before a session was available.
    }
  }
}

Future<OrtSession> _load(OrtSessionOptions options) async {
  final data = await BackgroundIsolateBinaryMessenger.instance.send(
    'flutter/assets',
    ByteData.sublistView(utf8.encode(modelPath)),
  );
  if (data == null ||
      sha256.convert(Uint8List.sublistView(data)).toString() != modelHash) {
    throw StateError('Voice model checksum mismatch');
  }
  return OrtSession.fromBuffer(Uint8List.sublistView(data), options);
}

Future<void> _run((SendPort, RootIsolateToken) init) async {
  final (parent, token) = init;
  BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  OrtEnv.instance.init();
  final options = OrtSessionOptions()..setIntraOpNumThreads(2);
  final inbox = ReceivePort();
  OrtSession? session;
  try {
    session = await _load(options);
    final bank = FilterBank();
    parent.send(inbox.sendPort);
    await for (final message in inbox) {
      if (message == null) break;
      final (reply, pcm) = message as (SendPort, Float32List);
      try {
        final features = bank.extract(pcm);
        reply.send(features == null ? null : infer(session, features));
      } catch (_) {
        reply.send('Could not analyze speech');
      }
    }
  } finally {
    inbox.close();
    session?.release();
    options.release();
    OrtEnv.instance.release();
  }
}

Sample infer(OrtSession session, Float32List features) {
  final input = OrtValueTensor.createTensorWithDataList(features, [
    1,
    features.length ~/ bins,
    bins,
  ]);
  final options = OrtRunOptions();
  List<OrtValue?> outputs = [];
  try {
    final timer = Stopwatch()..start();
    outputs = session.run(options, {session.inputNames.single: input});
    timer.stop();
    final vector = (outputs.single!.value as List).single as List;
    return (
      embedding: normalize(vector.cast<double>()),
      latency: timer.elapsed,
    );
  } finally {
    for (final value in outputs) {
      value?.release();
    }
    options.release();
    input.release();
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:record/record.dart';

import 'device.dart';
import 'download.dart';
import 'engine.dart';
import 'features.dart';
import 'speaker.dart';

VoiceDevice? createDevice() =>
    Platform.isAndroid || Platform.isIOS ? MobileDevice() : null;

class MobileDevice implements VoiceDevice, VoiceInstaller {
  @override
  Future<void> install(void Function(String) report) async {
    if (Platform.isAndroid) await installModel(await modelFile(), report);
  }

  static const _key = 'nex.voxblink2.v1';
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  final _auth = LocalAuthentication();
  final _engine = VoiceEngine();
  final _mic = AudioRecorder();

  @override
  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Verify your identity for Nex',
        biometricOnly: true,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Float32List?> read() async {
    final data = await _storage.read(key: _key);
    if (data == null) return null;
    return normalize(Float32List.sublistView(base64Decode(data)));
  }

  @override
  Future<void> save(Float32List profile) => _storage.write(
    key: _key,
    value: base64Encode(Uint8List.sublistView(profile)),
  );

  @override
  Future<void> prepare() async {
    if (!await _mic.hasPermission()) {
      throw const VoiceError('Allow microphone access in device settings.');
    }
  }

  @override
  Future<Sample?> listen(int seconds, void Function(double) progress) async {
    final bytes = Uint8List(seconds * sampleRate * 2);
    var offset = 0;
    final opening = _mic.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
      ),
    );
    final stream = await opening.timeout(
      const Duration(seconds: 8),
      onTimeout: () {
        unawaited(stop().catchError((_) {}));
        throw const VoiceError(
          'Microphone did not start. Close other recording apps and retry.',
        );
      },
    );
    try {
      await for (final chunk in stream.timeout(const Duration(seconds: 3))) {
        final n = chunk.length.clamp(0, bytes.length - offset);
        bytes.setRange(offset, offset + n, chunk);
        offset += n;
        progress(offset / bytes.length);
        if (offset == bytes.length) break;
      }
    } finally {
      await _mic.stop().timeout(const Duration(seconds: 4));
    }
    if (offset < bytes.length) {
      throw const VoiceError('Recording interrupted. Try again.');
    }
    final pcm = Float32List(offset ~/ 2);
    final view = ByteData.sublistView(bytes);
    for (int i = 0; i < pcm.length; i++) {
      pcm[i] = view.getInt16(2 * i, Endian.little) / 32768;
    }
    try {
      await _engine.prepare();
    } on TimeoutException {
      throw const VoiceError('Voice model took too long to load. Try again.');
    } catch (_) {
      throw const VoiceError(
        'Could not load the voice model. Check free storage and retry.',
      );
    }
    return _engine.extract(pcm);
  }

  @override
  Future<void> stop() async {
    if (await _mic.isRecording()) await _mic.stop();
  }

  @override
  Future<void> dispose() async {
    await _engine.dispose();
    await _mic.dispose();
  }
}

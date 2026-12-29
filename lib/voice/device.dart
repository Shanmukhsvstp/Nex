import 'dart:typed_data';
import 'speaker.dart';

abstract interface class VoiceDevice {
  Future<bool> authenticate();
  Future<Float32List?> read();
  Future<void> save(Float32List profile);
  Future<void> prepare();
  Future<Sample?> listen(int seconds, void Function(double) progress);
  Future<void> stop();
  Future<void> dispose();
}

class VoiceError implements Exception {
  const VoiceError(this.message);
  final String message;
}

abstract interface class VoiceInstaller {
  Future<void> install(void Function(String) report);
}

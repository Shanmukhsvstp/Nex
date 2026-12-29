import 'dart:typed_data';
import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';

class PcSpeaker {
  bool _active = false;
  Future<void> play(Uint8List pcm) async {
    if (!_active) {
      await FlutterPcmSound.setup(
        sampleRate: 44100,
        channelCount: 1,
        iosAudioCategory: IosAudioCategory.playAndRecord,
      );
      _active = true;
    }
    await FlutterPcmSound.feed(
      PcmArrayInt16(bytes: ByteData.sublistView(Uint8List.fromList(pcm))),
    );
  }

  Future<void> stop() async {
    if (_active) {
      _active = false;
      await FlutterPcmSound.release();
    }
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'session.dart';

/// The Android service keeps the existing Flutter session alive. It never
/// starts a microphone, stores credentials or reconnects on its own.
class CompanionBackground {
  CompanionBackground(this.pc);
  final PcSession pc;
  static const channel = MethodChannel('nex/companion');
  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String _mode = 'off';
  bool _attached = false;
  bool get streaming => supported && _mode == 'live' && pc.handsFreeActive;

  void attach() {
    if (!supported) return;
    _attached = true;
    channel.setMethodCallHandler((event) async {
      switch (event.method) {
        case 'disconnect':
          pc.disconnect();
        case 'mute':
          pc.stopMic();
        case 'unavailable':
          _failed();
      }
    });
    pc.addListener(_sync);
  }

  void _failed() {
    if (!_attached) return;
    _mode = 'off';
    pc.stopMic();
    pc.status = 'Background session unavailable';
  }

  void _sync() {
    final next = !pc.paired
        ? 'off'
        : pc.handsFreeActive
        ? 'live'
        : 'chat';
    if (next == _mode) return;
    _mode = next;
    _apply(next);
  }

  Future<void> _apply(String mode) async {
    try {
      await channel.invokeMethod<void>(mode);
    } on PlatformException {
      if (_mode == mode && mode != 'off') _failed();
    } on MissingPluginException {
      _mode = 'off';
    }
  }

  void dispose() {
    if (!_attached) return;
    _attached = false;
    pc.removeListener(_sync);
    channel.setMethodCallHandler(null);
    if (_mode != 'off') _apply('off');
  }
}

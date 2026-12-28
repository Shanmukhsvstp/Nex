import 'dart:async';
import 'package:flutter/foundation.dart';

import 'device.dart';
import 'speaker.dart';

enum Phase {
  checking,
  call,
  preparing,
  listening,
  setup,
  recording,
  saving,
  paused,
}

class Call extends ChangeNotifier {
  Call(this.device);
  final VoiceDevice device;
  Phase phase = Phase.checking;
  bool verified = false;
  bool _biometric = false;
  Float32List? _profile;
  bool get enrolled => _profile != null;
  Verification? result;
  String? message;
  double progress = 0;
  final _samples = <Float32List>[];
  int get take => _samples.length + 1;
  int _epoch = 0;
  bool get calibrating =>
      phase == Phase.setup || phase == Phase.recording || phase == Phase.saving;

  void _show(Phase next, [String? info]) {
    phase = next;
    message = info;
    notifyListeners();
  }

  // Invalidate pending microphone, model and biometric results on navigation.
  Future<int> _interrupt() async {
    final id = ++_epoch;
    if (phase == Phase.recording || phase == Phase.listening) {
      await device.stop();
    }
    return id;
  }

  Future<void> check({bool setup = false}) async {
    final id = await _interrupt();
    if (id != _epoch) return;
    _show(Phase.checking);
    final ok = await device.authenticate();
    if (id != _epoch) return;
    verified = _biometric = ok;
    result = null;
    try {
      final profile = await device.read();
      if (id != _epoch) return;
      _profile = profile;
    } catch (_) {
      if (id == _epoch) _show(Phase.call, 'Could not read your saved voice.');
      return;
    }
    if (ok && (setup || !enrolled)) {
      _samples.clear();
      _show(Phase.setup);
    } else if (!ok && enrolled) {
      await listen();
    } else {
      _show(
        Phase.call,
        setup && !ok
            ? 'Verify with device biometrics to set up your voice.'
            : null,
      );
    }
  }

  Future<void> listen() async {
    final id = ++_epoch;
    _show(Phase.preparing);
    try {
      await device.prepare();
      while (id == _epoch) {
        _show(Phase.listening);
        final sample = await device.listen(4, (_) {});
        if (id != _epoch) return;
        if (sample == null) continue;
        result = compare(sample, _profile!);
        if (result!.speaker == Speaker.owner) {
          verified = true;
          _show(Phase.call, 'Voice verified');
          return;
        }
      }
    } catch (e) {
      if (id == _epoch) _show(Phase.call, _error(e));
    }
  }

  String _error(Object e) =>
      e is VoiceError ? e.message : 'Voice check unavailable. Try again.';

  Future<void> record() async {
    if (!_biometric || phase != Phase.setup) return;
    final id = ++_epoch;
    progress = 0;
    _show(Phase.recording);
    try {
      await device.prepare();
      if (id != _epoch) return;
      final sample = await device.listen(6, (value) {
        if (id == _epoch) {
          progress = value;
          notifyListeners();
        }
      });
      if (id != _epoch) return;
      if (sample == null) {
        _show(Phase.setup, 'Not enough speech. Try this recording again.');
        return;
      }
      _samples.add(sample.embedding);
      if (_samples.length < enrollmentCount) {
        _show(Phase.setup);
        return;
      }
      _show(Phase.saving);
      final profile = centroid(_samples);
      await device.save(profile);
      if (id != _epoch) return;
      _profile = profile;
      _samples.clear();
      _show(Phase.call, 'Voice profile saved on this device');
    } catch (e) {
      if (id != _epoch) return;
      if (_samples.length == enrollmentCount) _samples.removeLast();
      _show(Phase.setup, _error(e));
    }
  }

  Future<void> cancel() async {
    final id = await _interrupt();
    if (id != _epoch) return;
    _samples.clear();
    _show(Phase.call);
  }

  void pause() {
    unawaited(_interrupt());
    _samples.clear();
    verified = _biometric = false;
    result = null;
    _show(Phase.paused);
  }

  @override
  void dispose() {
    _epoch++;
    unawaited(device.dispose());
    super.dispose();
  }
}

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'voice_mark.dart';

/// Local preflight only. No file or network connection is opened.
class MicTest extends StatefulWidget {
  const MicTest({super.key});
  @override
  State<MicTest> createState() => _MicTestState();
}

class _MicTestState extends State<MicTest> with WidgetsBindingObserver {
  final mic = AudioRecorder();
  StreamSubscription<Uint8List>? subscription;
  String status = 'Requesting microphone…';
  double level = 0;
  bool muted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    start();
  }

  Future<void> start() async {
    try {
      final allowed = await mic.hasPermission();
      if (!mounted) return;
      if (!allowed) {
        setState(() => status = 'Allow microphone access, then try again.');
        return;
      }
      final stream = await mic.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          numChannels: 1,
          sampleRate: 16000,
        ),
      );
      if (!mounted) return;
      subscription = stream.listen((bytes) {
        if (!mounted || muted || bytes.length < 2) return;
        final pcm = ByteData.sublistView(bytes);
        double energy = 0;
        for (int i = 0; i + 1 < bytes.length; i += 2) {
          final x = pcm.getInt16(i, Endian.little) / 32768;
          energy += x * x;
        }
        setState(() => level = min(1, sqrt(energy / (bytes.length ~/ 2)) * 8));
      }, onError: (_) => failed());
      setState(() => status = 'Speak to check your input');
    } catch (_) {
      failed();
    }
  }

  void failed() {
    if (mounted) {
      setState(
        () => status = 'Microphone unavailable. Check your permissions.',
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    mic.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    try {
      if (muted) {
        await mic.resume();
      } else {
        await mic.pause();
      }
      if (mounted) {
        setState(() {
          muted = !muted;
          level = 0;
        });
      }
    } catch (_) {
      failed();
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Microphone test', textAlign: TextAlign.center),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VoiceMark(size: 150, level: level),
        LinearProgressIndicator(
          value: level,
          borderRadius: BorderRadius.circular(6),
        ),
        const SizedBox(height: 20),
        Text(muted ? 'Muted' : status, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        const Text('Local only · No audio saved', textAlign: TextAlign.center),
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actions: [
      if (subscription != null)
        IconButton.filledTonal(
          tooltip: muted ? 'Unmute' : 'Mute',
          onPressed: toggle,
          icon: Icon(muted ? Icons.mic_off_outlined : Icons.mic_none),
        ),
      IconButton.filled(
        tooltip: 'End test',
        onPressed: () => Navigator.pop(context),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xffc52d45),
          foregroundColor: Colors.white,
        ),
        icon: const Icon(Icons.call_end),
      ),
    ],
  );
}

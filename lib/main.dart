import 'package:flutter/material.dart';

import 'voice/call.dart';
import 'voice/device.dart';
import 'voice/stub.dart' if (dart.library.io) 'voice/mobile.dart';
import 'home.dart';

void main() => runApp(const NexApp());

class NexApp extends StatefulWidget {
  const NexApp({super.key, this.device});
  final VoiceDevice? device;

  @override
  State<NexApp> createState() => _NexAppState();
}

class _NexAppState extends State<NexApp> with WidgetsBindingObserver {
  Call? call;

  @override
  void initState() {
    super.initState();
    final device = widget.device ?? createDevice();
    if (device == null) return;
    WidgetsBinding.instance.addObserver(this);
    call = Call(device)..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      call!.install();
      call!.check();
    });
  }

  void _refresh() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) call!.pause();
    if (state == AppLifecycleState.resumed && call!.phase == Phase.paused) {
      call!.check();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    call?.dispose();
    super.dispose();
  }

  ThemeMode _mode = ThemeMode.system;

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: const Color(0xff755bea),
          brightness: brightness,
        ).copyWith(
          primary: Color(dark ? 0xffc6b8ff : 0xff6143cc),
          surface: Color(dark ? 0xff0d0e18 : 0xfff7f6fd),
        );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nex',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    themeMode: _mode,
    home: Home(
      call: call,
      switchTheme: (dark) =>
          setState(() => _mode = dark ? ThemeMode.light : ThemeMode.dark),
    ),
  );
}

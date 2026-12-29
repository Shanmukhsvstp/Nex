import 'package:flutter/material.dart';
import 'brand.dart';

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

class _NexAppState extends State<NexApp> {
  Call? call;

  @override
  void initState() {
    super.initState();
    final device = widget.device ?? createDevice();
    if (device == null) return;
    call = Call(device)..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      call!.install();
      call!.check();
    });
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    call?.dispose();
    super.dispose();
  }

  ThemeMode _mode = ThemeMode.system;

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors =
        ColorScheme.fromSeed(
          seedColor: nexBlue,
          brightness: brightness,
        ).copyWith(
          primary: dark ? nexBlue : const Color(0xff255f95),
          surface: dark ? nexBlack : const Color(0xfff5f9ff),
          secondaryContainer: Color(dark ? 0xff20364e : 0xffdcecff),
          onSecondaryContainer: Color(dark ? 0xffc6e2ff : 0xff16395e),
          surfaceContainerLow: Color(dark ? 0xff0d111a : 0xffedf5ff),
          surfaceContainer: Color(dark ? 0xff131d2a : 0xffe6f1ff),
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

import 'package:flutter/material.dart';

import 'voice/call.dart';
import 'voice/device.dart';
import 'voice/stub.dart' if (dart.library.io) 'voice/mobile.dart';
import 'voice/panel.dart';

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
      if (mounted) call!.check();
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

  ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xff6144eb),
      brightness: brightness,
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Nex',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    themeMode: _mode,
    home: Builder(
      builder: (context) {
        final theme = Theme.of(context);
        final dark = theme.brightness == Brightness.dark;
        return Scaffold(
          appBar: AppBar(
            actions: [
              if (call case final active?
                  when !active.calibrating &&
                      active.phase != Phase.checking &&
                      active.phase != Phase.paused)
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => showSettings(context, active),
                  icon: const Icon(Icons.settings_outlined),
                ),
              IconButton(
                tooltip: dark ? 'Use light mode' : 'Use dark mode',
                icon: Icon(
                  dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
                onPressed: () => setState(() {
                  _mode = dark ? ThemeMode.light : ThemeMode.dark;
                }),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xff907aff), Color(0xff4927c8)],
                        ),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(20),
                        child: Icon(
                          Icons.polyline_rounded,
                          size: 56,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Nex',
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -2,
                      ),
                    ),
                    if (call case final active?) CallPanel(call: active),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

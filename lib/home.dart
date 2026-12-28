import 'package:flutter/material.dart';
import 'chat.dart';
import 'microphone.dart';
import 'orb.dart';
import 'voice/call.dart';
import 'voice/panel.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.call, required this.switchTheme});
  final Call? call;
  final ValueChanged<bool> switchTheme;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int selected = 0;
  @override
  void didUpdateWidget(Home oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.call?.phase == Phase.checking ||
        widget.call?.phase == Phase.paused) {
      selected = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final call = widget.call;
    final focus =
        call != null &&
        (call.calibrating ||
            call.phase == Phase.checking ||
            call.phase == Phase.paused);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
                  child: Row(
                    children: [
                      Text(
                        'Nex',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.4,
                        ),
                      ),
                      const Spacer(),
                      if (call != null && !focus)
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: () => showSettings(context, call),
                          icon: const Icon(Icons.settings_outlined),
                        ),
                      IconButton(
                        tooltip: dark ? 'Use light mode' : 'Use dark mode',
                        onPressed: () => widget.switchTheme(dark),
                        icon: Icon(
                          dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!focus)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: 0,
                          icon: Icon(Icons.graphic_eq_rounded),
                          label: Text('Call'),
                        ),
                        ButtonSegment(
                          value: 1,
                          icon: Icon(Icons.chat_bubble_outline_rounded),
                          label: Text('Chat'),
                        ),
                      ],
                      selected: {selected},
                      onSelectionChanged: (v) {
                        FocusScope.of(context).unfocus();
                        if (v.first == 1 &&
                            (call?.phase == Phase.listening ||
                                call?.phase == Phase.preparing)) {
                          call!.cancel();
                        }
                        setState(() => selected = v.first);
                      },
                    ),
                  ),
                Expanded(
                  child: focus
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(22),
                            child: CallPanel(call: call),
                          ),
                        )
                      : IndexedStack(
                          index: selected,
                          children: [
                            _Voice(call: call),
                            const Chat(),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Voice extends StatelessWidget {
  const _Voice({required this.call});
  final Call? call;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final checking =
        call?.phase == Phase.listening || call?.phase == Phase.preparing;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VoiceOrb(
              size: (MediaQuery.sizeOf(context).height * .36).clamp(160, 320),
            ),
            Text(
              'Voice call',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Neural Evolutionary eXponential Intelligence',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (call case final active?) CallPanel(call: active),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: checking
                  ? null
                  : () => showDialog<void>(
                      context: context,
                      builder: (_) => const MicTest(),
                    ),
              icon: const Icon(Icons.mic_none_rounded),
              label: const Text('Test microphone'),
            ),
            const SizedBox(height: 12),
            Text(
              'Calling service disconnected',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

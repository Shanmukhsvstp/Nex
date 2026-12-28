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
  bool calling = false;

  @override
  void didUpdateWidget(Home oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.call?.phase == Phase.paused) calling = false;
  }

  void openCall() {
    FocusScope.of(context).unfocus();
    setState(() => calling = true);
  }

  void back() => setState(() => calling = false);

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    if (call?.phase == Phase.paused) return const Scaffold();
    final setup =
        call != null && (call.calibrating || call.phase == Phase.checking);
    return PopScope(
      canPop: !calling || setup,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && calling) back();
      },
      child: Stack(
        children: [
          Offstage(
            offstage: calling || setup,
            child: Chat(
              call: call,
              onCall: openCall,
              switchTheme: widget.switchTheme,
            ),
          ),
          if (setup)
            Scaffold(
              body: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: CallPanel(call: call),
                  ),
                ),
              ),
            )
          else if (calling)
            Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  tooltip: 'Back to chat',
                  onPressed: back,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                title: const Text('Nex'),
                centerTitle: true,
              ),
              body: SafeArea(child: _Voice(call: call)),
            ),
        ],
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

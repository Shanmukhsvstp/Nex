import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'chat.dart';
import 'pc/session.dart';
import 'pc/background.dart';
import 'pc/widgets.dart';
import 'microphone.dart';
import 'voice_mark.dart';
import 'voice/call.dart';
import 'voice/panel.dart';

class Home extends StatefulWidget {
  const Home({
    super.key,
    required this.call,
    required this.switchTheme,
    this.pickFiles = openFiles,
  });
  final Future<List<XFile>> Function() pickFiles;
  final Call? call;
  final ValueChanged<bool> switchTheme;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  bool calling = false;
  final pc = PcSession();
  late final background = CompanionBackground(pc);
  bool picking = false;
  bool pickerPause = false;

  Future<List<XFile>> pickAttachments() async {
    if (picking) return [];
    picking = true;
    pickerPause = true;
    try {
      return await widget.pickFiles();
    } finally {
      picking = pickerPause = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    background.dispose();
    pc.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Android opens the document picker in a separate activity. Exempt
      // only its first pause, even if it returns before the plugin resolves.
      if (pickerPause) {
        pickerPause = false;
        final call = widget.call;
        if (call != null &&
            (call.phase == Phase.listening || call.phase == Phase.preparing)) {
          call.cancel();
        }
        return;
      }
      widget.call?.pause();
      if (!background.supported) pc.disconnect();
    }
    if (state == AppLifecycleState.resumed &&
        widget.call?.phase == Phase.paused) {
      widget.call!.check(inCall: pc.handsFreeActive);
    }
    if (state == AppLifecycleState.hidden && !background.streaming) {
      pc.stopMic();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    background.attach();
  }

  @override
  void didUpdateWidget(Home oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.call?.phase == Phase.paused && !background.supported) {
      calling = false;
    }
  }

  void openCall() {
    FocusScope.of(context).unfocus();
    setState(() => calling = true);
  }

  void back() {
    pc.stopMic();
    setState(() => calling = false);
  }

  @override
  Widget build(BuildContext context) {
    final call = widget.call;
    final paused = call?.phase == Phase.paused;
    if (paused && !background.supported) return const Scaffold();
    final setup =
        call != null && (call.calibrating || call.phase == Phase.checking);
    return ListenableBuilder(
      listenable: pc,
      builder: (context, _) => PopScope(
        canPop: !calling || setup,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && calling) back();
        },
        child: Stack(
          children: [
            Offstage(
              offstage: calling || setup || paused,
              child: Chat(
                pickFiles: pickAttachments,
                pc: pc,
                call: call,
                onCall: openCall,
                switchTheme: widget.switchTheme,
              ),
            ),
            if (paused)
              const Scaffold()
            else if (setup)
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
                body: SafeArea(
                  child: _Voice(call: call, pc: pc),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Voice extends StatelessWidget {
  const _Voice({required this.call, required this.pc});
  final PcSession pc;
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
            ValueListenableBuilder<double>(
              valueListenable: pc.voiceLevel,
              builder: (context, level, _) => VoiceMark(
                level: level,
                size: (MediaQuery.sizeOf(context).height * .36).clamp(160, 320),
              ),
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
            if (call case final active? when pc.micMode == null)
              CallPanel(call: active),
            const SizedBox(height: 28),
            if (pc.pending.isNotEmpty) ConfirmAction(pc),
            if (pc.ready && !checking)
              AudioControls(pc)
            else if (!pc.paired) ...[
              FilledButton.icon(
                onPressed: () => pairPc(context, pc),
                icon: const Icon(Icons.computer),
                label: const Text('Connect PC'),
              ),
              const SizedBox(height: 10),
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
            ],
            Text(
              pc.status,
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

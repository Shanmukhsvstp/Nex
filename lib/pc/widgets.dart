import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'session.dart';

Future<void> pairPc(BuildContext context, PcSession pc) async {
  final result = await showDialog<(Uri, String)>(
    context: context,
    builder: (_) => const _PairDialog(),
  );
  if (context.mounted && result != null) pc.pair(result.$1, result.$2);
}

class _PairDialog extends StatefulWidget {
  const _PairDialog();
  @override
  State<_PairDialog> createState() => _PairState();
}

class _PairState extends State<_PairDialog> {
  final host = TextEditingController(), token = TextEditingController();
  String? error;
  @override
  void dispose() {
    host.dispose();
    token.dispose();
    super.dispose();
  }

  void connect() {
    try {
      final base = pcAddress(host.text);
      if (token.text.trim().isEmpty) {
        throw const FormatException('Enter the token from api_token.txt.');
      }
      Navigator.pop(context, (base, token.text.trim()));
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Connect your PC'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Use Tailscale or trusted home Wi-Fi only. Port 8765 uses plain HTTP. Your token stays in memory until you disconnect.',
        ),
        TextField(
          controller: host,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'PC IPv4 address',
            hintText: '192.168.1.20',
          ),
        ),
        TextField(
          controller: token,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(labelText: 'Nex API token'),
          onSubmitted: (_) => connect(),
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: connect, child: const Text('Connect')),
    ],
  );
}

class Conversation extends StatelessWidget {
  const Conversation(this.pc, {super.key});
  final PcSession pc;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: pc.lines.length,
      itemBuilder: (context, index) {
        final line = pc.lines[pc.lines.length - index - 1];
        final mine = line.kind == 'user';
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: mine
                  ? colors.primaryContainer
                  : line.kind == 'canvas'
                  ? const Color(0xff11121c)
                  : colors.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: switch (line.kind) {
              'canvas' => SvgPicture.string(
                line.content,
                height: 225,
                errorBuilder: (_, _, _) => const Text('Cannot display drawing'),
              ),
              'show' => MarkdownBody(
                data: line.content,
                selectable: true,
                imageBuilder: (_, _, alt) => Text(alt ?? 'Image omitted'),
              ),
              _ => SelectableText(
                line.content,
                style: TextStyle(
                  color: line.kind == 'error'
                      ? colors.error
                      : mine
                      ? colors.onPrimaryContainer
                      : colors.onSurface,
                ),
              ),
            },
          ),
        );
      },
    );
  }
}

class ConfirmAction extends StatelessWidget {
  const ConfirmAction(this.pc, {super.key});
  final PcSession pc;
  @override
  Widget build(BuildContext context) {
    final prompt = pc.pending.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 110),
              child: SingleChildScrollView(child: Text(prompt.text)),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => pc.answer(prompt.id, false),
                  child: const Text('No'),
                ),
                FilledButton(
                  onPressed: () => pc.answer(prompt.id, true),
                  child: const Text('Yes'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AudioControls extends StatelessWidget {
  const AudioControls(this.pc, {super.key});
  final PcSession pc;

  @override
  Widget build(BuildContext context) {
    final live = pc.micMode == 'live';
    return Column(
      children: [
        Text(pc.micMode == null ? 'Microphone off' : 'Streaming to your PC'),
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              live
                  ? 'Mic stays on when you switch apps. Tap Mute to stop.'
                  : 'Hands free keeps the mic on when you switch apps.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: pc.micMode == 'hold'
                  ? null
                  : live
                  ? pc.stopMic
                  : () => pc.startMic('live'),
              icon: Icon(live ? Icons.mic_off : Icons.mic),
              label: Text(live ? 'Mute' : 'Hands free'),
            ),
            GestureDetector(
              onLongPressStart: live ? null : (_) => pc.startMic('hold'),
              onLongPressEnd: (_) {
                if (pc.micMode == 'hold') pc.stopMic();
              },
              onLongPressCancel: () {
                if (pc.micMode == 'hold') pc.stopMic();
              },
              child: Chip(
                avatar: const Icon(Icons.graphic_eq),
                label: Text(
                  pc.micMode == 'hold' ? 'Listening…' : 'Hold to talk',
                ),
              ),
            ),
          ],
        ),
        TextButton.icon(
          onPressed: pc.interrupt,
          icon: const Icon(Icons.stop_circle_outlined),
          label: const Text('Interrupt Nex'),
        ),
      ],
    );
  }
}

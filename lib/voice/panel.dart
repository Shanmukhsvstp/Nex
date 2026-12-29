import 'package:flutter/material.dart';
import 'call.dart';
import 'speaker.dart';

Future<void> showSettings(BuildContext context, Call call) async {
  final setup = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.graphic_eq),
              title: Text(call.enrolled ? 'Recalibrate voice' : 'Set up voice'),
              subtitle: const Text(
                'Requires device biometrics. Only your voice profile is saved on this device.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, true),
            ),
            if (call.result case final result?)
              Text(
                'Last voice check · ${result.speaker == Speaker.owner ? "Owner" : "Unverified"}\nCosine similarity ${result.similarity.toStringAsFixed(4)} · ${result.latency.inMilliseconds} ms',
              ),
          ],
        ),
      ),
    ),
  );
  if (context.mounted &&
      setup == true &&
      call.phase != Phase.paused &&
      call.phase != Phase.checking) {
    await call.check(setup: true);
  }
}

class CallPanel extends StatelessWidget {
  const CallPanel({super.key, required this.call});
  final Call call;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final listening =
        call.phase == Phase.listening || call.phase == Phase.preparing;
    final recording = call.phase == Phase.recording;
    final busy = call.phase == Phase.checking || call.phase == Phase.paused;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 20),
          if (busy)
            const Text('Checking identity…')
          else if (call.calibrating) ...[
            Text(
              call.enrolled ? 'Recalibrate your voice' : 'Set up your voice',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              'Speak naturally for six seconds at a time. Nex uses your voice if biometrics fail. Audio stays on this device and is discarded after each check.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (call.modelStatus case final status?) ...[
              if (!call.downloadFailed) const LinearProgressIndicator(),
              const SizedBox(height: 12),
              Text(status, textAlign: TextAlign.center),
              if (call.downloadFailed)
                FilledButton(
                  onPressed: call.install,
                  child: const Text('Retry download'),
                ),
              TextButton(onPressed: call.cancel, child: const Text('Not now')),
            ] else if (call.phase == Phase.saving)
              const Text('Saving profile…')
            else ...[
              Text(
                'Recording ${call.take} of $enrollmentCount',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: recording && (call.progress == 0 || call.progress == 1)
                    ? null
                    : recording
                    ? call.progress
                    : 0,
                borderRadius: BorderRadius.circular(8),
              ),
              const SizedBox(height: 16),
              if (recording)
                Text(
                  call.progress == 0
                      ? 'Allow microphone access to start…'
                      : call.progress == 1
                      ? call.take == 1
                            ? 'Checking speech on device…'
                            : 'Checking speech…'
                      : 'Speak now · ${(6 * (1 - call.progress)).ceil()}s',
                )
              else
                FilledButton.icon(
                  onPressed: call.record,
                  icon: const Icon(Icons.mic),
                  label: const Text('Record 6 seconds'),
                ),
              TextButton(
                onPressed: call.cancel,
                child: Text(call.enrolled || recording ? 'Cancel' : 'Not now'),
              ),
            ],
          ] else ...[
            Chip(
              avatar: Icon(
                call.verified ? Icons.verified_outlined : Icons.person_outline,
                size: 18,
              ),
              label: Text(call.verified ? 'Verified' : 'Unverified'),
              backgroundColor: call.verified
                  ? colors.primaryContainer
                  : colors.surfaceContainerHigh,
              side: BorderSide.none,
            ),
            if (!call.verified) ...[
              const SizedBox(height: 16),
              if (listening)
                Text(
                  call.phase == Phase.preparing
                      ? call.modelStatus ?? 'Preparing voice check…'
                      : 'Listening on this device · Speak naturally',
                  textAlign: TextAlign.center,
                ),
              if (!call.enrolled)
                const Text(
                  'Verify with device biometrics to set up your voice.',
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: call.check,
                icon: const Icon(Icons.fingerprint),
                label: Text(
                  theme.platform == TargetPlatform.iOS
                      ? 'Retry Face ID or Touch ID'
                      : 'Retry biometrics',
                ),
              ),
              if (call.enrolled)
                TextButton.icon(
                  onPressed: listening ? call.cancel : call.listen,
                  icon: Icon(
                    listening ? Icons.mic_off_outlined : Icons.mic_none,
                  ),
                  label: Text(listening ? 'Stop listening' : 'Check my voice'),
                ),
            ],
          ],
          if (call.message case final message?)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(message, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}

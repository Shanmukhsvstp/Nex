import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex/home.dart';
import 'package:nex/main.dart';
import 'package:nex/voice/call.dart';
import 'package:nex/voice/device.dart';
import 'package:nex/voice/features.dart';
import 'package:nex/voice/speaker.dart';

Float32List vector(double x, [double y = 0]) => Float32List(dimension)
  ..[0] = x
  ..[1] = y;
Sample sample(double x, [double y = 0]) =>
    (embedding: vector(x, y), latency: const Duration(milliseconds: 23));

class Fake implements VoiceDevice {
  bool ok = true;
  Float32List? profile;
  int saves = 0, stops = 0;
  final seconds = <int>[];
  final captures = <Future<Sample?>>[];
  int prompts = 0;
  @override
  Future<bool> authenticate() async {
    prompts++;
    return ok;
  }

  @override
  Future<Float32List?> read() async => profile;
  @override
  Future<void> save(Float32List value) async {
    saves++;
    profile = value;
  }

  Completer<void>? permission;
  @override
  Future<void> prepare() async {
    await permission?.future;
  }

  @override
  Future<Sample?> listen(int duration, void Function(double) progress) {
    seconds.add(duration);
    return captures.removeAt(0);
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> dispose() async {}
}

class InstallerFake extends Fake implements VoiceInstaller {
  final attempts = <Completer<void>>[];
  @override
  Future<void> install(void Function(String) report) async {
    final pending = Completer<void>();
    attempts.add(pending);
    report('Downloading voice model');
    await pending.future;
  }
}

void main() {
  test('returning during hands free never opens a second microphone', () async {
    final fake = Fake()
      ..ok = false
      ..profile = vector(1);
    final call = Call(fake);
    await call.check(inCall: true);
    expect(fake.prompts, 1);
    expect(call.phase, Phase.call);
    expect(call.verified, isFalse);
    expect(fake.seconds, isEmpty);
    call.dispose();
  });

  testWidgets('only the file picker pause preserves verification and draft', (
    tester,
  ) async {
    final fake = Fake()..profile = vector(1);
    final call = Call(fake);
    await call.check();
    final picker = Completer<List<XFile>>();
    await tester.pumpWidget(
      MaterialApp(
        home: Home(
          call: call,
          switchTheme: (_) {},
          pickFiles: () => picker.future,
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Read this');
    await tester.tap(find.byTooltip('Attach files'));
    await tester.pump();
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.paused);
    await tester.pump();
    expect(call.verified, isTrue);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    picker.complete([XFile('/test/notes.txt')]);
    await tester.pumpAndSettle();
    expect(fake.prompts, 1);
    expect(find.text('Read this'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.paused);
    expect(call.verified, isFalse);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(fake.prompts, 2);
    expect(find.text('Read this'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);
    call.dispose();
  });

  testWidgets(
    'first open starts model installation and retry unlocks recording',
    (tester) async {
      final fake = InstallerFake();
      await tester.pumpWidget(NexApp(device: fake));
      await tester.pump();
      await tester.pump();
      expect(find.text('Downloading voice model'), findsOneWidget);
      expect(find.text('Record 6 seconds'), findsNothing);
      fake.attempts.single.completeError(StateError('interrupted'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry download'));
      await tester.pump();
      expect(fake.attempts.length, 2);
      fake.attempts.last.complete();
      await tester.pumpAndSettle();
      expect(find.text('Record 6 seconds'), findsOneWidget);
      expect(fake.seconds, isEmpty);
    },
  );
  test('five unit votes, normalized mean, no invalid profiles', () {
    final mean = centroid([
      vector(10),
      vector(1),
      vector(0, 2),
      vector(0, 1),
      vector(0, 1),
    ]);
    expect(mean[0], closeTo(2 / sqrt(13), 1e-6));
    expect(mean[1], closeTo(3 / sqrt(13), 1e-6));
    expect(() => centroid([vector(1)]), throwsArgumentError);
    expect(() => normalize(vector(0)), throwsFormatException);
    expect(() => normalize(vector(double.nan)), throwsFormatException);
  });
  test(
    'cosine cutoff is inclusive, configurable and returns model latency',
    () {
      final a = sample(0.451, sqrt(1 - 0.451 * 0.451));
      final b = sample(0.449, sqrt(1 - 0.449 * 0.449));
      final score = compare(a, vector(2));
      expect(score.similarity, closeTo(.451, 1e-6));
      expect(score.latency, a.latency);
      expect(score.speaker, Speaker.owner);
      expect(compare(b, vector(1)).speaker, Speaker.unverified);
      expect(
        compare(a, vector(1), cutoff: score.similarity).speaker,
        Speaker.owner,
      );
      expect(compare(a, vector(1), cutoff: .46).speaker, Speaker.unverified);
    },
  );
  test('six seconds produce 598 mean-normalized log mel frames', () {
    final bank = FilterBank();
    final audio = Float32List(6 * sampleRate);
    expect(bank.extract(audio), isNull);
    expect(bank.extract(Float32List(8000)), isNull);
    for (int i = 0; i < audio.length; i++) {
      audio[i] =
          .1 + (.08 + .06 * sin(i / 900)) * sin(2 * pi * 190 * i / sampleRate);
    }
    final features = bank.extract(audio)!;
    expect(features.length, 598 * 80);
    // Independent NumPy reference using rfft, Hamming, triangular mel filters
    // and per-column centering on the same Float32 input.
    expect(features.first, closeTo(0.223279, 1e-4));
    expect(features[17 * 80 + 4], closeTo(0.210782, 1e-4));
    expect(features[345 * 80 + 39], closeTo(-2.527573, 1e-4));
    expect(features.last, closeTo(0.278139, 1e-4));
    expect(features.any((x) => x.abs() > 0.5), isTrue);
    for (int m = 0; m < 80; m++) {
      double sum = 0;
      for (int i = m; i < features.length; i += 80) {
        sum += features[i];
      }
      expect(sum / 598, closeTo(0, 1e-5));
    }
  });
  test(
    'ignore silence and nonmatches, accept owner, never rewrite profile',
    () async {
      final fake = Fake()
        ..profile = vector(1)
        ..ok = false;
      fake.captures.addAll([
        Future.value(null),
        Future.value(sample(0, 1)),
        Future.value(sample(1)),
      ]);
      final call = Call(fake);
      await call.check();
      expect(call.verified, isTrue);
      expect(call.result!.speaker, Speaker.owner);
      expect(fake.seconds, [4, 4, 4]);
      expect(fake.saves, 0);
      call.dispose();
    },
  );
  test('backgrounding discards pending voice result', () async {
    final fake = Fake()
      ..profile = vector(1)
      ..ok = false;
    final pending = Completer<Sample?>();
    fake.captures.add(pending.future);
    final call = Call(fake);
    final check = call.check();
    await Future<void>.delayed(Duration.zero);
    call.pause();
    pending.complete(sample(1));
    await check;
    expect(call.verified, isFalse);
    expect(call.phase, Phase.paused);
    expect(fake.stops, 1);
    call.dispose();
  });
  test(
    'retry biometrics stops listening and ignores late microphone results',
    () async {
      final fake = Fake()
        ..ok = false
        ..profile = vector(1);
      final pending = Completer<Sample?>();
      fake.captures.add(pending.future);
      final call = Call(fake);
      final first = call.check();
      await Future<void>.delayed(Duration.zero);
      expect(call.phase, Phase.listening);
      expect(call.verified, isFalse);
      fake.ok = true;
      await call.check();
      pending.complete(sample(0, 1));
      await first;
      expect(call.verified, isTrue);
      expect(fake.stops, 1);
      expect(call.result, isNull);
      call.dispose();
    },
  );
  testWidgets('stalled permission returns to retry and ignores late approval', (
    tester,
  ) async {
    final fake = Fake()..permission = Completer<void>();
    await tester.pumpWidget(NexApp(device: fake));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record 6 seconds'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 26));
    await tester.pumpAndSettle();
    expect(find.textContaining('Timed out'), findsOneWidget);
    fake.permission!.complete();
    await tester.pump();
    expect(fake.seconds, isEmpty);
    fake.captures.add(Future.value(sample(1)));
    await tester.tap(find.text('Record 6 seconds'));
    await tester.pumpAndSettle();
    expect(find.text('Recording 2 of 5'), findsOneWidget);
    expect(fake.seconds, [6]);
  });
  testWidgets('first setup and recalibration require biometrics', (
    tester,
  ) async {
    final fake = Fake()..ok = false;
    await tester.pumpWidget(NexApp(device: fake));
    await tester.pumpAndSettle();
    expect(find.text('Unverified'), findsOneWidget);
    expect(find.text('Record 6 seconds'), findsNothing);
    fake.ok = true;
    await tester.tap(find.text('Retry biometrics'));
    await tester.pumpAndSettle();
    for (int i = 0; i < 6; i++) {
      expect(fake.saves, 0);
      fake.captures.add(Future.value(i == 0 ? null : sample(1)));
      await tester.tap(find.text('Record 6 seconds'));
      await tester.pumpAndSettle();
    }
    expect(fake.seconds, List.filled(6, 6));
    expect(fake.saves, 1);
    expect(find.text('Verified'), findsOneWidget);
    await tester.tap(find.text('Verified'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recalibrate voice'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Verified'), findsOneWidget);
    expect(fake.saves, 1);
    expect(fake.profile![0], 1);
  });
}

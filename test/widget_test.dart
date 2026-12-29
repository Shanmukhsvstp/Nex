import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex/main.dart';

void main() {
  testWidgets('sidebar switches between light and dark themes', (tester) async {
    await tester.pumpWidget(const NexApp());
    expect(find.text('Dark mode'), findsNothing);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    for (final brightness in [Brightness.dark, Brightness.light]) {
      await tester.tap(find.text('Dark mode'));
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.text('Dark mode'))).brightness,
        brightness,
      );
    }
  });

  testWidgets('phone opens in chat and retains a draft across a call', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const NexApp());
    expect(find.byTooltip('Attach files'), findsOneWidget);
    expect(tester.getCenter(find.text('Call')).dx, greaterThan(280));
    await tester.enterText(find.byType(TextField), 'Draft only');
    await tester.tap(find.text('Call'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Test microphone'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to chat'));
    await tester.pumpAndSettle();
    expect(find.text('Draft only'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starter text can be saved and reopened from the drawer', (
    tester,
  ) async {
    await tester.pumpWidget(const NexApp());
    await tester.tap(find.text('Brainstorm'));
    await tester.pumpAndSettle();
    const prompt = 'Help me brainstorm ideas for ';
    expect(find.text(prompt), findsOneWidget);
    await tester.tap(find.text('Save draft'));
    await tester.pumpAndSettle();
    expect(find.text(prompt), findsNothing);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(prompt));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      prompt,
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex/main.dart';

void main() {
  testWidgets('Nex switches between light and dark themes', (tester) async {
    await tester.pumpWidget(const NexApp());
    final title = find.text('Nex');
    expect(title, findsOneWidget);
    for (final brightness in [Brightness.dark, Brightness.light]) {
      await tester.tap(find.byTooltip('Use ${brightness.name} mode'));
      await tester.pumpAndSettle();
      expect(Theme.of(tester.element(title)).brightness, brightness);
    }
  });

  testWidgets('phone layout keeps a local draft between Call and Chat', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const NexApp());
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Attach files'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Draft only');
    await tester.tap(find.text('Call'));
    await tester.pumpAndSettle();
    expect(find.text('Test microphone'), findsOneWidget);
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    expect(find.text('Draft only'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

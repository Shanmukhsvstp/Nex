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
}

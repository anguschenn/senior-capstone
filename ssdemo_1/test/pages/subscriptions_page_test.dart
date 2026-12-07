import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssdemo_1/models/app_models.dart';
import 'package:ssdemo_1/pages/subscriptions_page.dart';

DetectedSubscription _sub(String id, String merchant) => DetectedSubscription(
  id: id,
  merchant: merchant,
  amount: 15.49,
  nextChargeDate: DateTime(2026, 12, 20),
  frequency: 'monthly',
);

Future<List<String>> _pump(
  WidgetTester tester,
  List<DetectedSubscription> subscriptions,
) async {
  final dismissed = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SubscriptionsPage(
          subscriptions: subscriptions,
          monthlyTotal: 15.49,
          onConfirm: (_) {},
          onDismiss: dismissed.add,
          transactions: const [],
          onAddSubscription: (_, _) async {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return dismissed;
}

void main() {
  testWidgets('a confirmed subscription shows a delete button', (tester) async {
    await _pump(tester, [_sub('s1', 'Netflix')]);
    expect(
      find.byKey(const ValueKey('remove-subscription-s1')),
      findsOneWidget,
    );
  });

  testWidgets('tapping delete asks for confirmation; Cancel changes nothing', (
    tester,
  ) async {
    final dismissed = await _pump(tester, [_sub('s1', 'Netflix')]);
    await tester.tap(find.byKey(const ValueKey('remove-subscription-s1')));
    await tester.pumpAndSettle();

    expect(find.text('Remove subscription?'), findsOneWidget);
    expect(find.textContaining('Netflix'), findsWidgets);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(dismissed, isEmpty);
    expect(find.text('Netflix'), findsOneWidget);
  });

  testWidgets(
    'confirming Remove calls onDismiss with that subscription\'s id',
    (tester) async {
      final dismissed = await _pump(tester, [
        _sub('s1', 'Netflix'),
        _sub('s2', 'Spotify'),
      ]);
      await tester.tap(find.byKey(const ValueKey('remove-subscription-s1')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('confirm-remove-subscription')),
      );
      await tester.pumpAndSettle();

      expect(dismissed, ['s1']);
    },
  );
}

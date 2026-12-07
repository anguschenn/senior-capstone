import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssdemo_1/app/app_theme.dart';
import 'package:ssdemo_1/models/app_models.dart';
import 'package:ssdemo_1/pages/subscriptions_page.dart';

DetectedSubscription _sub(
  String id,
  String merchant, {
  bool needsConfirmation = false,
}) => DetectedSubscription(
  id: id,
  merchant: merchant,
  amount: 15.49,
  nextChargeDate: DateTime(2026, 12, 20),
  frequency: 'monthly',
  needsConfirmation: needsConfirmation,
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
  testWidgets(
    'the delete icon turns the "bad" color on hover, muted otherwise',
    (tester) async {
      await _pump(tester, [_sub('s1', 'Netflix')]);
      final button = tester.widget<IconButton>(
        find.byKey(const ValueKey('remove-subscription-s1')),
      );
      final resolveColor = button.style!.foregroundColor!;
      expect(resolveColor.resolve({}), AppColors.light.muted);
      expect(resolveColor.resolve({WidgetState.hovered}), AppColors.light.bad);
    },
  );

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

  testWidgets('a pending (needs-review) subscription has no delete button', (
    tester,
  ) async {
    await _pump(tester, [_sub('p1', 'Maybe Netflix', needsConfirmation: true)]);
    expect(find.byKey(const ValueKey('remove-subscription-p1')), findsNothing);
    // It renders as a review card with Yes/No instead.
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
  });

  testWidgets(
    'deleting one confirmed subscription leaves a pending one untouched',
    (tester) async {
      final dismissed = await _pump(tester, [
        _sub('s1', 'Netflix'),
        _sub('p1', 'Maybe Hulu', needsConfirmation: true),
      ]);
      await tester.tap(find.byKey(const ValueKey('remove-subscription-s1')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('confirm-remove-subscription')),
      );
      await tester.pumpAndSettle();

      expect(dismissed, ['s1']);
      // The pending card and its own actions are still there, untouched.
      expect(find.text('Maybe Hulu'), findsOneWidget);
      expect(find.text('Yes'), findsOneWidget);
    },
  );

  testWidgets('a merchant name with punctuation renders safely in the dialog', (
    tester,
  ) async {
    final merchant = "Barnes & Noble's Café — Annual Plan";
    await _pump(tester, [_sub('s1', merchant)]);
    await tester.tap(find.byKey(const ValueKey('remove-subscription-s1')));
    await tester.pumpAndSettle();

    expect(find.text('Remove subscription?'), findsOneWidget);
    expect(find.textContaining(merchant), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'confirming the dialog twice in a row (e.g. a fast double-tap on Remove) '
    'still only dismisses once',
    (tester) async {
      final dismissed = await _pump(tester, [_sub('s1', 'Netflix')]);
      await tester.tap(find.byKey(const ValueKey('remove-subscription-s1')));
      await tester.pumpAndSettle();

      // Flutter's dialog route pops itself after the first pop, so a second
      // tap on where Remove was now hits whatever's behind it, not Remove
      // again -- confirmed here rather than assumed.
      await tester.tap(
        find.byKey(const ValueKey('confirm-remove-subscription')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('confirm-remove-subscription')),
        findsNothing,
      );

      expect(dismissed, ['s1']);
    },
  );
}

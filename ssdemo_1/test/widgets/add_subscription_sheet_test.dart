import 'package:flutter_test/flutter_test.dart';
import 'package:ssdemo_1/models/app_models.dart';
import 'package:ssdemo_1/widgets/subscriptions/add_subscription_sheet.dart';

AppTransaction _tx(
  String id,
  String name,
  double amount,
  DateTime date, {
  bool pending = false,
  String rawMerchantName = '',
}) => AppTransaction(
  dedupeKey: id,
  id: id,
  accountId: 'acc-card',
  accountName: 'Card',
  name: name,
  description: name,
  transactionType: 'FOOD_AND_DRINK',
  category: 'FOOD_AND_DRINK',
  primaryCategory: 'FOOD_AND_DRINK',
  date: date,
  amount: amount,
  accountType: 'credit',
  accountSubtype: '',
  pending: pending,
  confidence: 'high',
  userId: 'u1',
  rawMerchantName: rawMerchantName,
  rawPfcPrimary: 'FOOD_AND_DRINK',
  rawPfcDetailed: 'FOOD_AND_DRINK',
);

void main() {
  tearDown(() {
    AppTransaction.kindById = const {};
    AppTransaction.paidBackById = const {};
    AppTransaction.sharedAmountById = const {};
    AppTransaction.purchaseByPaybackId = const {};
  });

  test('offers spend transactions, newest first', () {
    final older = _tx('t1', 'Netflix', 15.49, DateTime(2026, 9, 1));
    final newer = _tx('t2', 'Spotify', 10.99, DateTime(2026, 10, 1));
    final candidates = subscriptionCandidates([older, newer], {});
    expect(candidates.map((t) => t.id), ['t2', 't1']);
  });

  test('excludes a pending transaction', () {
    final pending = _tx(
      't1',
      'Netflix',
      15.49,
      DateTime(2026, 9, 1),
      pending: true,
    );
    expect(subscriptionCandidates([pending], {}), isEmpty);
  });

  test('excludes an income (negative-amount) transaction', () {
    final income = _tx('t1', 'Paycheck', -1500, DateTime(2026, 9, 1));
    expect(subscriptionCandidates([income], {}), isEmpty);
  });

  test('excludes a transaction with no usable merchant name', () {
    final blank = _tx('t1', '', 9.99, DateTime(2026, 9, 1));
    expect(subscriptionCandidates([blank], {}), isEmpty);
  });

  test('a transaction with only a raw merchant name is still offered', () {
    final tx = _tx(
      't1',
      '',
      9.99,
      DateTime(2026, 9, 1),
      rawMerchantName: 'Hulu',
    );
    expect(subscriptionCandidates([tx], {}).map((t) => t.id), ['t1']);
  });

  test('excludes a merchant already confirmed as a subscription', () {
    final netflix = _tx('t1', 'Netflix', 15.49, DateTime(2026, 9, 1));
    final spotify = _tx('t2', 'Spotify', 10.99, DateTime(2026, 9, 1));
    final candidates = subscriptionCandidates([netflix, spotify], {'netflix'});
    expect(candidates.map((t) => t.id), ['t2']);
  });

  test('excludes an already-confirmed merchant by normalized name, '
      'not exact text', () {
    final tx = _tx('t1', 'NETFLIX.COM', 15.49, DateTime(2026, 9, 1));
    expect(subscriptionCandidates([tx], {'netflix'}), isEmpty);
  });

  test('a one-off purchase that only resembles a subscription is offered', () {
    // Nothing about subscriptionCandidates requires recurrence — picking it
    // here is exactly what lets the user skip waiting for a second charge.
    final adobe = _tx('t1', 'Adobe', 54.99, DateTime(2026, 9, 1));
    expect(subscriptionCandidates([adobe], {}).map((t) => t.id), ['t1']);
  });
}

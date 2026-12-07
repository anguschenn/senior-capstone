import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../models/app_models.dart';
import '../../services/category_service.dart';
import '../../utils/app_helpers.dart';
import '../common/shared_money_sheets.dart';
import '../common/ui.dart';

/// A transaction picked to track as a subscription, and how often it charges.
typedef NewSubscriptionPick = ({AppTransaction tx, String frequency});

/// The merchant name a subscription row is keyed by — the same extraction
/// budgetBucketFor and the detector use, so it normalizes the same way.
String _merchantOf(AppTransaction tx) =>
    tx.rawMerchantName.isNotEmpty ? tx.rawMerchantName : tx.name;

/// Transactions [showAddSubscriptionSheet] offers, newest first: spend-kind,
/// posted (not pending), with a non-empty merchant not already in
/// [excludedMerchants] (normalized merchant names — CategoryService.
/// normalizeMerchant — already confirmed as subscriptions, so the same one
/// can't be added twice).
List<AppTransaction> subscriptionCandidates(
  List<AppTransaction> transactions,
  Set<String> excludedMerchants,
) {
  final candidates = transactions.where((tx) {
    if (tx.kind != TxKind.spend || tx.pending) return false;
    final merchant = _merchantOf(tx);
    if (merchant.trim().isEmpty) return false;
    return !excludedMerchants.contains(
      CategoryService.normalizeMerchant(merchant),
    );
  }).toList()..sort((a, b) => b.date.compareTo(a.date));
  return candidates;
}

/// Lets the user pick a transaction to start tracking as a subscription right
/// away, instead of waiting for the detector's 2+-charge requirement. Returns
/// null when closed without picking.
Future<NewSubscriptionPick?> showAddSubscriptionSheet({
  required BuildContext context,
  required List<AppTransaction> transactions,
  required Set<String> excludedMerchants,
}) {
  final candidates = subscriptionCandidates(transactions, excludedMerchants);
  return showModalBottomSheet<NewSubscriptionPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: kMoneySheetShape,
    builder: (_) => _AddSubscriptionSheet(candidates: candidates),
  );
}

class _AddSubscriptionSheet extends StatefulWidget {
  const _AddSubscriptionSheet({required this.candidates});

  final List<AppTransaction> candidates;

  @override
  State<_AddSubscriptionSheet> createState() => _AddSubscriptionSheetState();
}

class _AddSubscriptionSheetState extends State<_AddSubscriptionSheet> {
  AppTransaction? _selected;
  String _frequency = 'monthly';
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AppTransaction> get _filtered {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return widget.candidates;
    return widget.candidates
        .where((tx) => _merchantOf(tx).toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, scroll) => selected == null
          ? _buildPicker(context, scroll)
          : _buildConfirm(context, selected),
    );
  }

  Widget _buildPicker(BuildContext context, ScrollController scroll) {
    final c = context.colors;
    final filtered = _filtered;
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        sheetHeader(
          context,
          'Add a subscription',
          'Pick the charge that’s actually a subscription. It tracks '
              'right away — no need to wait for a second matching charge.',
        ),
        TextField(
          key: const ValueKey('add-subscription-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search_rounded),
            hintText: 'Search transactions',
          ),
        ),
        const SizedBox(height: 10),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                widget.candidates.isEmpty
                    ? 'No transactions to pick from yet.'
                    : 'No match for that search.',
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted),
              ),
            ),
          ),
        for (final tx in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardTile(
              child: ListTile(
                key: ValueKey('add-subscription-${tx.id}'),
                onTap: () => setState(() => _selected = tx),
                title: Text(_merchantOf(tx), overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  shortDate(tx.date, alwaysShowYear: true),
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
                trailing: Text(
                  dollars(tx.displayAmount),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildConfirm(BuildContext context, AppTransaction tx) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sheetHeader(
            context,
            'Track as a subscription',
            '${_merchantOf(tx)} · ${dollars(tx.displayAmount)} on '
                '${shortDate(tx.date)}. How often does it charge?',
          ),
          SegmentedTabs<String>(
            value: _frequency,
            segments: const {
              'monthly': 'Monthly',
              'weekly': 'Weekly',
              'annual': 'Annual',
            },
            onChanged: (v) => setState(() => _frequency = v),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: () => setState(() => _selected = null),
                child: const Text('Back'),
              ),
              const Spacer(),
              FilledButton(
                key: const ValueKey('confirm-add-subscription'),
                onPressed: () =>
                    Navigator.of(context).pop((tx: tx, frequency: _frequency)),
                child: const Text('Add'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

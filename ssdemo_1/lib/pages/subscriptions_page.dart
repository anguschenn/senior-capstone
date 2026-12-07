import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import '../models/app_models.dart';
import '../services/category_service.dart';
import '../utils/app_helpers.dart';
import '../widgets/common/ui.dart';
import '../widgets/subscriptions/add_subscription_sheet.dart';

class SubscriptionsPage extends StatelessWidget {
  const SubscriptionsPage({
    super.key,
    required this.subscriptions,
    required this.monthlyTotal,
    required this.onConfirm,
    required this.onDismiss,
    required this.transactions,
    required this.onAddSubscription,
  });

  final List<DetectedSubscription> subscriptions;
  final double monthlyTotal;
  final void Function(String id) onConfirm;
  final void Function(String id) onDismiss;
  final List<AppTransaction> transactions;
  final Future<void> Function(AppTransaction tx, String frequency)
  onAddSubscription;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final confirmed = subscriptions.where((s) => !s.needsConfirmation).toList();
    final pending = subscriptions.where((s) => s.needsConfirmation).toList();

    return SafeArea(
      bottom: false,
      child: ListView(
        // Clears the floating tab bar.
        padding: EdgeInsets.only(bottom: 24 + tabBarClearance(context)),
        children: [
          const LargeTitle('Subscriptions'),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            decoration: BoxDecoration(
              color: AppPalette.subscriptions,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: c.cardShadow,
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: DefaultTextStyle(
              style: const TextStyle(color: AppPalette.ink),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Monthly Total',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatMoney(monthlyTotal, signed: false),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${confirmed.length} recurring charge${confirmed.length == 1 ? '' : 's'} detected',
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('add-subscription-button'),
                onPressed: () => _addSubscription(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add a subscription'),
              ),
            ),
          ),

          if (pending.isNotEmpty) ...[
            const SectionHeader('Needs Review'),
            ...pending.map(
              (sub) => _PendingSubscriptionCard(
                sub: sub,
                onConfirm: () => onConfirm(sub.id),
                onDismiss: () => onDismiss(sub.id),
              ),
            ),
          ],

          if (confirmed.isEmpty && pending.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No recurring subscriptions detected yet.',
                style: TextStyle(color: c.muted),
              ),
            )
          else if (confirmed.isNotEmpty) ...[
            const SectionHeader('Confirmed'),
            Section(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
              child: Column(
                children: [
                  for (final (i, sub) in confirmed.indexed) ...[
                    if (i > 0)
                      Divider(height: 0.5, thickness: 0.5, color: c.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: InfoRow(
                        leading: CategoryDot(
                          color: AppPalette.subscriptions,
                          icon: iconForBudgetCategory('Subscriptions'),
                        ),
                        title: sub.merchant,
                        subtitle:
                            'Renews ${shortDate(sub.effectiveNextChargeDate)} · ${sub.frequency}',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              formatMoney(sub.amount, signed: false),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            IconButton(
                              key: ValueKey('remove-subscription-${sub.id}'),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                              ),
                              style: ButtonStyle(
                                foregroundColor:
                                    WidgetStateProperty.resolveWith(
                                      (states) =>
                                          states.contains(WidgetState.hovered)
                                          ? c.bad
                                          : c.muted,
                                    ),
                              ),
                              tooltip: 'Remove subscription',
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  _removeSubscription(context, sub),
                            ),
                          ],
                        ),
                        showChevron: false,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _addSubscription(BuildContext context) async {
    final excluded = CategoryService.confirmedSubscriptionMerchantsFrom(
      subscriptions,
    );
    final picked = await showAddSubscriptionSheet(
      context: context,
      transactions: transactions,
      excludedMerchants: excluded,
    );
    if (picked == null) return;
    await onAddSubscription(picked.tx, picked.frequency);
  }

  Future<void> _removeSubscription(
    BuildContext context,
    DetectedSubscription sub,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove subscription?'),
        content: Text(
          '${sub.merchant} won’t be tracked as a subscription anymore. '
          'It won’t come back automatically even if it’s detected again — '
          'you can always add it back manually.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-remove-subscription'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) onDismiss(sub.id);
  }
}

class _PendingSubscriptionCard extends StatelessWidget {
  const _PendingSubscriptionCard({
    required this.sub,
    required this.onConfirm,
    required this.onDismiss,
  });

  final DetectedSubscription sub;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Is this a subscription?',
            style: TextStyle(fontSize: 12.5, color: c.muted),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  sub.merchant,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                formatMoney(sub.amount, signed: false),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Renews ${shortDate(sub.effectiveNextChargeDate)} · ${sub.frequency}',
            style: TextStyle(fontSize: 13, color: c.muted),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onConfirm,
                  child: const Text('Yes'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onDismiss,
                  style: OutlinedButton.styleFrom(foregroundColor: c.bad),
                  child: const Text('No'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

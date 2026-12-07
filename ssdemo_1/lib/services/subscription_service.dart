import '../core/config/supabase_client.dart';
import 'category_service.dart';

class SubscriptionService {
  const SubscriptionService._();
  static const instance = SubscriptionService._();

  Future<void> confirm(String id) async {
    await AppSupabase.client
        .from('subscriptions')
        .update({'needs_confirmation': false, 'user_confirmed': true})
        .eq('id', id);
  }

  Future<void> dismiss(String id) async {
    await AppSupabase.client
        .from('subscriptions')
        .update({'is_active': false, 'user_dismissed': true})
        .eq('id', id);
  }

  /// Tracks a transaction as a subscription right away, bypassing the
  /// detector's 2+-charge requirement. Returns the row's id.
  ///
  /// subscription_detector.py matches existing rows by normalized merchant
  /// name, scoped only to user_id, not is_active — so a merchant with a
  /// prior *dismissed* row (is_active=false, user_dismissed=true) would get
  /// a second, duplicate row here if we only ever inserted. Two rows sharing
  /// a merchant key then race in the detector's existing-row dict: whichever
  /// it processes last wins, so the merchant could easily end up stuck
  /// "dismissed" again even after the user just explicitly re-added it, and
  /// the real row this method is supposed to create would never get its
  /// amount/frequency refreshed by a later real charge. Reusing and
  /// reactivating any existing row for the same merchant avoids that by
  /// construction: there is never more than one row per merchant per user.
  Future<String> addManual({
    required String userId,
    required String? accountId,
    required String merchant,
    required double amount,
    required String frequency,
    required DateTime nextChargeDate,
  }) async {
    final normalized = CategoryService.normalizeMerchant(merchant);
    final nextChargeIso = nextChargeDate.toIso8601String().split('T').first;

    final existingRows = await AppSupabase.client
        .from('subscriptions')
        .select('id,merchant_name')
        .eq('user_id', userId);
    for (final row
        in (existingRows as List).whereType<Map<String, dynamic>>()) {
      final existingMerchant = (row['merchant_name'] as String?) ?? '';
      if (CategoryService.normalizeMerchant(existingMerchant) != normalized) {
        continue;
      }
      final id = '${row['id']}';
      await AppSupabase.client
          .from('subscriptions')
          .update({
            'plaid_account_id': accountId,
            'merchant_name': merchant,
            'amount': amount,
            'frequency': frequency,
            'next_charge_date': nextChargeIso,
            'is_active': true,
            'needs_confirmation': false,
            'user_confirmed': true,
            'user_dismissed': false,
          })
          .eq('id', id);
      return id;
    }

    final inserted = await AppSupabase.client
        .from('subscriptions')
        .insert({
          'user_id': userId,
          'plaid_account_id': accountId,
          'merchant_name': merchant,
          'amount': amount,
          'frequency': frequency,
          'next_charge_date': nextChargeIso,
          'is_active': true,
          'needs_confirmation': false,
          'user_confirmed': true,
        })
        .select('id')
        .single();
    return '${inserted['id']}';
  }
}

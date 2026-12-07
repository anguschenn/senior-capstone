import 'package:flutter_test/flutter_test.dart';
import 'package:ssdemo_1/models/app_models.dart';

void main() {
  group('computeNextChargeDate', () {
    test('weekly adds 7 days', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2026, 10, 1),
          'weekly',
        ),
        DateTime(2026, 10, 8),
      );
    });

    test('monthly keeps the day of month', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2026, 3, 18),
          'monthly',
        ),
        DateTime(2026, 4, 18),
      );
    });

    test('monthly clamps a day-31 charge to a shorter next month', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2026, 1, 31),
          'monthly',
        ),
        DateTime(2026, 2, 28),
      );
    });

    test('monthly clamps day 31 to Feb 29 in a leap year', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2028, 1, 31),
          'monthly',
        ),
        DateTime(2028, 2, 29),
      );
    });

    test('monthly rolls December into January of the next year', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2026, 12, 15),
          'monthly',
        ),
        DateTime(2027, 1, 15),
      );
    });

    test('annual keeps the same month and day a year later', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2026, 6, 1),
          'annual',
        ),
        DateTime(2027, 6, 1),
      );
    });

    test('annual clamps Feb 29 in a leap year to Feb 28 the next year', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2028, 2, 29),
          'annual',
        ),
        DateTime(2029, 2, 28),
      );
    });

    test('an unrecognized frequency falls back to monthly', () {
      expect(
        DetectedSubscription.computeNextChargeDate(
          DateTime(2026, 5, 10),
          'daily',
        ),
        DateTime(2026, 6, 10),
      );
    });

    test('drops a time-of-day on the charge date for every frequency', () {
      final chargedAt = DateTime(2026, 10, 1, 14, 30);
      expect(
        DetectedSubscription.computeNextChargeDate(chargedAt, 'weekly'),
        DateTime(2026, 10, 8),
      );
      expect(
        DetectedSubscription.computeNextChargeDate(chargedAt, 'monthly'),
        DateTime(2026, 11, 1),
      );
      expect(
        DetectedSubscription.computeNextChargeDate(chargedAt, 'annual'),
        DateTime(2027, 10, 1),
      );
    });
  });
}

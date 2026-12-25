import 'package:flutter_test/flutter_test.dart';
import 'package:daret/core/utils/currency_formatter.dart';
import 'package:daret/core/utils/date_utils.dart';
import 'package:daret/features/contributions/domain/contribution_engine.dart';
import 'package:daret/features/daret/domain/daret_models.dart';

void main() {
  group('CurrencyFormatter (Integer Minor Units)', () {
    test('converts major amounts to minor centimes accurately', () {
      expect(CurrencyFormatter.parseMajorToMinor('1000'), 100000);
      expect(CurrencyFormatter.parseMajorToMinor('125.50'), 12550);
      expect(CurrencyFormatter.parseMajorToMinor('19,99'), 1999);
    });

    test('formats MAD in Arabic and French', () {
      final ar = CurrencyFormatter.formatMinor(100000, locale: 'ar');
      final fr = CurrencyFormatter.formatMinor(100000, locale: 'fr');
      expect(ar, contains('د.م.'));
      expect(fr, contains('MAD'));
    });
  });

  group('DaretDateUtils (Month-end & Leap Years)', () {
    test('clamps Jan 31 + 1 month to Feb 29 on leap year 2024', () {
      final result = DaretDateUtils.addMonthsSafe(DateTime(2024, 1, 31), 1);
      expect(result, DateTime(2024, 2, 29));
    });

    test('clamps Jan 31 + 1 month to Feb 28 on non-leap year 2026', () {
      final result = DaretDateUtils.addMonthsSafe(DateTime(2026, 1, 31), 1);
      expect(result, DateTime(2026, 2, 28));
    });
  });

  group('DaretFinancialEngine', () {
    final now = DateTime(2026, 1, 1);
    final group = DaretGroup(
      id: 'g1',
      organizerId: 'u1',
      name: 'Daret Famille',
      startDate: now,
      participantCount: 3,
      contributionAmountMinor: 100000, // 1,000 MAD
      createdAt: now,
      updatedAt: now,
    );

    final participants = [
      const DaretParticipant(
          id: 'p1', groupId: 'g1', displayName: 'Amina', payoutPosition: 1),
      const DaretParticipant(
          id: 'p2', groupId: 'g1', displayName: 'Youssef', payoutPosition: 2),
      const DaretParticipant(
          id: 'p3', groupId: 'g1', displayName: 'Kenza', payoutPosition: 3),
    ];

    test('generates 3 cycles, 9 expected contributions, and 3 scheduled payouts', () {
      final schedule = DaretFinancialEngine.generateSchedule(
        group: group,
        participants: participants,
      );
      expect(schedule.cycles.length, 3);
      expect(schedule.expectedContributions.length, 9);
      expect(schedule.payouts.length, 3);
      expect(schedule.payouts.every((p) => p.status == PayoutStatus.scheduled), isTrue);
      expect(schedule.payouts.first.expectedAmountMinor, 300000);
    });

    test('supports partial payments and prevents duplicate idempotencyKey double counting', () {
      final expected = ExpectedContribution(
        id: 'ec1',
        groupId: 'g1',
        cycleId: 'c1',
        participantId: 'p1',
        expectedAmountMinor: 100000,
        dueDate: DateTime(2026, 1, 10),
      );

      final p1 = PaymentRecord(
        id: 'pay1',
        groupId: 'g1',
        expectedContributionId: 'ec1',
        participantId: 'p1',
        recordedByUserId: 'u1',
        amountMinor: 40000,
        paymentDate: now,
        idempotencyKey: 'key-1',
        createdAt: now,
      );

      // Duplicate submission with same idempotencyKey must be ignored
      final duplicate = PaymentRecord(
        id: 'pay1-dup',
        groupId: 'g1',
        expectedContributionId: 'ec1',
        participantId: 'p1',
        recordedByUserId: 'u1',
        amountMinor: 40000,
        paymentDate: now,
        idempotencyKey: 'key-1',
        createdAt: now,
      );

      final partial = DaretFinancialEngine.recomputeContribution(
        current: expected,
        records: [p1, duplicate],
        today: DateTime(2026, 1, 5),
      );

      expect(partial.paidAmountMinor, 40000);
      expect(partial.status, ContributionStatus.partiallyPaid);

      final p2 = PaymentRecord(
        id: 'pay2',
        groupId: 'g1',
        expectedContributionId: 'ec1',
        participantId: 'p1',
        recordedByUserId: 'u1',
        amountMinor: 60000,
        paymentDate: now,
        idempotencyKey: 'key-2',
        createdAt: now,
      );

      final full = DaretFinancialEngine.recomputeContribution(
        current: expected,
        records: [p1, duplicate, p2],
        today: DateTime(2026, 1, 5),
      );

      expect(full.paidAmountMinor, 100000);
      expect(full.status, ContributionStatus.paid);
    });

    test('flags payout shortfall warning when collected < expected', () {
      final payout = PayoutRecord(
        id: 'po1',
        groupId: 'g1',
        cycleId: 'c1',
        recipientParticipantId: 'p1',
        scheduledDate: DateTime(2026, 1, 8),
        expectedAmountMinor: 300000,
      );

      final confirmed = DaretFinancialEngine.confirmPayout(
        payout: payout,
        actualCollectedMinor: 200000,
        paidAmountMinor: 200000,
        confirmedByUserId: 'u1',
      );

      expect(confirmed.status, PayoutStatus.partialWarning);
      expect(confirmed.hasShortfall, isTrue);
    });
  });
}

import 'dart:math';
import 'package:uuid/uuid.dart';
import '../../../core/utils/date_utils.dart';
import '../../daret/domain/daret_models.dart';

/// Pure financial & scheduling engine for Daret groups.
/// All monetary values are integer minor currency units (e.g. centimes).
class DaretFinancialEngine {
  static const _uuid = Uuid();

  /// Generates the complete cycle, expected contributions, and payout schedule
  /// for a Daret group. Payouts always start as [PayoutStatus.scheduled] and
  /// are NEVER auto-completed when their scheduled date passes.
  static GeneratedSchedule generateSchedule({
    required DaretGroup group,
    required List<DaretParticipant> participants,
  }) {
    if (participants.isEmpty) {
      throw ArgumentError('Cannot generate schedule with 0 participants');
    }

    final sorted = [...participants]
      ..sort((a, b) => a.payoutPosition.compareTo(b.payoutPosition));

    final cycles = <ContributionCycle>[];
    final expectedContributions = <ExpectedContribution>[];
    final payouts = <PayoutRecord>[];

    for (var i = 0; i < sorted.length; i++) {
      final recipient = sorted[i];
      final cycleNumber = i + 1;
      final cycleDate = DaretDateUtils.computeCycleDate(
        startDate: group.startDate,
        cycleIndex: i,
        frequency: group.frequency.name,
        customIntervalDays: group.customIntervalDays,
      );

      final dueDate = DateTime(
        cycleDate.year,
        cycleDate.month,
        group.paymentDeadlineDay.clamp(
          1,
          DaretDateUtils.daysInMonth(cycleDate.year, cycleDate.month),
        ),
      );
      final payoutDate = dueDate.add(Duration(days: group.gracePeriodDays));
      final cycleId = _uuid.v4();
      final expectedTotal = sorted.length * group.contributionAmountMinor;

      cycles.add(
        ContributionCycle(
          id: cycleId,
          groupId: group.id,
          cycleNumber: cycleNumber,
          startDate: cycleDate,
          dueDate: dueDate,
          payoutDate: payoutDate,
          recipientParticipantId: recipient.id,
          expectedTotalMinor: expectedTotal,
          status: i == 0 ? 'active' : 'upcoming',
        ),
      );

      for (final participant in sorted) {
        expectedContributions.add(
          ExpectedContribution(
            id: _uuid.v4(),
            groupId: group.id,
            cycleId: cycleId,
            participantId: participant.id,
            expectedAmountMinor: group.contributionAmountMinor,
            paidAmountMinor: 0,
            status: ContributionStatus.upcoming,
            dueDate: dueDate,
          ),
        );
      }

      payouts.add(
        PayoutRecord(
          id: _uuid.v4(),
          groupId: group.id,
          cycleId: cycleId,
          recipientParticipantId: recipient.id,
          scheduledDate: payoutDate,
          expectedAmountMinor: expectedTotal,
          actualCollectedMinor: 0,
          paidAmountMinor: 0,
          status: PayoutStatus.scheduled,
        ),
      );
    }

    return GeneratedSchedule(
      cycles: cycles,
      expectedContributions: expectedContributions,
      payouts: payouts,
    );
  }

  /// Fair Fisher-Yates random draw for payout positions (1..N).
  static List<DaretParticipant> randomizePayoutOrder(
    List<DaretParticipant> participants, {
    Random? random,
  }) {
    final rng = random ?? Random.secure();
    final copy = [...participants];
    for (var i = copy.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = copy[i];
      copy[i] = copy[j];
      copy[j] = tmp;
    }
    return [
      for (var i = 0; i < copy.length; i++)
        copy[i].copyWith(payoutPosition: i + 1),
    ];
  }

  /// Recomputes an [ExpectedContribution] from its [PaymentRecord] list,
  /// deduplicating by [idempotencyKey] and ignoring voided payments.
  static ExpectedContribution recomputeContribution({
    required ExpectedContribution current,
    required List<PaymentRecord> records,
    required DateTime today,
  }) {
    final seenKeys = <String>{};
    var confirmedTotal = 0;
    var hasPending = false;

    for (final r in records) {
      if (r.expectedContributionId != current.id) continue;
      if (!seenKeys.add(r.idempotencyKey)) continue; // prevent double counting
      if (r.isVoided) continue;

      if (r.isConfirmed) {
        confirmedTotal += r.amountMinor;
      } else {
        hasPending = true;
      }
    }

    final ContributionStatus nextStatus;
    if (confirmedTotal >= current.expectedAmountMinor) {
      nextStatus = ContributionStatus.paid;
    } else if (confirmedTotal > 0) {
      nextStatus = ContributionStatus.partiallyPaid;
    } else if (hasPending) {
      nextStatus = ContributionStatus.pending;
    } else if (today.isAfter(current.dueDate)) {
      nextStatus = ContributionStatus.overdue;
    } else {
      nextStatus = ContributionStatus.upcoming;
    }

    return ExpectedContribution(
      id: current.id,
      groupId: current.groupId,
      cycleId: current.cycleId,
      participantId: current.participantId,
      expectedAmountMinor: current.expectedAmountMinor,
      paidAmountMinor: confirmedTotal,
      status: nextStatus,
      dueDate: current.dueDate,
      reportedByParticipantAt: current.reportedByParticipantAt,
    );
  }

  /// Confirms an external payout manually. Flags [PayoutStatus.partialWarning]
  /// if [actualCollectedMinor] < [payout.expectedAmountMinor].
  static PayoutRecord confirmPayout({
    required PayoutRecord payout,
    required int actualCollectedMinor,
    required int paidAmountMinor,
    required String confirmedByUserId,
    String? notes,
    DateTime? confirmedAt,
  }) {
    if (paidAmountMinor <= 0) {
      throw ArgumentError('Payout amount must be greater than zero');
    }
    final isShortfall = actualCollectedMinor < payout.expectedAmountMinor ||
        paidAmountMinor < payout.expectedAmountMinor;

    return PayoutRecord(
      id: payout.id,
      groupId: payout.groupId,
      cycleId: payout.cycleId,
      recipientParticipantId: payout.recipientParticipantId,
      scheduledDate: payout.scheduledDate,
      expectedAmountMinor: payout.expectedAmountMinor,
      actualCollectedMinor: actualCollectedMinor,
      paidAmountMinor: paidAmountMinor,
      status: isShortfall ? PayoutStatus.partialWarning : PayoutStatus.completed,
      confirmedBy: confirmedByUserId,
      confirmedAt: confirmedAt ?? DateTime.now().toUtc(),
      notes: notes,
    );
  }
}

class GeneratedSchedule {
  const GeneratedSchedule({
    required this.cycles,
    required this.expectedContributions,
    required this.payouts,
  });

  final List<ContributionCycle> cycles;
  final List<ExpectedContribution> expectedContributions;
  final List<PayoutRecord> payouts;
}

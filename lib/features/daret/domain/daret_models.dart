import 'package:equatable/equatable.dart';

enum DaretStatus { draft, active, paused, completed, cancelled, archived }

enum PaymentFrequency { weekly, biweekly, monthly, custom }

enum MemberRole { organizer, participant }

enum ParticipantType { registered, manual }

enum ContributionStatus { upcoming, pending, partiallyPaid, paid, overdue }

enum PayoutStatus { scheduled, ready, completed, partialWarning, cancelled }

class DaretGroup extends Equatable {
  const DaretGroup({
    required this.id,
    required this.organizerId,
    required this.name,
    this.description,
    this.iconCode = 'savings',
    this.colorHex = '#176B4D',
    this.currencyCode = 'MAD',
    required this.startDate,
    required this.participantCount,
    required this.contributionAmountMinor,
    this.frequency = PaymentFrequency.monthly,
    this.customIntervalDays,
    this.paymentDeadlineDay = 5,
    this.gracePeriodDays = 3,
    this.status = DaretStatus.draft,
    this.settingsLockedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String organizerId;
  final String name;
  final String? description;
  final String iconCode;
  final String colorHex;
  final String currencyCode;
  final DateTime startDate;
  final int participantCount;
  final int contributionAmountMinor;
  final PaymentFrequency frequency;
  final int? customIntervalDays;
  final int paymentDeadlineDay;
  final int gracePeriodDays;
  final DaretStatus status;
  final DateTime? settingsLockedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  int get totalPayoutPerCycleMinor =>
      participantCount * contributionAmountMinor;

  int get totalCycles => participantCount;

  int get totalPerParticipantMinor =>
      participantCount * contributionAmountMinor;

  DaretGroup copyWith({
    String? name,
    String? description,
    String? iconCode,
    String? colorHex,
    String? currencyCode,
    DateTime? startDate,
    int? participantCount,
    int? contributionAmountMinor,
    PaymentFrequency? frequency,
    int? customIntervalDays,
    int? paymentDeadlineDay,
    int? gracePeriodDays,
    DaretStatus? status,
    DateTime? settingsLockedAt,
    DateTime? updatedAt,
  }) {
    return DaretGroup(
      id: id,
      organizerId: organizerId,
      name: name ?? this.name,
      description: description ?? this.description,
      iconCode: iconCode ?? this.iconCode,
      colorHex: colorHex ?? this.colorHex,
      currencyCode: currencyCode ?? this.currencyCode,
      startDate: startDate ?? this.startDate,
      participantCount: participantCount ?? this.participantCount,
      contributionAmountMinor:
          contributionAmountMinor ?? this.contributionAmountMinor,
      frequency: frequency ?? this.frequency,
      customIntervalDays: customIntervalDays ?? this.customIntervalDays,
      paymentDeadlineDay: paymentDeadlineDay ?? this.paymentDeadlineDay,
      gracePeriodDays: gracePeriodDays ?? this.gracePeriodDays,
      status: status ?? this.status,
      settingsLockedAt: settingsLockedAt ?? this.settingsLockedAt,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        organizerId,
        name,
        description,
        colorHex,
        currencyCode,
        startDate,
        participantCount,
        contributionAmountMinor,
        frequency,
        customIntervalDays,
        status,
        updatedAt,
      ];
}

class DaretParticipant extends Equatable {
  const DaretParticipant({
    required this.id,
    required this.groupId,
    this.userId,
    required this.displayName,
    this.phoneNumber,
    this.type = ParticipantType.manual,
    required this.payoutPosition,
    this.avatarUrl,
    this.isActive = true,
  });

  final String id;
  final String groupId;
  final String? userId;
  final String displayName;
  final String? phoneNumber;
  final ParticipantType type;
  final int payoutPosition;
  final String? avatarUrl;
  final bool isActive;

  DaretParticipant copyWith({
    String? userId,
    String? displayName,
    String? phoneNumber,
    ParticipantType? type,
    int? payoutPosition,
    bool? isActive,
  }) {
    return DaretParticipant(
      id: id,
      groupId: groupId,
      userId: userId ?? this.userId,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      type: type ?? this.type,
      payoutPosition: payoutPosition ?? this.payoutPosition,
      avatarUrl: avatarUrl,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  List<Object?> get props =>
      [id, groupId, userId, displayName, type, payoutPosition, isActive];
}

class ContributionCycle extends Equatable {
  const ContributionCycle({
    required this.id,
    required this.groupId,
    required this.cycleNumber,
    required this.startDate,
    required this.dueDate,
    required this.payoutDate,
    required this.recipientParticipantId,
    required this.expectedTotalMinor,
    this.status = 'upcoming',
  });

  final String id;
  final String groupId;
  final int cycleNumber;
  final DateTime startDate;
  final DateTime dueDate;
  final DateTime payoutDate;
  final String recipientParticipantId;
  final int expectedTotalMinor;
  final String status;

  @override
  List<Object?> get props => [
        id,
        groupId,
        cycleNumber,
        dueDate,
        payoutDate,
        recipientParticipantId,
        expectedTotalMinor,
        status,
      ];
}

class ExpectedContribution extends Equatable {
  const ExpectedContribution({
    required this.id,
    required this.groupId,
    required this.cycleId,
    required this.participantId,
    required this.expectedAmountMinor,
    this.paidAmountMinor = 0,
    this.status = ContributionStatus.upcoming,
    required this.dueDate,
    this.reportedByParticipantAt,
  });

  final String id;
  final String groupId;
  final String cycleId;
  final String participantId;
  final int expectedAmountMinor;
  final int paidAmountMinor;
  final ContributionStatus status;
  final DateTime dueDate;
  final DateTime? reportedByParticipantAt;

  int get remainingAmountMinor =>
      (expectedAmountMinor - paidAmountMinor).clamp(0, expectedAmountMinor);

  @override
  List<Object?> get props => [
        id,
        groupId,
        cycleId,
        participantId,
        expectedAmountMinor,
        paidAmountMinor,
        status,
        dueDate,
      ];
}

class PaymentRecord extends Equatable {
  const PaymentRecord({
    required this.id,
    required this.groupId,
    required this.expectedContributionId,
    required this.participantId,
    required this.recordedByUserId,
    required this.amountMinor,
    required this.paymentDate,
    this.paymentMethod = 'cash',
    this.reference,
    this.notes,
    this.receiptPath,
    required this.idempotencyKey,
    this.isConfirmed = true,
    this.confirmedBy,
    this.confirmedAt,
    this.isVoided = false,
    this.voidReason,
    required this.createdAt,
  });

  final String id;
  final String groupId;
  final String expectedContributionId;
  final String participantId;
  final String recordedByUserId;
  final int amountMinor;
  final DateTime paymentDate;
  final String paymentMethod;
  final String? reference;
  final String? notes;
  final String? receiptPath;
  final String idempotencyKey;
  final bool isConfirmed;
  final String? confirmedBy;
  final DateTime? confirmedAt;
  final bool isVoided;
  final String? voidReason;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
        id,
        expectedContributionId,
        amountMinor,
        idempotencyKey,
        isConfirmed,
        isVoided,
      ];
}

class PayoutRecord extends Equatable {
  const PayoutRecord({
    required this.id,
    required this.groupId,
    required this.cycleId,
    required this.recipientParticipantId,
    required this.scheduledDate,
    required this.expectedAmountMinor,
    this.actualCollectedMinor = 0,
    this.paidAmountMinor = 0,
    this.status = PayoutStatus.scheduled,
    this.confirmedBy,
    this.confirmedAt,
    this.notes,
  });

  final String id;
  final String groupId;
  final String cycleId;
  final String recipientParticipantId;
  final DateTime scheduledDate;
  final int expectedAmountMinor;
  final int actualCollectedMinor;
  final int paidAmountMinor;
  final PayoutStatus status;
  final String? confirmedBy;
  final DateTime? confirmedAt;
  final String? notes;

  bool get hasShortfall => actualCollectedMinor < expectedAmountMinor;

  @override
  List<Object?> get props => [
        id,
        cycleId,
        recipientParticipantId,
        expectedAmountMinor,
        actualCollectedMinor,
        paidAmountMinor,
        status,
        confirmedAt,
      ];
}

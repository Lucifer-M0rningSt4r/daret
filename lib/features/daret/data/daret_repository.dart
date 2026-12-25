import 'dart:convert';
import 'dart:math';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/local_database.dart';
import '../../../core/providers/app_providers.dart';
import '../../contributions/domain/contribution_engine.dart';
import '../domain/daret_models.dart';

final daretRepositoryProvider = Provider<DaretRepository>((ref) {
  return DaretRepository(
    db: ref.watch(localDatabaseProvider),
    supabase: ref.watch(supabaseClientProvider),
  );
});

final daretGroupsStreamProvider = StreamProvider<List<DaretGroup>>((ref) {
  return ref.watch(daretRepositoryProvider).watchGroups();
});

class GroupBundle {
  const GroupBundle({
    required this.group,
    required this.participants,
    required this.cycles,
    required this.contributions,
    required this.payments,
    required this.payouts,
  });

  final DaretGroup group;
  final List<DaretParticipant> participants;
  final List<ContributionCycle> cycles;
  final List<ExpectedContribution> contributions;
  final List<PaymentRecord> payments;
  final List<PayoutRecord> payouts;
}

final groupBundleProvider =
    FutureProvider.family<GroupBundle?, String>((ref, groupId) {
  return ref.watch(daretRepositoryProvider).getGroupBundle(groupId);
});

class DaretRepository {
  DaretRepository({
    required LocalDatabase db,
    required SupabaseClient? supabase,
  })  : _db = db,
        _supabase = supabase;

  final LocalDatabase _db;
  final SupabaseClient? _supabase;
  static const _uuid = Uuid();

  Stream<List<DaretGroup>> watchGroups() {
    return (_db.select(_db.localGroups)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch()
        .map((rows) => rows.map(_mapGroup).toList());
  }

  Future<GroupBundle?> getGroupBundle(String groupId) async {
    final gRow = await (_db.select(_db.localGroups)
          ..where((t) => t.id.equals(groupId)))
        .getSingleOrNull();
    if (gRow == null) return null;

    final pRows = await (_db.select(_db.localParticipants)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.asc(t.payoutPosition)]))
        .get();

    final cRows = await (_db.select(_db.localCycles)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.asc(t.cycleNumber)]))
        .get();

    final ecRows = await (_db.select(_db.localExpectedContributions)
          ..where((t) => t.groupId.equals(groupId)))
        .get();

    final prRows = await (_db.select(_db.localPaymentRecords)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();

    final poRows = await (_db.select(_db.localPayoutRecords)
          ..where((t) => t.groupId.equals(groupId))
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledDate)]))
        .get();

    return GroupBundle(
      group: _mapGroup(gRow),
      participants: pRows
          .map(
            (r) => DaretParticipant(
              id: r.id,
              groupId: r.groupId,
              userId: r.userId,
              displayName: r.displayName,
              phoneNumber: r.phoneNumber,
              type: r.participantType == 'registered'
                  ? ParticipantType.registered
                  : ParticipantType.manual,
              payoutPosition: r.payoutPosition,
              isActive: r.isActive,
            ),
          )
          .toList(),
      cycles: cRows
          .map(
            (r) => ContributionCycle(
              id: r.id,
              groupId: r.groupId,
              cycleNumber: r.cycleNumber,
              startDate: r.startDate,
              dueDate: r.dueDate,
              payoutDate: r.payoutDate,
              recipientParticipantId: r.recipientParticipantId,
              expectedTotalMinor: r.expectedTotalMinor,
              status: r.status,
            ),
          )
          .toList(),
      contributions: ecRows
          .map(
            (r) => ExpectedContribution(
              id: r.id,
              groupId: r.groupId,
              cycleId: r.cycleId,
              participantId: r.participantId,
              expectedAmountMinor: r.expectedAmountMinor,
              paidAmountMinor: r.paidAmountMinor,
              status: ContributionStatus.values.firstWhere(
                (e) => e.name == r.status || _snake(e.name) == r.status,
                orElse: () => ContributionStatus.upcoming,
              ),
              dueDate: r.dueDate,
            ),
          )
          .toList(),
      payments: prRows
          .map(
            (r) => PaymentRecord(
              id: r.id,
              groupId: r.groupId,
              expectedContributionId: r.expectedContributionId,
              participantId: r.participantId,
              recordedByUserId: r.recordedByUserId,
              amountMinor: r.amountMinor,
              paymentDate: r.paymentDate,
              paymentMethod: r.paymentMethod,
              reference: r.reference,
              notes: r.notes,
              receiptPath: r.receiptPath,
              idempotencyKey: r.idempotencyKey,
              isConfirmed: r.isConfirmed,
              isVoided: r.isVoided,
              createdAt: r.createdAt,
            ),
          )
          .toList(),
      payouts: poRows
          .map(
            (r) => PayoutRecord(
              id: r.id,
              groupId: r.groupId,
              cycleId: r.cycleId,
              recipientParticipantId: r.recipientParticipantId,
              scheduledDate: r.scheduledDate,
              expectedAmountMinor: r.expectedAmountMinor,
              actualCollectedMinor: r.actualCollectedMinor,
              paidAmountMinor: r.paidAmountMinor,
              status: PayoutStatus.values.firstWhere(
                (e) => e.name == r.status || _snake(e.name) == r.status,
                orElse: () => PayoutStatus.scheduled,
              ),
              confirmedBy: r.confirmedBy,
              confirmedAt: r.confirmedAt,
              notes: r.notes,
            ),
          )
          .toList(),
    );
  }

  /// Creates a Daret group, its participants, and full generated schedule atomically.
  Future<DaretGroup> createAndActivateGroup({
    required DaretGroup group,
    required List<DaretParticipant> participants,
    required bool isGuest,
  }) async {
    final schedule = DaretFinancialEngine.generateSchedule(
      group: group,
      participants: participants,
    );

    await _db.transaction(() async {
      await _db.into(_db.localGroups).insert(
            LocalGroupsCompanion.insert(
              id: group.id,
              organizerId: group.organizerId,
              name: group.name,
              description: Value(group.description),
              iconCode: Value(group.iconCode),
              colorHex: Value(group.colorHex),
              currencyCode: Value(group.currencyCode),
              startDate: group.startDate,
              participantCount: group.participantCount,
              contributionAmountMinor: group.contributionAmountMinor,
              frequency: Value(group.frequency.name),
              customIntervalDays: Value(group.customIntervalDays),
              paymentDeadlineDay: Value(group.paymentDeadlineDay),
              gracePeriodDays: Value(group.gracePeriodDays),
              status: Value(group.status.name),
              settingsLockedAt: Value(group.settingsLockedAt),
              isGuestLocal: Value(isGuest),
              createdAt: group.createdAt,
              updatedAt: group.updatedAt,
            ),
          );

      for (final p in participants) {
        await _db.into(_db.localParticipants).insert(
              LocalParticipantsCompanion.insert(
                id: p.id,
                groupId: group.id,
                userId: Value(p.userId),
                displayName: p.displayName,
                phoneNumber: Value(p.phoneNumber),
                participantType: Value(p.type.name),
                payoutPosition: p.payoutPosition,
                isActive: Value(p.isActive),
              ),
            );
      }

      for (final c in schedule.cycles) {
        await _db.into(_db.localCycles).insert(
              LocalCyclesCompanion.insert(
                id: c.id,
                groupId: c.groupId,
                cycleNumber: c.cycleNumber,
                startDate: c.startDate,
                dueDate: c.dueDate,
                payoutDate: c.payoutDate,
                recipientParticipantId: c.recipientParticipantId,
                expectedTotalMinor: c.expectedTotalMinor,
                status: Value(c.status),
              ),
            );
      }

      for (final ec in schedule.expectedContributions) {
        await _db.into(_db.localExpectedContributions).insert(
              LocalExpectedContributionsCompanion.insert(
                id: ec.id,
                groupId: ec.groupId,
                cycleId: ec.cycleId,
                participantId: ec.participantId,
                expectedAmountMinor: ec.expectedAmountMinor,
                paidAmountMinor: Value(ec.paidAmountMinor),
                status: Value(ec.status.name),
                dueDate: ec.dueDate,
              ),
            );
      }

      for (final po in schedule.payouts) {
        await _db.into(_db.localPayoutRecords).insert(
              LocalPayoutRecordsCompanion.insert(
                id: po.id,
                groupId: po.groupId,
                cycleId: po.cycleId,
                recipientParticipantId: po.recipientParticipantId,
                scheduledDate: po.scheduledDate,
                expectedAmountMinor: po.expectedAmountMinor,
              ),
            );
      }

      if (!isGuest) {
        await _enqueueSync(
          entityType: 'daret_group',
          entityId: group.id,
          operation: 'upsert',
          payload: {
            'id': group.id,
            'organizer_id': group.organizerId,
            'name': group.name,
            'description': group.description,
            'color_hex': group.colorHex,
            'currency_code': group.currencyCode,
            'start_date': group.startDate.toIso8601String().split('T').first,
            'participant_count': group.participantCount,
            'contribution_amount_minor': group.contributionAmountMinor,
            'frequency': group.frequency.name,
            'custom_interval_days': group.customIntervalDays,
            'payment_deadline_day': group.paymentDeadlineDay,
            'grace_period_days': group.gracePeriodDays,
            'status': group.status.name,
          },
        );
      }
    });

    return group;
  }

  /// Records a payment idempotently and recomputes the expected contribution.
  Future<void> recordPayment({
    required ExpectedContribution contribution,
    required int amountMinor,
    required String recordedByUserId,
    required String paymentMethod,
    String? reference,
    String? notes,
    bool isConfirmed = true,
    bool isGuest = false,
  }) async {
    if (amountMinor <= 0) {
      throw ArgumentError('Payment amount must be greater than 0');
    }

    final paymentId = _uuid.v4();
    final idempotencyKey = _uuid.v4();
    final now = DateTime.now().toUtc();

    await _db.transaction(() async {
      await _db.into(_db.localPaymentRecords).insert(
            LocalPaymentRecordsCompanion.insert(
              id: paymentId,
              groupId: contribution.groupId,
              expectedContributionId: contribution.id,
              participantId: contribution.participantId,
              recordedByUserId: recordedByUserId,
              amountMinor: amountMinor,
              paymentDate: now,
              paymentMethod: Value(paymentMethod),
              reference: Value(reference),
              notes: Value(notes),
              idempotencyKey: idempotencyKey,
              isConfirmed: Value(isConfirmed),
              createdAt: now,
            ),
          );

      final existingRows = await (_db.select(_db.localPaymentRecords)
            ..where((t) => t.expectedContributionId.equals(contribution.id)))
          .get();

      final records = existingRows
          .map(
            (r) => PaymentRecord(
              id: r.id,
              groupId: r.groupId,
              expectedContributionId: r.expectedContributionId,
              participantId: r.participantId,
              recordedByUserId: r.recordedByUserId,
              amountMinor: r.amountMinor,
              paymentDate: r.paymentDate,
              idempotencyKey: r.idempotencyKey,
              isConfirmed: r.isConfirmed,
              isVoided: r.isVoided,
              createdAt: r.createdAt,
            ),
          )
          .toList();

      final recomputed = DaretFinancialEngine.recomputeContribution(
        current: contribution,
        records: records,
        today: now,
      );

      await (_db.update(_db.localExpectedContributions)
            ..where((t) => t.id.equals(contribution.id)))
          .write(
        LocalExpectedContributionsCompanion(
          paidAmountMinor: Value(recomputed.paidAmountMinor),
          status: Value(recomputed.status.name),
        ),
      );

      if (!isGuest) {
        await _enqueueSync(
          entityType: 'payment_record',
          entityId: paymentId,
          operation: 'upsert',
          payload: {
            'id': paymentId,
            'group_id': contribution.groupId,
            'expected_contribution_id': contribution.id,
            'participant_id': contribution.participantId,
            'recorded_by_user_id': recordedByUserId,
            'amount_minor': amountMinor,
            'payment_date': now.toIso8601String().split('T').first,
            'payment_method': paymentMethod,
            'reference': reference,
            'notes': notes,
            'idempotency_key': idempotencyKey,
            'is_confirmed': isConfirmed,
          },
        );
      }
    });
  }

  /// Manually confirms a payout (never auto-completed by date).
  Future<void> confirmPayout({
    required PayoutRecord payout,
    required int actualCollectedMinor,
    required int paidAmountMinor,
    required String confirmedByUserId,
    String? notes,
    bool isGuest = false,
  }) async {
    final updated = DaretFinancialEngine.confirmPayout(
      payout: payout,
      actualCollectedMinor: actualCollectedMinor,
      paidAmountMinor: paidAmountMinor,
      confirmedByUserId: confirmedByUserId,
      notes: notes,
    );

    await _db.transaction(() async {
      await (_db.update(_db.localPayoutRecords)
            ..where((t) => t.id.equals(payout.id)))
          .write(
        LocalPayoutRecordsCompanion(
          actualCollectedMinor: Value(updated.actualCollectedMinor),
          paidAmountMinor: Value(updated.paidAmountMinor),
          status: Value(updated.status.name),
          confirmedBy: Value(updated.confirmedBy),
          confirmedAt: Value(updated.confirmedAt),
          notes: Value(updated.notes),
        ),
      );

      await (_db.update(_db.localCycles)
            ..where((t) => t.id.equals(payout.cycleId)))
          .write(const LocalCyclesCompanion(status: Value('completed')));

      if (!isGuest) {
        await _enqueueSync(
          entityType: 'payout_record',
          entityId: payout.id,
          operation: 'confirm_payout',
          payload: {
            'id': payout.id,
            'actual_collected_minor': updated.actualCollectedMinor,
            'paid_amount_minor': updated.paidAmountMinor,
            'status': updated.status == PayoutStatus.partialWarning
                ? 'partial_warning'
                : 'completed',
            'confirmed_by': confirmedByUserId,
            'confirmed_at': updated.confirmedAt?.toIso8601String(),
            'notes': notes,
          },
        );
      }
    });
  }

  Future<void> updateGroupStatus(String groupId, DaretStatus status) async {
    await (_db.update(_db.localGroups)..where((t) => t.id.equals(groupId))).write(
      LocalGroupsCompanion(
        status: Value(status.name),
        updatedAt: Value(DateTime.now().toUtc()),
      ),
    );
  }

  Future<String> generateInviteCode(String groupId) async {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    final code = List.generate(8, (_) => chars[rng.nextInt(chars.length)]).join();

    final client = _supabase;
    if (client != null && client.auth.currentSession != null) {
      await client.from('invitations').insert({
        'group_id': groupId,
        'created_by': client.auth.currentUser!.id,
        'token_hash': _uuid.v4(),
        'invite_code': code,
        'expires_at': DateTime.now()
            .toUtc()
            .add(const Duration(days: 7))
            .toIso8601String(),
      });
    }
    return code;
  }

  Future<void> joinByInviteCode(String code) async {
    final client = _supabase;
    if (client == null || client.auth.currentSession == null) {
      throw StateError('Sign in required to join a cloud Daret group');
    }
    await client.rpc('accept_group_invitation', params: {'p_invite_code': code});
  }

  Future<void> _enqueueSync({
    required String entityType,
    required String entityId,
    required String operation,
    required Map<String, dynamic> payload,
  }) async {
    await _db.into(_db.syncOutbox).insert(
          SyncOutboxCompanion.insert(
            id: _uuid.v4(),
            entityType: entityType,
            entityId: entityId,
            operation: operation,
            payloadJson: jsonEncode(payload),
            idempotencyKey: _uuid.v4(),
            createdAt: DateTime.now().toUtc(),
          ),
        );
  }

  DaretGroup _mapGroup(LocalGroup r) {
    return DaretGroup(
      id: r.id,
      organizerId: r.organizerId,
      name: r.name,
      description: r.description,
      iconCode: r.iconCode,
      colorHex: r.colorHex,
      currencyCode: r.currencyCode,
      startDate: r.startDate,
      participantCount: r.participantCount,
      contributionAmountMinor: r.contributionAmountMinor,
      frequency: PaymentFrequency.values.firstWhere(
        (e) => e.name == r.frequency,
        orElse: () => PaymentFrequency.monthly,
      ),
      customIntervalDays: r.customIntervalDays,
      paymentDeadlineDay: r.paymentDeadlineDay,
      gracePeriodDays: r.gracePeriodDays,
      status: DaretStatus.values.firstWhere(
        (e) => e.name == r.status,
        orElse: () => DaretStatus.draft,
      ),
      settingsLockedAt: r.settingsLockedAt,
      createdAt: r.createdAt,
      updatedAt: r.updatedAt,
    );
  }

  String _snake(String camel) =>
      camel.replaceAllMapped(RegExp(r'[A-Z]'), (m) => '_${m[0]!.toLowerCase()}');
}

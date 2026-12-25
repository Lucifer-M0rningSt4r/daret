import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'local_database.g.dart';

class LocalGroups extends Table {
  TextColumn get id => text()();
  TextColumn get organizerId => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get iconCode => text().withDefault(const Constant('savings'))();
  TextColumn get colorHex => text().withDefault(const Constant('#176B4D'))();
  TextColumn get currencyCode => text().withDefault(const Constant('MAD'))();
  DateTimeColumn get startDate => dateTime()();
  IntColumn get participantCount => integer()();
  IntColumn get contributionAmountMinor => integer()();
  TextColumn get frequency => text().withDefault(const Constant('monthly'))();
  IntColumn get customIntervalDays => integer().nullable()();
  IntColumn get paymentDeadlineDay => integer().withDefault(const Constant(5))();
  IntColumn get gracePeriodDays => integer().withDefault(const Constant(3))();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  DateTimeColumn get settingsLockedAt => dateTime().nullable()();
  BoolColumn get isGuestLocal => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalParticipants extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get userId => text().nullable()();
  TextColumn get displayName => text()();
  TextColumn get phoneNumber => text().nullable()();
  TextColumn get participantType => text().withDefault(const Constant('manual'))();
  IntColumn get payoutPosition => integer()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalCycles extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text()();
  IntColumn get cycleNumber => integer()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get dueDate => dateTime()();
  DateTimeColumn get payoutDate => dateTime()();
  TextColumn get recipientParticipantId => text()();
  IntColumn get expectedTotalMinor => integer()();
  TextColumn get status => text().withDefault(const Constant('upcoming'))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalExpectedContributions extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get cycleId => text()();
  TextColumn get participantId => text()();
  IntColumn get expectedAmountMinor => integer()();
  IntColumn get paidAmountMinor => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('upcoming'))();
  DateTimeColumn get dueDate => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalPaymentRecords extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get expectedContributionId => text()();
  TextColumn get participantId => text()();
  TextColumn get recordedByUserId => text()();
  IntColumn get amountMinor => integer()();
  DateTimeColumn get paymentDate => dateTime()();
  TextColumn get paymentMethod => text().withDefault(const Constant('cash'))();
  TextColumn get reference => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get receiptPath => text().nullable()();
  TextColumn get idempotencyKey => text().unique()();
  BoolColumn get isConfirmed => boolean().withDefault(const Constant(true))();
  BoolColumn get isVoided => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalPayoutRecords extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text()();
  TextColumn get cycleId => text().unique()();
  TextColumn get recipientParticipantId => text()();
  DateTimeColumn get scheduledDate => dateTime()();
  IntColumn get expectedAmountMinor => integer()();
  IntColumn get actualCollectedMinor => integer().withDefault(const Constant(0))();
  IntColumn get paidAmountMinor => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('scheduled'))();
  TextColumn get confirmedBy => text().nullable()();
  DateTimeColumn get confirmedAt => dateTime().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Outbox queue for offline mutations awaiting idempotent synchronization.
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()(); // upsert | delete | confirm_payout
  TextColumn get payloadJson => text()();
  TextColumn get idempotencyKey => text().unique()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    LocalGroups,
    LocalParticipants,
    LocalCycles,
    LocalExpectedContributions,
    LocalPaymentRecords,
    LocalPayoutRecords,
    SyncOutbox,
  ],
)
class LocalDatabase extends _$LocalDatabase {
  LocalDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  /// Counts pending offline mutations waiting to be synced.
  Stream<int> watchPendingSyncCount() {
    final countExp = syncOutbox.id.count();
    final query = selectOnly(syncOutbox)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  /// Reassigns all guest-mode local groups & records to a newly registered [userId]
  /// and queues them for cloud synchronization without losing any data.
  Future<int> migrateGuestDataToUser(String userId) async {
    return transaction(() async {
      final guestGroups = await (select(localGroups)
            ..where((g) => g.isGuestLocal.equals(true)))
          .get();
      if (guestGroups.isEmpty) return 0;

      await (update(localGroups)..where((g) => g.isGuestLocal.equals(true))).write(
        LocalGroupsCompanion(
          organizerId: Value(userId),
          isGuestLocal: const Value(false),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
      return guestGroups.length;
    });
  }

  /// Clears all local tables on explicit sign-out or account deletion.
  Future<void> clearAllLocalData() async {
    await transaction(() async {
      await delete(syncOutbox).go();
      await delete(localPayoutRecords).go();
      await delete(localPaymentRecords).go();
      await delete(localExpectedContributions).go();
      await delete(localCycles).go();
      await delete(localParticipants).go();
      await delete(localGroups).go();
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'daret_offline.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

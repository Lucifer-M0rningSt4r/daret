import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:daret/core/database/local_database.dart';
import 'package:daret/features/daret/data/daret_repository.dart';
import 'package:daret/features/daret/domain/daret_models.dart';

void main() {
  late LocalDatabase db;
  late DaretRepository repo;

  setUp(() {
    db = LocalDatabase(NativeDatabase.memory());
    repo = DaretRepository(db: db, supabase: null);
  });

  tearDown(() async {
    await db.close();
  });

  test('guest mode creates Daret locally and migrates to registered user without data loss', () async {
    final now = DateTime.now().toUtc();
    final group = DaretGroup(
      id: 'g-guest-1',
      organizerId: 'guest-123',
      name: 'Guest Daret',
      startDate: now,
      participantCount: 2,
      contributionAmountMinor: 50000,
      status: DaretStatus.active,
      createdAt: now,
      updatedAt: now,
    );

    final participants = [
      const DaretParticipant(
          id: 'p1', groupId: 'g-guest-1', displayName: 'Ali', payoutPosition: 1),
      const DaretParticipant(
          id: 'p2', groupId: 'g-guest-1', displayName: 'Sara', payoutPosition: 2),
    ];

    await repo.createAndActivateGroup(
      group: group,
      participants: participants,
      isGuest: true,
    );

    final migratedCount = await db.migrateGuestDataToUser('auth-user-999');
    expect(migratedCount, 1);

    final bundle = await repo.getGroupBundle('g-guest-1');
    expect(bundle, isNotNull);
    expect(bundle!.group.organizerId, 'auth-user-999');
    expect(bundle.participants.length, 2);
    expect(bundle.cycles.length, 2);
  });
}

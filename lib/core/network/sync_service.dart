import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/local_database.dart';
import '../providers/app_providers.dart';

final syncServiceProvider = Provider<OfflineSyncService>((ref) {
  final service = OfflineSyncService(
    db: ref.watch(localDatabaseProvider),
    supabase: ref.watch(supabaseClientProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

class OfflineSyncService {
  OfflineSyncService({
    required LocalDatabase db,
    required SupabaseClient? supabase,
  })  : _db = db,
        _supabase = supabase;

  final LocalDatabase _db;
  final SupabaseClient? _supabase;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _isSyncing = false;

  void startListening() {
    _sub ??= Connectivity().onConnectivityChanged.listen((results) {
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      if (hasNetwork) {
        flushOutbox();
      }
    });
  }

  Future<int> flushOutbox() async {
    final client = _supabase;
    if (client == null || client.auth.currentSession == null || _isSyncing) {
      return 0;
    }

    _isSyncing = true;
    var synced = 0;

    try {
      final pending = await (_db.select(_db.syncOutbox)
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();

      for (final item in pending) {
        try {
          final payload = jsonDecode(item.payloadJson) as Map<String, dynamic>;
          await _dispatchItem(client, item.entityType, item.operation, payload);
          await (_db.delete(_db.syncOutbox)
                ..where((t) => t.id.equals(item.id)))
              .go();
          synced++;
        } catch (e) {
          await (_db.update(_db.syncOutbox)
                ..where((t) => t.id.equals(item.id)))
              .write(
            SyncOutboxCompanion(
              retryCount: Value(item.retryCount + 1),
              lastError: Value(e.toString()),
            ),
          );
        }
      }
    } finally {
      _isSyncing = false;
    }

    return synced;
  }

  Future<void> _dispatchItem(
    SupabaseClient client,
    String entityType,
    String operation,
    Map<String, dynamic> payload,
  ) async {
    switch (entityType) {
      case 'daret_group':
        await client.from('daret_groups').upsert(payload, onConflict: 'id');
        break;
      case 'payment_record':
        await client
            .from('payment_records')
            .upsert(payload, onConflict: 'idempotency_key');
        break;
      case 'payout_record':
        await client.from('payout_records').update(payload).eq('id', payload['id']);
        break;
    }
  }

  void dispose() {
    _sub?.cancel();
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../data/app_database.dart';

class SyncResult {
  final int pushed;
  final int inserted;
  final int updated;
  final int skippedDirtyLocal;
  final int remoteTotal;

  const SyncResult({
    required this.pushed,
    required this.inserted,
    required this.updated,
    required this.skippedDirtyLocal,
    required this.remoteTotal,
  });

  @override
  String toString() =>
      'pushed=$pushed, inserted=$inserted, updated=$updated, skipped=$skippedDirtyLocal, remote=$remoteTotal';
}

class SyncService {
  static const _uuid = Uuid();

  static int _asInt(dynamic v, {required int fallback}) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  static bool _asBool(dynamic v, {bool fallback = false}) {
    if (v == null) return fallback;
    if (v is bool) return v;
    if (v is int) return v != 0;
    if (v is num) return v.toInt() != 0;
    if (v is String) {
      final s = v.toLowerCase();
      if (s == 'true' || s == '1' || s == 'yes') return true;
      if (s == 'false' || s == '0' || s == 'no') return false;
    }
    return fallback;
  }

  static Future<SyncResult> syncNow(AppDatabase db) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw Exception('Not signed in');
    final uid = user.id;

    int pushed = 0;
    int inserted = 0;
    int updated = 0;
    int skipped = 0;

    // 1) PUSH dirty local notes (including ones created while signed-out)
    final dirtyNotes = await db.getDirtyNotesForUserOrNullUser(uid);

    for (final n in dirtyNotes) {
      final serverId = n.serverId ?? _uuid.v4();

      if (n.serverId == null || n.userId != uid) {
        await db.attachServerIdAndUser(
          localId: n.id,
          serverId: serverId,
          userId: uid,
        );
      }

      await Supabase.instance.client.from('notes').upsert({
        'id': serverId,
        'user_id': uid,
        'title': n.title,
        'body': n.body,
        'pinned': n.pinned == 1,
        'created_at_ms': n.createdAt ?? n.updatedAt,
        'updated_at_ms': n.updatedAt,
        'deleted_at_ms': n.deletedAt,
      });

      await db.markClean(n.id);
      pushed++;
    }

    // 2) PULL remote notes -> local
    final remote = await Supabase.instance.client
        .from('notes')
        .select()
        .eq('user_id', uid);

    final rows = (remote as List);
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    for (final row in rows) {
      final serverId = row['id'] as String;

      final title = (row['title'] ?? '') as String;
      final body = (row['body'] ?? '') as String;

      final pinned = _asBool(row['pinned']);

      final updatedAtMs = _asInt(
        row['updated_at_ms'] ?? row['updatedAtMs'] ?? row['updated_at'],
        fallback: nowMs,
      );

      final createdAtMs = _asInt(
        row['created_at_ms'] ?? row['createdAtMs'] ?? row['created_at'],
        fallback: updatedAtMs,
      );

      final deletedAtMs = row['deleted_at_ms'] == null
          ? null
          : _asInt(row['deleted_at_ms'], fallback: 0);

      final local = await db.findByServerId(serverId);

      if (local == null) {
        await db.insertFromRemote(
          serverId: serverId,
          userId: uid,
          title: title,
          body: body,
          createdAtMs: createdAtMs,
          updatedAtMs: updatedAtMs,
          pinned: pinned,
          deletedAtMs: deletedAtMs,
        );
        inserted++;
      } else {
        // don’t overwrite local edits
        if (local.dirty == 1) {
          skipped++;
          continue;
        }

        final localDeleted = local.deletedAt ?? 0;
        final remoteDeleted = deletedAtMs ?? 0;

        final shouldUpdate =
            updatedAtMs > local.updatedAt || remoteDeleted > localDeleted;

        if (shouldUpdate) {
          await db.updateFromRemote(
            localId: local.id,
            title: title,
            body: body,
            updatedAtMs: updatedAtMs,
            pinned: pinned,
            deletedAtMs: deletedAtMs,
          );
          updated++;
        }
      }
    }

    return SyncResult(
      pushed: pushed,
      inserted: inserted,
      updated: updated,
      skippedDirtyLocal: skipped,
      remoteTotal: rows.length,
    );
  }
}

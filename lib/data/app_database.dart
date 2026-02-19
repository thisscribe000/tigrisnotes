import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();

  // nesting: null = root
  IntColumn get parentId => integer().nullable()();

  // cloud identity (uuid string)
  TextColumn get serverId => text().nullable()();

  // auth.users id
  TextColumn get userId => text().nullable()();

  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();

  // millisecondsSinceEpoch (nullable for safe upgrades)
  IntColumn get createdAt => integer().nullable()();

  // millisecondsSinceEpoch
  IntColumn get updatedAt => integer()();

  // 0/1
  IntColumn get pinned => integer().withDefault(const Constant(0))();

  // 0 = clean, 1 = needs push
  IntColumn get dirty => integer().withDefault(const Constant(1))();

  // soft delete
  IntColumn get deletedAt => integer().nullable()();
}

@DriftDatabase(tables: [Notes])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.addColumn(notes, notes.pinned);
          }
          if (from < 3) {
            await migrator.addColumn(notes, notes.serverId);
            await migrator.addColumn(notes, notes.userId);
            await migrator.addColumn(notes, notes.createdAt);
            await migrator.addColumn(notes, notes.dirty);
            await migrator.addColumn(notes, notes.deletedAt);
          }
          if (from < 4) {
            await migrator.addColumn(notes, notes.parentId);
          }
        },
      );

  // ✅ Keep old method so your existing UI compiles
  Stream<List<Note>> watchAllNotes() => watchNotesInParent(null);

  // ✅ New method for nesting
  Stream<List<Note>> watchNotesInParent(int? parent) {
    final q = select(notes)
      ..where((t) {
        final inParent = parent == null
            ? t.parentId.isNull()
            : t.parentId.equals(parent);

        return t.deletedAt.isNull() & inParent;
      })
      ..orderBy([
        (t) => OrderingTerm.desc(t.pinned),
        (t) => OrderingTerm.desc(t.updatedAt),
      ]);

    return q.watch();
  }

  Future<int> createNote({
    required String title,
    required String body,
    required DateTime now,
    String? userId,
    int? parentId,
  }) {
    final ms = now.millisecondsSinceEpoch;

    return into(notes).insert(
      NotesCompanion.insert(
        parentId: Value(parentId),
        serverId: const Value(null),
        userId: Value(userId),
        title: Value(title),
        body: Value(body),
        createdAt: Value(ms),
        updatedAt: ms,
        pinned: const Value(0),
        dirty: const Value(1),
        deletedAt: const Value(null),
      ),
    );
  }

  Future<int> updateNote({
    required int id,
    required String title,
    required String body,
    required DateTime now,
  }) {
    return (update(notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(
        title: Value(title),
        body: Value(body),
        updatedAt: Value(now.millisecondsSinceEpoch),
        dirty: const Value(1),
      ),
    );
  }

  Future<void> setPinned(int id, bool pinned) async {
    await (update(notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(
        pinned: Value(pinned ? 1 : 0),
        dirty: const Value(1),
      ),
    );
  }

  Future<void> softDeleteNoteById(int id, DateTime now) async {
    await (update(notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(
        deletedAt: Value(now.millisecondsSinceEpoch),
        dirty: const Value(1),
      ),
    );
  }

  Future<void> restoreNoteById(int id) async {
    await (update(notes)..where((t) => t.id.equals(id))).write(
      const NotesCompanion(
        deletedAt: Value(null),
        dirty: Value(1),
      ),
    );
  }

  // ---- SYNC HELPERS ----

  Future<List<Note>> getDirtyNotesForUser(String userId) {
    return (select(notes)
          ..where((t) => t.userId.equals(userId) & t.dirty.equals(1)))
        .get();
  }

  // ✅ IMPORTANT: include notes created while signed-out (userId null)
  Future<List<Note>> getDirtyNotesForUserOrNullUser(String userId) {
    return (select(notes)
          ..where((t) =>
              t.dirty.equals(1) & (t.userId.equals(userId) | t.userId.isNull())))
        .get();
  }

  Future<void> attachServerIdAndUser({
    required int localId,
    required String serverId,
    required String userId,
  }) async {
    await (update(notes)..where((t) => t.id.equals(localId))).write(
      NotesCompanion(
        serverId: Value(serverId),
        userId: Value(userId),
      ),
    );
  }

  Future<Note?> findByServerId(String serverId) {
    return (select(notes)..where((t) => t.serverId.equals(serverId)))
        .getSingleOrNull();
  }

  Future<int> insertFromRemote({
    required String serverId,
    required String userId,
    required String title,
    required String body,
    required int createdAtMs,
    required int updatedAtMs,
    required bool pinned,
    required int? deletedAtMs,
    int? parentId,
  }) {
    return into(notes).insert(
      NotesCompanion.insert(
        parentId: Value(parentId),
        serverId: Value(serverId),
        userId: Value(userId),
        title: Value(title),
        body: Value(body),
        createdAt: Value(createdAtMs),
        updatedAt: updatedAtMs,
        pinned: Value(pinned ? 1 : 0),
        dirty: const Value(0),
        deletedAt: Value(deletedAtMs),
      ),
    );
  }

  Future<void> updateFromRemote({
    required int localId,
    required String title,
    required String body,
    required int updatedAtMs,
    required bool pinned,
    required int? deletedAtMs,
    int? parentId,
  }) async {
    await (update(notes)..where((t) => t.id.equals(localId))).write(
      NotesCompanion(
        parentId: Value(parentId),
        title: Value(title),
        body: Value(body),
        updatedAt: Value(updatedAtMs),
        pinned: Value(pinned ? 1 : 0),
        deletedAt: Value(deletedAtMs),
        dirty: const Value(0),
      ),
    );
  }

  Future<void> markClean(int localId) async {
    await (update(notes)..where((t) => t.id.equals(localId))).write(
      const NotesCompanion(dirty: Value(0)),
    );
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'tigrisnotes.sqlite'));
    return NativeDatabase(file);
  });
}

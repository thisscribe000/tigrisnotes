import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Notes extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get title => text().withDefault(const Constant(''))();

  TextColumn get body => text().withDefault(const Constant(''))();

  // millisecondsSinceEpoch
  IntColumn get updatedAt => integer()();

  // 0 = not pinned, 1 = pinned
  IntColumn get pinned => integer().withDefault(const Constant(0))();
}

@DriftDatabase(tables: [Notes])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (migrator, from, to) async {
          if (from < 2) {
            await migrator.addColumn(notes, notes.pinned);
          }
        },
      );

  Stream<List<Note>> watchAllNotes() {
    return (select(notes)
          ..orderBy([
            (t) => OrderingTerm.desc(t.pinned),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch();
  }

  Future<int> createNote({
    required String title,
    required String body,
    required DateTime updatedAt,
  }) {
    return into(notes).insert(
      NotesCompanion.insert(
        title: Value(title),
        body: Value(body),
        updatedAt: updatedAt.millisecondsSinceEpoch,
      ),
    );
  }

  Future<int> updateNote({
    required int id,
    required String title,
    required String body,
    required DateTime updatedAt,
  }) {
    return (update(notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(
        title: Value(title),
        body: Value(body),
        updatedAt: Value(updatedAt.millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> deleteNoteById(int id) async {
    await (delete(notes)..where((t) => t.id.equals(id))).go();
  }

  Future<void> setPinned(int id, bool pinned) async {
    await (update(notes)..where((t) => t.id.equals(id))).write(
      NotesCompanion(pinned: Value(pinned ? 1 : 0)),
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

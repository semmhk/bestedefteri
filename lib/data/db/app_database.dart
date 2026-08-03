import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class Recordings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get filePath => text()();          // WAV dosya yolu
  IntColumn get durationMs => integer()();
  TextColumn get source => text()();            // 'gitar' | 'pad'
  IntColumn get keyRoot => integer().nullable()();
  TextColumn get scaleMode => text().nullable()();
  RealColumn get bpm => real().nullable()();
  TextColumn get notesJson => text().nullable()(); // düzeltilmiş/hesaplanmış notalar
  DateTimeColumn get createdAt => dateTime()();
}

@DriftDatabase(tables: [Recordings])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 1;
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'db.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

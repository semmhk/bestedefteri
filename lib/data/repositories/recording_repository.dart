import 'dart:io';

import 'package:drift/drift.dart';

import '../db/app_database.dart';

class RecordingRepository {
  final AppDatabase _db;

  RecordingRepository(this._db);

  Value<T> _val<T>(T? value) =>
      value == null ? const Value.absent() : Value(value);

  /// Watch all recordings ordered by creation date descending
  Stream<List<Recording>> watchAllRecordings() {
    return (_db.select(_db.recordings)
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc)
          ]))
        .watch();
  }

  /// Get all recordings once
  Future<List<Recording>> getAllRecordings() {
    return (_db.select(_db.recordings)
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc)
          ]))
        .get();
  }

  /// Get recording by ID
  Future<Recording?> getRecordingById(int id) {
    return (_db.select(_db.recordings)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// Insert new recording
  Future<int> insertRecording({
    required String title,
    required String filePath,
    required int durationMs,
    required String source,
    int? keyRoot,
    String? scaleMode,
    double? bpm,
    String? notesJson,
  }) {
    return _db.into(_db.recordings).insert(
          RecordingsCompanion.insert(
            title: title,
            filePath: filePath,
            durationMs: durationMs,
            source: source,
            keyRoot: _val(keyRoot),
            scaleMode: _val(scaleMode),
            bpm: _val(bpm),
            notesJson: _val(notesJson),
            createdAt: DateTime.now(),
          ),
        );
  }

  /// Update notesJson, bpm, title, key, scale for a recording.
  /// Null values use Value.absent() so existing DB columns are preserved!
  Future<bool> updateRecordingNotes(
    int id, {
    required String notesJson,
    double? bpm,
    int? keyRoot,
    String? scaleMode,
  }) async {
    final updatedRows = await (_db.update(_db.recordings)
          ..where((t) => t.id.equals(id)))
        .write(
      RecordingsCompanion(
        notesJson: Value(notesJson),
        bpm: _val(bpm),
        keyRoot: _val(keyRoot),
        scaleMode: _val(scaleMode),
      ),
    );
    return updatedRows > 0;
  }

  /// Update title
  Future<bool> updateTitle(int id, String newTitle) async {
    final count = await (_db.update(_db.recordings)
          ..where((t) => t.id.equals(id)))
        .write(RecordingsCompanion(title: Value(newTitle)));
    return count > 0;
  }

  /// Update BPM
  Future<bool> updateBpm(int id, double newBpm) async {
    final count = await (_db.update(_db.recordings)
          ..where((t) => t.id.equals(id)))
        .write(RecordingsCompanion(bpm: Value(newBpm)));
    return count > 0;
  }

  /// Delete recording and its file
  Future<int> deleteRecording(int id) async {
    final rec = await getRecordingById(id);
    if (rec != null) {
      final file = File(rec.filePath);
      if (file.existsSync()) {
        try {
          file.deleteSync();
        } catch (_) {}
      }
    }
    return (_db.delete(_db.recordings)..where((t) => t.id.equals(id))).go();
  }
}

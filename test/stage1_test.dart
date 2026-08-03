import 'dart:ffi';
import 'dart:io';

import 'package:beste_defteri/core/music/note.dart';
import 'package:beste_defteri/core/tab/guitar.dart';
import 'package:beste_defteri/core/tab/tab_arranger.dart';
import 'package:beste_defteri/data/db/app_database.dart';
import 'package:beste_defteri/data/mappers/note_mapper.dart';
import 'package:beste_defteri/data/repositories/recording_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/open.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows) {
    open.overrideFor(OperatingSystem.windows, () {
      final dllFile = File(p.join(Directory.current.path, 'sqlite3.dll'));
      if (dllFile.existsSync()) {
        return DynamicLibrary.open(dllFile.path);
      }
      return DynamicLibrary.open('sqlite3.dll');
    });
  }

  group('NoteMapper', () {
    test('serializes and deserializes DetectedNote correctly', () {
      const note = DetectedNote(
        midi: 60,
        frequency: 261.63,
        startTime: 1.25,
        duration: 0.5,
        confidence: 0.92,
      );
      const pos = FretPosition(2, 3);
      final jsonStr = NoteMapper.tabNotesToJson([const TabNote(note, pos)]);

      final restoredList = NoteMapper.tabNotesFromJson(jsonStr);
      expect(restoredList.length, 1);
      final restored = restoredList.first;

      expect(restored.note.midi, 60);
      expect(restored.note.frequency, closeTo(261.63, 0.01));
      expect(restored.note.startTime, closeTo(1.25, 0.01));
      expect(restored.note.duration, closeTo(0.5, 0.01));
      expect(restored.note.confidence, closeTo(0.92, 0.01));
      expect(restored.position.string, 2);
      expect(restored.position.fret, 3);
    });

    test('handles empty JSON gracefully', () {
      expect(NoteMapper.tabNotesFromJson(''), isEmpty);
      expect(NoteMapper.detectedNotesFromJson(''), isEmpty);
    });
  });

  group('AppDatabase & RecordingRepository', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('can create database connection instance', () {
      expect(db.schemaVersion, 1);
    });

    test('updating only notesJson preserves bpm, keyRoot and scaleMode (regression test)', () async {
      final repo = RecordingRepository(db);
      final recId = await repo.insertRecording(
        title: 'Test Melodi',
        filePath: 'test.wav',
        durationMs: 5000,
        source: 'gitar',
        bpm: 120.0,
        keyRoot: 9,
        scaleMode: 'min',
        notesJson: '[{"midi":60}]',
      );

      // Update ONLY notesJson (bpm, keyRoot, scaleMode are null / omitted)
      await repo.updateRecordingNotes(
        recId,
        notesJson: '[{"midi":62}]',
      );

      final updated = await repo.getRecordingById(recId);
      expect(updated, isNotNull);
      expect(updated!.bpm, 120.0, reason: 'BPM set edilmiş değeri korumalıydı');
      expect(updated.keyRoot, 9, reason: 'keyRoot set edilmiş değeri korumalıydı');
      expect(updated.scaleMode, 'min', reason: 'scaleMode set edilmiş değeri korumalıydı');
      expect(updated.notesJson, '[{"midi":62}]');
    });
  });
}

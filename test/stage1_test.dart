import 'package:beste_defteri/core/music/note.dart';
import 'package:beste_defteri/core/tab/guitar.dart';
import 'package:beste_defteri/core/tab/tab_arranger.dart';
import 'package:beste_defteri/data/db/app_database.dart';
import 'package:beste_defteri/data/mappers/note_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
      db = AppDatabase();
    });

    test('can create database connection instance', () {
      expect(db.schemaVersion, 1);
    });
  });
}

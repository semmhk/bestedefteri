import 'dart:convert';

import '../../core/music/note.dart';
import '../../core/tab/guitar.dart';
import '../../core/tab/tab_arranger.dart';

class NoteMapper {
  /// Single DetectedNote to JSON Map
  static Map<String, dynamic> noteToMap(DetectedNote note, [FretPosition? position]) {
    return {
      'midi': note.midi,
      'frequency': note.frequency,
      'startTime': note.startTime,
      'duration': note.duration,
      'confidence': note.confidence,
      if (position != null)
        'fretPosition': {
          'stringIndex': position.string,
          'fret': position.fret,
        },
    };
  }

  /// Map to DetectedNote
  static DetectedNote noteFromMap(Map<String, dynamic> map) {
    return DetectedNote(
      midi: map['midi'] as int,
      frequency: (map['frequency'] as num).toDouble(),
      startTime: (map['startTime'] as num).toDouble(),
      duration: (map['duration'] as num).toDouble(),
      confidence: (map['confidence'] as num).toDouble(),
    );
  }

  /// Map to FretPosition if available
  static FretPosition? fretPositionFromMap(Map<String, dynamic> map) {
    if (!map.containsKey('fretPosition') || map['fretPosition'] == null) {
      return null;
    }
    final fp = map['fretPosition'] as Map<String, dynamic>;
    return FretPosition(
      fp['stringIndex'] as int,
      fp['fret'] as int,
    );
  }

  /// List of TabNote to JSON String (for DB notesJson column)
  static String tabNotesToJson(List<TabNote> tabNotes) {
    final list = tabNotes.map((tn) => noteToMap(tn.note, tn.position)).toList();
    return jsonEncode(list);
  }

  /// List of DetectedNotes (without explicit fret positions) to JSON String
  static String detectedNotesToJson(List<DetectedNote> notes) {
    final list = notes.map((n) => noteToMap(n)).toList();
    return jsonEncode(list);
  }

  /// JSON String to List of TabNote (if positions included)
  static List<TabNote> tabNotesFromJson(String jsonStr) {
    if (jsonStr.trim().isEmpty) return const [];
    final List<dynamic> decoded = jsonDecode(jsonStr);
    return decoded.map((item) {
      final map = item as Map<String, dynamic>;
      final note = noteFromMap(map);
      final pos = fretPositionFromMap(map) ?? const FretPosition(0, 0);
      return TabNote(note, pos);
    }).toList();
  }

  /// JSON String to List of DetectedNote
  static List<DetectedNote> detectedNotesFromJson(String jsonStr) {
    if (jsonStr.trim().isEmpty) return const [];
    final List<dynamic> decoded = jsonDecode(jsonStr);
    return decoded.map((item) => noteFromMap(item as Map<String, dynamic>)).toList();
  }
}

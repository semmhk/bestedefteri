import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/wav_reader.dart';
import '../../core/music/chords.dart';
import '../../core/music/scales.dart';
import '../../core/music/tempo.dart';
import '../../core/tab/guitar.dart';
import '../../core/tab/tab_renderer.dart';
import '../../core/transcription_pipeline.dart';
import '../../data/db/app_database.dart';
import '../../data/mappers/note_mapper.dart';
import '../../data/repositories/recording_repository.dart';
import '../../data/services/audio_recorder_service.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final recordingRepositoryProvider = Provider<RecordingRepository>((ref) {
  return RecordingRepository(ref.watch(databaseProvider));
});

final audioRecorderServiceProvider = Provider<AudioRecorderService>((ref) {
  final service = AudioRecorderService();
  ref.onDispose(() => service.dispose());
  return service;
});

final recordingsListProvider = StreamProvider<List<Recording>>((ref) {
  return ref.watch(recordingRepositoryProvider).watchAllRecordings();
});

/// Top level worker for compute() Isolate execution
TranscriptionResult _isolatePipelineTask(Map<String, dynamic> args) {
  final Float64List samples = args['samples'];
  final int sampleRate = args['sampleRate'];
  final pipeline = TranscriptionPipeline();
  return pipeline.run(samples, sampleRate);
}

/// Helper service to handle transcription caching and Isolate execution
class TranscriptionService {
  /// Analyzes audio file or loads from cached notesJson.
  /// RULE: If notesJson is populated, TranscriptionPipeline is NOT run!
  static Future<TranscriptionResult> getResultForRecording(
    Recording recording, {
    double? overrideBpm,
  }) async {
    final hasNotes = recording.notesJson != null &&
        recording.notesJson!.trim().isNotEmpty &&
        recording.notesJson != '[]';

    if (hasNotes) {
      final tabNotes = NoteMapper.tabNotesFromJson(recording.notesJson!);
      final notes = tabNotes.map((tn) => tn.note).toList();

      final tempoBpm = overrideBpm ?? recording.bpm ?? 90.0;
      final tempo = TempoEstimate(tempoBpm, 0, 0);

      const keyDetector = KeyDetector();
      final key = keyDetector.detect(notes);

      const tabRenderer = TabRenderer();
      final sheet = tabRenderer.render(
        notes: tabNotes,
        tempo: tempo,
        tuning: Tuning.standard,
      );

      const chordEngine = ChordEngine();
      final chordSets = chordEngine.suggest(
        notes: notes,
        key: key,
        measures: sheet.measureCount.clamp(1, 8),
      );

      return TranscriptionResult(
        notes: notes,
        arrangement: tabNotes,
        sheet: sheet,
        key: key,
        tempo: tempo,
        chordSets: chordSets,
      );
    } else {
      // Must read audio file and run pipeline via compute() Isolate
      final file = File(recording.filePath);
      if (!file.existsSync()) {
        throw Exception('Kayıt dosyası bulunamadı: ${recording.filePath}');
      }

      final bytes = await file.readAsBytes();
      final audioBuffer = WavReader.parse(bytes);

      // Run on background thread via compute()
      final result = await compute(_isolatePipelineTask, {
        'samples': audioBuffer.samples,
        'sampleRate': audioBuffer.sampleRate,
      });

      return result;
    }
  }
}

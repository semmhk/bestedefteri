import 'dart:typed_data';

import 'dsp/note_segmenter.dart';
import 'dsp/onset_detector.dart';
import 'dsp/pitch_detector.dart';
import 'dsp/pyin_detector.dart';
import 'music/chords.dart';
import 'music/note.dart';
import 'music/scales.dart';
import 'music/tempo.dart';
import 'tab/guitar.dart';
import 'tab/tab_arranger.dart';
import 'tab/tab_renderer.dart';

/// Bir kaydın tüm analiz sonucu.
class TranscriptionResult {
  final List<DetectedNote> notes;
  final List<TabNote> arrangement;
  final TabSheet sheet;
  final KeyEstimate key;
  final TempoEstimate tempo;
  final List<ChordSet> chordSets;

  const TranscriptionResult({
    required this.notes,
    required this.arrangement,
    required this.sheet,
    required this.key,
    required this.tempo,
    required this.chordSets,
  });

  bool get isEmpty => notes.isEmpty;

  /// Mockup'taki "A minör · 84 bpm · 8 ölçü" satırı.
  String get summaryLine =>
      '${key.label} · ${tempo.bpm.round()} bpm · ${sheet.measureCount} ölçü';

  /// Kullanıcının düzeltmesi gereken şüpheli nota sayısı.
  int get uncertainNoteCount =>
      notes.where((n) => n.confidence < 0.5 || n.centsOff.abs() > 35).length;
}

/// Ham ses -> tab + akor. Tek giriş noktası.
///
/// UI katmanı yalnızca bu sınıfı tanır; içindeki hiçbir DSP detayını bilmez.
/// Böylece ileride YIN yerine aubio veya TFLite modeli takılırsa
/// UI'da tek satır değişmez.
class TranscriptionPipeline {
  final PitchDetector pitchDetector;
  final OnsetDetector onsetDetector;
  final NoteSegmenter segmenter;
  final TempoAnalyzer tempoAnalyzer;
  final KeyDetector keyDetector;
  final ChordEngine chordEngine;
  final TabArranger arranger;
  final TabRenderer tabRenderer;

  TranscriptionPipeline({
    PitchDetector? pitchDetector,
    this.onsetDetector = const OnsetDetector(),
    this.segmenter = const NoteSegmenter(),
    this.tempoAnalyzer = const TempoAnalyzer(),
    this.keyDetector = const KeyDetector(),
    this.chordEngine = const ChordEngine(),
    TabArranger? arranger,
    this.tabRenderer = const TabRenderer(),
  })  : pitchDetector = pitchDetector ?? const PyinDetector(),
        arranger = arranger ?? const TabArranger();

  /// [samples] mono, -1..1 aralığında normalize edilmiş olmalı.
  ///
  /// UYARI: Bu iş CPU yoğun. UI thread'inde ÇAĞIRMA — `compute()` veya
  /// bir Isolate içinden çalıştır. 40 saniyelik bir kayıt orta seviye
  /// bir Android cihazda yaklaşık 2-4 saniye sürer.
  TranscriptionResult run(
    Float64List samples,
    int sampleRate, {
    Tuning tuning = Tuning.standard,
  }) {
    // 1. Perde izi
    final detector = pitchDetector;
    final track = detector.track(samples, sampleRate);

    // 2. Onset'ler
    final onsets = onsetDetector.detect(samples, sampleRate);

    // 3. Notalara böl
    final rawNotes = segmenter.segment(
      track: track,
      onsetSamples: onsets,
      sampleRate: sampleRate,
      hopSize: detector.hopSize,
    );

    if (rawNotes.isEmpty) {
      return TranscriptionResult(
        notes: const [],
        arrangement: const [],
        sheet: TabSheet(
          measures: const [],
          tuning: tuning,
          bpm: 90,
          subdivision: 4,
        ),
        key: KeyEstimate(9, modeByKey('min'), 0),
        tempo: const TempoEstimate(90, 0, 0),
        chordSets: const [],
      );
    }

    // 4. Tempo — nota başlangıçlarını kullan, ham onset'leri değil
    //    (segmenter zaten sahte onset'leri elemiş oluyor)
    final tempo = tempoAnalyzer.estimate(
      rawNotes.map((n) => n.startTime).toList(),
    );
    final notes = tempoAnalyzer.quantize(rawNotes, tempo);

    // 5. Ton ve gam
    final key = keyDetector.detect(notes);

    // 6. Tab yerleşimi
    final arrangement =
        TabArranger(tuning: tuning, weights: arranger.weights).arrange(notes);

    // 7. Ölçülere böl
    final sheet = tabRenderer.render(
      notes: arrangement,
      tempo: tempo,
      tuning: tuning,
    );

    // 8. Akor önerileri
    final chordSets = chordEngine.suggest(
      notes: notes,
      key: key,
      measures: sheet.measureCount.clamp(1, 8),
    );

    return TranscriptionResult(
      notes: notes,
      arrangement: arrangement,
      sheet: sheet,
      key: key,
      tempo: tempo,
      chordSets: chordSets,
    );
  }
}

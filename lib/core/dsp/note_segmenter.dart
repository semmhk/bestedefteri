import 'dart:math' as math;

import '../music/note.dart';
import 'pitch_detector.dart';

/// Perde izini (pencere pencere frekanslar) ve onset'leri birleştirip
/// ayrık notalara böler.
///
/// İki sinyal kaynağı kullanılır çünkü tek başına ikisi de yetmez:
///   - Sadece perde: aynı notanın iki kez çalınması tek nota görünür
///   - Sadece onset: perde değişimi olmayan sahte tetiklemeler gelir
class NoteSegmenter {
  /// Bir notanın kabul edilmesi için en az kaç pencere sürmesi gerektiği.
  final int minFrames;

  /// Perde değişimi bu kadar yarım sesten fazlaysa yeni nota sayılır.
  final double semitoneChangeThreshold;

  /// Bu güvenin altındaki pencereler yok sayılır.
  final double minConfidence;

  /// Kabul edilen en kısa nota süresi (saniye).
  final double minDuration;

  const NoteSegmenter({
    this.minFrames = 3,
    this.semitoneChangeThreshold = 0.6,
    this.minConfidence = 0.35,
    this.minDuration = 0.05,
  });

  List<DetectedNote> segment({
    required List<PitchResult> track,
    required List<int> onsetSamples,
    required int sampleRate,
    required int hopSize,
  }) {
    if (track.isEmpty) return const [];

    // Onset örnek indekslerini frame indekslerine çevir
    final onsetFrames = onsetSamples.map((s) => s ~/ hopSize).toSet();

    final notes = <DetectedNote>[];
    final buffer = <PitchResult>[];
    var bufferStartFrame = 0;

    void flush(int endFrame) {
      if (buffer.length < minFrames) {
        buffer.clear();
        return;
      }
      final note = _buildNote(buffer, bufferStartFrame, sampleRate, hopSize);
      if (note != null && note.duration >= minDuration) notes.add(note);
      buffer.clear();
    }

    for (var i = 0; i < track.length; i++) {
      final p = track[i];

      final usable = p.isVoiced && p.confidence >= minConfidence;
      if (!usable) {
        flush(i);
        continue;
      }

      if (buffer.isEmpty) {
        bufferStartFrame = i;
        buffer.add(p);
        continue;
      }

      // Yeni nota mı? İki koşuldan biri yeterli:
      final medianMidi = _medianMidi(buffer);
      final currentMidi = frequencyToMidi(p.frequency);
      final pitchJump =
          (currentMidi - medianMidi).abs() > semitoneChangeThreshold;
      final hasOnset = onsetFrames.contains(i);

      if (pitchJump || hasOnset) {
        flush(i);
        bufferStartFrame = i;
      }
      buffer.add(p);
    }
    flush(track.length);

    return _mergeAdjacent(notes);
  }

  double _medianMidi(List<PitchResult> buf) {
    final v = buf.map((p) => frequencyToMidi(p.frequency)).toList()..sort();
    return v[v.length ~/ 2];
  }

  DetectedNote? _buildNote(
    List<PitchResult> buf,
    int startFrame,
    int sampleRate,
    int hopSize,
  ) {
    if (buf.isEmpty) return null;

    // Medyan frekans kullanıyoruz: ortalama, ataktaki ve sönümdeki
    // sapmalardan kolay etkilenir. Medyan gürbüz.
    final freqs = buf.map((p) => p.frequency).toList()..sort();
    final medianFreq = freqs[freqs.length ~/ 2];

    var confSum = 0.0;
    for (final p in buf) {
      confSum += p.confidence;
    }

    final midi = frequencyToMidi(medianFreq).round();
    final start = startFrame * hopSize / sampleRate;
    final duration = buf.length * hopSize / sampleRate;

    return DetectedNote(
      midi: midi,
      frequency: medianFreq,
      startTime: start,
      duration: duration,
      confidence: confSum / buf.length,
    );
  }

  /// Araya sessizlik girmeden aynı notaya bölünmüş parçaları birleştirir.
  /// (Titreşim/vibrato yüzünden tek nota ikiye bölünebiliyor.)
  List<DetectedNote> _mergeAdjacent(List<DetectedNote> notes) {
    if (notes.length < 2) return notes;
    final out = <DetectedNote>[notes.first];
    for (var i = 1; i < notes.length; i++) {
      final prev = out.last;
      final cur = notes[i];
      final gap = cur.startTime - prev.endTime;
      if (cur.midi == prev.midi && gap < 0.03) {
        out[out.length - 1] = prev.copyWith(
          duration: cur.endTime - prev.startTime,
          confidence: math.max(prev.confidence, cur.confidence),
        );
      } else {
        out.add(cur);
      }
    }
    return out;
  }
}

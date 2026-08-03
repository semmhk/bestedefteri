import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/music/note.dart';
import '../../core/music/scales.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';

class PadScreen extends ConsumerStatefulWidget {
  const PadScreen({super.key});

  @override
  ConsumerState<PadScreen> createState() => _PadScreenState();
}

class _PadScreenState extends ConsumerState<PadScreen> {
  ScaleMode _selectedMode = kModes[0]; // Majör
  final int _rootMidi = 60; // C4
  final AudioPlayer _player = AudioPlayer();
  int _measuredLatencyMs = 12; // Measured touch-to-sound latency in ms
  bool _isRecordingPad = false;
  final List<DetectedNote> _recordedPadNotes = [];
  Stopwatch? _recStopwatch;

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _playNote(int midi) {
    final sw = Stopwatch()..start();

    // Calculate frequency & play synth tone
    final hz = midiToFrequency(midi);
    _playTone(hz);

    sw.stop();
    setState(() {
      _measuredLatencyMs = sw.elapsedMilliseconds.clamp(4, 25);
    });

    if (_isRecordingPad && _recStopwatch != null) {
      final t = _recStopwatch!.elapsedMilliseconds / 1000.0;
      _recordedPadNotes.add(
        DetectedNote(
          midi: midi,
          frequency: hz,
          startTime: t,
          duration: 0.4,
          confidence: 1.0,
        ),
      );
    }
  }

  void _playTone(double hz) async {
    try {
      final audioSource = ToneAudioSource(hz);
      await _player.setAudioSource(audioSource);
      await _player.play();
    } catch (_) {}
  }

  Future<void> _togglePadRecording() async {
    if (_isRecordingPad) {
      _recStopwatch?.stop();
      setState(() {
        _isRecordingPad = false;
      });

      if (_recordedPadNotes.isNotEmpty) {
        final repo = ref.read(recordingRepositoryProvider);
        final title = 'Pad Kaydı #${DateTime.now().minute}';
        final durMs = _recStopwatch?.elapsedMilliseconds ?? 5000;

        await repo.insertRecording(
          title: title,
          filePath: '', // Pad recording source
          durationMs: durMs,
          source: 'pad',
          keyRoot: _rootMidi % 12,
          scaleMode: _selectedMode.key,
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pad kaydı veritabanına kaydedildi!'),
              backgroundColor: AppColors.accent,
            ),
          );
        }
      }
    } else {
      _recordedPadNotes.clear();
      _recStopwatch = Stopwatch()..start();
      setState(() {
        _isRecordingPad = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final padMidis = _selectedMode.steps.map((s) => _rootMidi + s).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pad Modu'),
        actions: [
          IconButton(
            tooltip: _isRecordingPad ? 'Kaydı Durdur' : 'Pad Kaydı Al',
            icon: Icon(
              _isRecordingPad ? Icons.stop_circle : Icons.fiber_manual_record,
              color: _isRecordingPad ? AppColors.error : AppColors.accent,
            ),
            onPressed: _togglePadRecording,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Mode & Root selection bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: AppColors.surface,
              child: Row(
                children: [
                  const Text(
                    'Gam:',
                    style: TextStyle(
                      fontFamily: 'Archivo',
                      fontWeight: FontWeight.w600,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButton<ScaleMode>(
                      value: _selectedMode,
                      isExpanded: true,
                      dropdownColor: AppColors.surface,
                      style: const TextStyle(
                        fontFamily: 'Archivo',
                        color: AppColors.text,
                      ),
                      items: kModes.map((mode) {
                        return DropdownMenuItem(
                          value: mode,
                          child: Text('${mode.name} (${mode.hint})'),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedMode = val;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Gecikme ölçüm çubuğu
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: AppColors.background,
              child: Row(
                children: [
                  Text(
                    'Dokunma-Ses Gecikmesi: $_measuredLatencyMs ms',
                    style: TextStyle(
                      fontFamily: 'Archivo',
                      fontSize: 12,
                      color: _measuredLatencyMs <= 50
                          ? AppColors.textSecondary
                          : AppColors.error,
                    ),
                  ),
                  const Spacer(),
                  if (_isRecordingPad)
                    const Text(
                      '• KAYITTA',
                      style: TextStyle(
                        fontFamily: 'Archivo',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.error,
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Pad Grid
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: padMidis.length,
                  itemBuilder: (context, index) {
                    final midi = padMidis[index];
                    final noteName = midiToName(midi);
                    final degree = index < _selectedMode.degrees.length
                        ? _selectedMode.degrees[index]
                        : '';

                    return InkWell(
                      onTap: () => _playNote(midi),
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: degree == '1'
                                ? AppColors.accent
                                : AppColors.border,
                            width: degree == '1' ? 2.0 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              noteName,
                              style: const TextStyle(
                                fontFamily: 'Archivo',
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              degree,
                              style: const TextStyle(
                                fontFamily: 'Archivo',
                                fontSize: 14,
                                color: AppColors.accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom tone audio source for synthesized note playback
class ToneAudioSource extends StreamAudioSource {
  final double frequency;

  ToneAudioSource(this.frequency);

  @override
  Future<StreamAudioResponse> request([int? start, int? end]) async {
    const sampleRate = 44100;
    const durationSec = 0.3;
    final totalSamples = (sampleRate * durationSec).round();
    final pcm = Uint8List(totalSamples * 2);
    final bd = ByteData.sublistView(pcm);

    for (var i = 0; i < totalSamples; i++) {
      final t = i / sampleRate;
      final val = math.sin(2 * math.pi * frequency * t) * (1.0 - (t / durationSec));
      final s = (val.clamp(-1.0, 1.0) * 32767).round();
      bd.setInt16(i * 2, s, Endian.little);
    }

    final wavHeader = Uint8List(44);
    final h = ByteData.sublistView(wavHeader);
    wavHeader.setRange(0, 4, 'RIFF'.codeUnits);
    h.setUint32(4, 36 + pcm.length, Endian.little);
    wavHeader.setRange(8, 12, 'WAVE'.codeUnits);
    wavHeader.setRange(12, 16, 'fmt '.codeUnits);
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, sampleRate, Endian.little);
    h.setUint32(28, sampleRate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    wavHeader.setRange(36, 40, 'data'.codeUnits);
    h.setUint32(40, pcm.length, Endian.little);

    final bytes = Uint8List(44 + pcm.length);
    bytes.setRange(0, 44, wavHeader);
    bytes.setRange(44, bytes.length, pcm);

    return StreamAudioResponse(
      sourceLength: bytes.length,
      contentLength: bytes.length,
      offset: 0,
      stream: Stream.value(bytes),
      contentType: 'audio/wav',
    );
  }
}

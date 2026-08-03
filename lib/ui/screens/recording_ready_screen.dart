import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../data/mappers/note_mapper.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'recording_screen.dart';
import 'tab_view_screen.dart';

class RecordingReadyScreen extends ConsumerStatefulWidget {
  final String filePath;
  final int durationMs;

  const RecordingReadyScreen({
    super.key,
    required this.filePath,
    required this.durationMs,
  });

  @override
  ConsumerState<RecordingReadyScreen> createState() => _RecordingReadyScreenState();
}

class _RecordingReadyScreenState extends ConsumerState<RecordingReadyScreen> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      await _player.setFilePath(widget.filePath);
      _player.playerStateStream.listen((state) {
        if (mounted) {
          setState(() {
            _isPlaying = state.playing &&
                state.processingState != ProcessingState.completed;
          });
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.seek(Duration.zero);
      await _player.play();
    }
  }

  Future<void> _analyzeAndSave() async {
    setState(() {
      _isAnalyzing = true;
    });

    try {
      final repo = ref.read(recordingRepositoryProvider);

      // Save initial record entry
      final title = 'Kayıt #${DateTime.now().minute}';
      final recId = await repo.insertRecording(
        title: title,
        filePath: widget.filePath,
        durationMs: widget.durationMs,
        source: 'gitar',
      );

      final rec = await repo.getRecordingById(recId);
      if (rec == null) throw Exception('Kayıt oluşturulamadı');

      // Run pipeline background Isolate compute task
      final result = await TranscriptionService.getResultForRecording(rec);

      // Save notesJson, bpm, key to DB
      final notesJson = NoteMapper.tabNotesToJson(result.arrangement);
      await repo.updateRecordingNotes(
        recId,
        notesJson: notesJson,
        bpm: result.tempo.bpm,
        keyRoot: result.key.root,
        scaleMode: result.key.mode.key,
      );

      final updatedRec = await repo.getRecordingById(recId);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => TabViewScreen(recording: updatedRec!),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Analiz sırasında hata oluştu: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sec = (widget.durationMs / 1000).toStringAsFixed(1);

    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt Hazır')),
      body: SafeArea(
        child: _isAnalyzing
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: AppColors.accent),
                    SizedBox(height: 24),
                    Text(
                      'Melodi analiz ediliyor...',
                      style: TextStyle(
                        fontFamily: 'Archivo',
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Tab ve akorlar hesaplanıyor, lütfen bekleyin.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    const Spacer(),

                    // Player Oynat Butonu ve Bilgi Card
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          IconButton(
                            iconSize: 64,
                            icon: Icon(
                              _isPlaying
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_filled,
                              color: AppColors.accent,
                            ),
                            onPressed: _togglePlay,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Süre: $sec saniye',
                            style: const TextStyle(
                              fontFamily: 'Archivo',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            '44.1 kHz Mono Kayıt',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Spacer(),

                    // Butonlar
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: AppColors.accentDark,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _analyzeAndSave,
                      child: const Text(
                        'Tabını Çıkar',
                        style: TextStyle(
                          fontFamily: 'Archivo',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.text,
                              side: const BorderSide(color: AppColors.border),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              final f = File(widget.filePath);
                              if (f.existsSync()) f.deleteSync();
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const RecordingScreen(),
                                ),
                              );
                            },
                            child: const Text('Baştan Kaydet'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.textSecondary,
                              side: const BorderSide(color: AppColors.border),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Vazgeç'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/waveform_widget.dart';
import 'recording_ready_screen.dart';

class RecordingScreen extends ConsumerStatefulWidget {
  const RecordingScreen({super.key});

  @override
  ConsumerState<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends ConsumerState<RecordingScreen> {
  final List<double> _amplitudes = [];
  Timer? _timer;
  int _seconds = 0;
  String? _recordedFilePath;
  StreamSubscription? _ampSub;

  @override
  void initState() {
    super.initState();
    _startRecording();
  }

  Future<void> _startRecording() async {
    final recorder = ref.read(audioRecorderServiceProvider);
    try {
      _recordedFilePath = await recorder.startRecording(sampleRate: 44100);

      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (mounted) {
          setState(() {
            _seconds++;
          });
        }
      });

      _ampSub = recorder.getAmplitudeStream().listen((amp) {
        if (mounted) {
          // Normalize amplitude dB (-160 .. 0) to 0.0 .. 1.0
          final norm = ((amp.current + 160) / 160).clamp(0.05, 1.0);
          setState(() {
            _amplitudes.add(norm);
            if (_amplitudes.length > 80) {
              _amplitudes.removeAt(0);
            }
          });
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kayıt başlatılamadı: $e'),
            backgroundColor: AppColors.error,
          ),
        );
        Navigator.pop(context);
      }
    }
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    await _ampSub?.cancel();
    final recorder = ref.read(audioRecorderServiceProvider);
    final path = await recorder.stopRecording();

    final filePath = path ?? _recordedFilePath;

    if (mounted && filePath != null) {
      final durationMs = _seconds * 1000;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => RecordingReadyScreen(
            filePath: filePath,
            durationMs: durationMs > 0 ? durationMs : 1000,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ampSub?.cancel();
    super.dispose();
  }

  String _formatTime(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),

            // Dalga formu
            LiveWaveformWidget(
              amplitudes: _amplitudes.isEmpty
                  ? List.filled(40, 0.1)
                  : _amplitudes,
              height: 120,
            ),

            const SizedBox(height: 32),

            // Süre sayacı
            Text(
              _formatTime(_seconds),
              style: const TextStyle(
                fontFamily: 'Archivo',
                fontSize: 48,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Sesiniz kaydediliyor...',
              style: TextStyle(
                fontFamily: 'Archivo',
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),

            const Spacer(),

            // "Durdurmak için bas" butonu
            GestureDetector(
              onTap: _stopRecording,
              child: Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.error,
                ),
                child: const Icon(
                  Icons.stop,
                  size: 44,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Durdurmak için bas',
              style: TextStyle(
                fontFamily: 'Archivo',
                fontSize: 14,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

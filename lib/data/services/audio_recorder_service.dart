import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioRecorderService {
  final AudioRecorder _recorder = AudioRecorder();

  /// Start recording to a WAV file under getApplicationDocumentsDirectory()/recordings/
  Future<String> startRecording({int sampleRate = 44100}) async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      throw Exception('Microphone permission not granted');
    }

    final docsDir = await getApplicationDocumentsDirectory();
    final recordingsDir = Directory(p.join(docsDir.path, 'recordings'));
    if (!recordingsDir.existsSync()) {
      await recordingsDir.create(recursive: true);
    }

    final filename = 'rec_${DateTime.now().millisecondsSinceEpoch}.wav';
    final filePath = p.join(recordingsDir.path, filename);

    const config = RecordConfig(
      encoder: AudioEncoder.wav,
      sampleRate: 44100,
      numChannels: 1,
    );

    await _recorder.start(config, path: filePath);
    return filePath;
  }

  /// Stop recording and return final file path
  Future<String?> stopRecording() async {
    return await _recorder.stop();
  }

  /// Amplitude stream for live waveform visualization
  Stream<Amplitude> getAmplitudeStream() {
    return _recorder.onAmplitudeChanged(const Duration(milliseconds: 80));
  }

  Future<bool> isRecording() async {
    return await _recorder.isRecording();
  }

  void dispose() {
    _recorder.dispose();
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/music/chords.dart';
import '../../core/transcription_pipeline.dart';
import '../../data/db/app_database.dart';
import '../../data/export/musicxml_exporter.dart';
import '../../data/export/pdf_exporter.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/chord_strip_widget.dart';
import '../widgets/tab_grid_widget.dart';
import 'chord_suggestions_screen.dart';
import 'tab_edit_screen.dart';

class TabViewScreen extends ConsumerStatefulWidget {
  final Recording recording;

  const TabViewScreen({
    super.key,
    required this.recording,
  });

  @override
  ConsumerState<TabViewScreen> createState() => _TabViewScreenState();
}

class _TabViewScreenState extends ConsumerState<TabViewScreen> {
  late Recording _currentRecording;
  TranscriptionResult? _result;
  ChordSet? _selectedChordSet;
  bool _isLoading = true;
  String? _errorMessage;
  double? _customBpm;

  @override
  void initState() {
    super.initState();
    _currentRecording = widget.recording;
    _customBpm = _currentRecording.bpm;
    _loadResult();
  }

  Future<void> _loadResult() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await TranscriptionService.getResultForRecording(
        _currentRecording,
        overrideBpm: _customBpm,
      );
      if (mounted) {
        setState(() {
          _result = res;
          _selectedChordSet = res.chordSets.isNotEmpty ? res.chordSets.first : null;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = '$e';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    if (_result == null) return;
    try {
      final pdfBytes = await PdfExporter.generatePdf(
        title: _currentRecording.title,
        summaryLine: _result!.summaryLine,
        sheet: _result!.sheet,
      );
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: '${_currentRecording.title}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF aktarılamadı: $e')),
        );
      }
    }
  }

  Future<void> _exportMusicXml() async {
    if (_result == null) return;
    try {
      final xmlStr = MusicXmlExporter.exportToMusicXml(
        title: _currentRecording.title,
        sheet: _result!.sheet,
      );
      final bytes = utf8.encode(xmlStr);

      await Share.shareXFiles([
        XFile.fromData(
          bytes,
          mimeType: 'application/xml',
          name: '${_currentRecording.title}.musicxml',
        )
      ]);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('MusicXML aktarılamadı: $e')),
        );
      }
    }
  }

  Future<void> _editBpm() async {
    final controller = TextEditingController(
      text: (_customBpm ?? _result?.tempo.bpm ?? 90).round().toString(),
    );

    final newBpmStr = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('BPM Düzenle'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: AppColors.text),
          decoration: const InputDecoration(
            labelText: 'Tempo (BPM)',
            labelStyle: TextStyle(color: AppColors.textSecondary),
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent),
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Kaydet', style: TextStyle(color: AppColors.accentDark)),
          ),
        ],
      ),
    );

    if (newBpmStr != null && double.tryParse(newBpmStr) != null) {
      final val = double.parse(newBpmStr).clamp(40.0, 240.0);
      final repo = ref.read(recordingRepositoryProvider);
      await repo.updateBpm(_currentRecording.id, val);

      final updated = await repo.getRecordingById(_currentRecording.id);
      if (updated != null && mounted) {
        setState(() {
          _currentRecording = updated;
          _customBpm = val;
        });
        _loadResult();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_currentRecording.title),
        actions: [
          IconButton(
            tooltip: 'PDF Paylaş',
            icon: const Icon(Icons.picture_as_pdf, color: AppColors.accent),
            onPressed: _exportPdf,
          ),
          IconButton(
            tooltip: 'MusicXML Aktar',
            icon: const Icon(Icons.code, color: AppColors.accent),
            onPressed: _exportMusicXml,
          ),
          IconButton(
            tooltip: 'Tabı Düzenle',
            icon: const Icon(Icons.edit, color: AppColors.accent),
            onPressed: () async {
              if (_result == null) return;
              final updatedRec = await Navigator.push<Recording>(
                context,
                MaterialPageRoute(
                  builder: (context) => TabEditScreen(
                    recording: _currentRecording,
                    result: _result!,
                  ),
                ),
              );
              if (updatedRec != null && mounted) {
                setState(() {
                  _currentRecording = updatedRec;
                });
                _loadResult();
              }
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            )
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Text(
                      'Hata: $_errorMessage',
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                )
              : _result == null || _result!.isEmpty
                  ? const Center(
                      child: Text(
                        'Kayıtta nota tespit edilemedi.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : SafeArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Summary Bar
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            color: AppColors.surface,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _result!.summaryLine,
                                        style: const TextStyle(
                                          fontFamily: 'Archivo',
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                          color: AppColors.text,
                                        ),
                                      ),
                                      if (_result!.uncertainNoteCount > 0)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.warning_amber_rounded,
                                                  color: AppColors.accent, size: 14),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${_result!.uncertainNoteCount} nota kontrol edilmeli',
                                                style: const TextStyle(
                                                  fontFamily: 'Archivo',
                                                  fontSize: 12,
                                                  color: AppColors.accent,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Tempo (BPM) Değiştir',
                                  icon: const Icon(Icons.speed,
                                      color: AppColors.textSecondary),
                                  onPressed: _editBpm,
                                ),
                              ],
                            ),
                          ),

                          const Divider(height: 1),

                          // Akor Şeridi
                          ChordStripWidget(
                            chordSet: _selectedChordSet,
                            onSuggestTap: () async {
                              final selected = await Navigator.push<ChordSet>(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChordSuggestionsScreen(
                                    chordSets: _result!.chordSets,
                                  ),
                                ),
                              );
                              if (selected != null) {
                                setState(() {
                                  _selectedChordSet = selected;
                                });
                              }
                            },
                          ),

                          const Divider(height: 1),

                          // Tab Grid
                          Expanded(
                            child: TabGridWidget(
                              sheet: _result!.sheet,
                              onCellTap: (_, __, ___, ____) async {
                                final updatedRec = await Navigator.push<Recording>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => TabEditScreen(
                                      recording: _currentRecording,
                                      result: _result!,
                                    ),
                                  ),
                                );
                                if (updatedRec != null && mounted) {
                                  setState(() {
                                    _currentRecording = updatedRec;
                                  });
                                  _loadResult();
                                }
                              },
                            ),
                          ),

                          // Bottom Bar
                          Container(
                            padding: const EdgeInsets.all(16),
                            color: AppColors.surface,
                            child: Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.accent,
                                      foregroundColor: AppColors.accentDark,
                                      padding:
                                          const EdgeInsets.symmetric(vertical: 12),
                                    ),
                                    icon: const Icon(Icons.edit_note),
                                    label: const Text(
                                      'Tabı Düzenle',
                                      style: TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    onPressed: () async {
                                      final updatedRec =
                                          await Navigator.push<Recording>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => TabEditScreen(
                                            recording: _currentRecording,
                                            result: _result!,
                                          ),
                                        ),
                                      );
                                      if (updatedRec != null && mounted) {
                                        setState(() {
                                          _currentRecording = updatedRec;
                                        });
                                        _loadResult();
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
    );
  }
}

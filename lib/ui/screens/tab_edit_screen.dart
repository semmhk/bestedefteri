import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/music/note.dart';
import '../../core/tab/guitar.dart';
import '../../core/tab/tab_arranger.dart';
import '../../core/tab/tab_renderer.dart';
import '../../core/transcription_pipeline.dart';
import '../../data/db/app_database.dart';
import '../../data/mappers/note_mapper.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/tab_grid_widget.dart';

class TabEditScreen extends ConsumerStatefulWidget {
  final Recording recording;
  final TranscriptionResult result;

  const TabEditScreen({
    super.key,
    required this.recording,
    required this.result,
  });

  @override
  ConsumerState<TabEditScreen> createState() => _TabEditScreenState();
}

class _TabEditScreenState extends ConsumerState<TabEditScreen> {
  late List<TabNote> _tabNotes;
  final List<List<TabNote>> _undoStack = [];
  late Recording _currentRecording;

  @override
  void initState() {
    super.initState();
    _currentRecording = widget.recording;
    _tabNotes = List.from(widget.result.arrangement);
  }

  void _pushUndo() {
    _undoStack.add(List.from(_tabNotes));
  }

  void _undo() {
    if (_undoStack.isNotEmpty) {
      setState(() {
        _tabNotes = _undoStack.removeLast();
      });
      _saveToDb();
    }
  }

  Future<void> _saveToDb() async {
    final repo = ref.read(recordingRepositoryProvider);
    final jsonStr = NoteMapper.tabNotesToJson(_tabNotes);
    await repo.updateRecordingNotes(_currentRecording.id, notesJson: jsonStr);
    final updated = await repo.getRecordingById(_currentRecording.id);
    if (updated != null && mounted) {
      setState(() {
        _currentRecording = updated;
      });
    }
  }

  void _handleCellTap(int measureIndex, int stringRow, int columnIndex, TabCell cell) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Perde Düzenle (Tel ${stringRow + 1})',
                style: const TextStyle(
                  fontFamily: 'Archivo',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 16),

              // Perde Tuşları (0 - 15)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: List.generate(16, (fretNum) {
                  return InkWell(
                    onTap: () {
                      Navigator.pop(context);
                      _updateFret(measureIndex, stringRow, columnIndex, fretNum);
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cell.fret == fretNum
                            ? AppColors.accent
                            : AppColors.border,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$fretNum',
                        style: TextStyle(
                          fontFamily: 'Archivo',
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: cell.fret == fretNum
                              ? AppColors.accentDark
                              : AppColors.text,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),

              // Oktav / Yarım ses ve Sil butonları
              if (!cell.isEmpty)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _shiftPitch(measureIndex, stringRow, columnIndex, 1);
                      },
                      icon: const Icon(Icons.arrow_upward, size: 16),
                      label: const Text('+1'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _shiftPitch(measureIndex, stringRow, columnIndex, -1);
                      },
                      icon: const Icon(Icons.arrow_downward, size: 16),
                      label: const Text('-1'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _shiftPitch(measureIndex, stringRow, columnIndex, 12);
                      },
                      icon: const Icon(Icons.keyboard_double_arrow_up, size: 16),
                      label: const Text('+1 Oktav'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _shiftPitch(measureIndex, stringRow, columnIndex, -12);
                      },
                      icon: const Icon(Icons.keyboard_double_arrow_down, size: 16),
                      label: const Text('-1 Oktav'),
                    ),
                  ],
                ),

              const SizedBox(height: 12),

              if (!cell.isEmpty)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    _deleteNote(measureIndex, stringRow, columnIndex);
                  },
                  icon: const Icon(Icons.delete, color: Colors.white),
                  label: const Text(
                    'Notayı Sil',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _updateFret(int measureIndex, int stringRow, int columnIndex, int newFret) {
    _pushUndo();
    final stringIndex = 5 - stringRow;
    final pos = FretPosition(stringIndex, newFret);

    final openMidi = Tuning.standard.openStrings[stringIndex];
    final midi = openMidi + newFret;

    final gridSeconds = 60.0 / widget.result.tempo.bpm / widget.result.sheet.subdivision;
    final globalCol = measureIndex * widget.result.sheet.subdivision * 4 + columnIndex;
    final targetStartTime = globalCol * gridSeconds;

    final existingIdx = _tabNotes.indexWhere(
      (tn) => (tn.note.startTime - targetStartTime).abs() < (gridSeconds * 0.8),
    );

    setState(() {
      if (existingIdx >= 0) {
        final existingNote = _tabNotes[existingIdx].note;
        final updatedNote = existingNote.copyWith(midi: midi, confidence: 1.0);
        _tabNotes[existingIdx] = TabNote(updatedNote, pos);
      } else {
        final newNote = DetectedNote(
          midi: midi,
          frequency: midiToFrequency(midi),
          startTime: targetStartTime,
          duration: gridSeconds,
          confidence: 1.0,
        );
        _tabNotes.add(TabNote(newNote, pos));
        _tabNotes.sort((a, b) => a.note.startTime.compareTo(b.note.startTime));
      }
    });

    _saveToDb();
  }

  void _shiftPitch(int measureIndex, int stringRow, int columnIndex, int semitones) {
    _pushUndo();
    final gridSeconds = 60.0 / widget.result.tempo.bpm / widget.result.sheet.subdivision;
    final globalCol = measureIndex * widget.result.sheet.subdivision * 4 + columnIndex;
    final targetStartTime = globalCol * gridSeconds;

    final existingIdx = _tabNotes.indexWhere(
      (tn) => (tn.note.startTime - targetStartTime).abs() < (gridSeconds * 0.8),
    );

    if (existingIdx >= 0) {
      final old = _tabNotes[existingIdx];
      final newMidi = (old.note.midi + semitones).clamp(24, 100);
      final newPos = FretPosition(old.position.string, (old.position.fret + semitones).clamp(0, 24));

      setState(() {
        _tabNotes[existingIdx] = TabNote(
          old.note.copyWith(midi: newMidi, confidence: 1.0),
          newPos,
        );
      });
      _saveToDb();
    }
  }

  void _deleteNote(int measureIndex, int stringRow, int columnIndex) {
    _pushUndo();
    final gridSeconds = 60.0 / widget.result.tempo.bpm / widget.result.sheet.subdivision;
    final globalCol = measureIndex * widget.result.sheet.subdivision * 4 + columnIndex;
    final targetStartTime = globalCol * gridSeconds;

    setState(() {
      _tabNotes.removeWhere(
        (tn) => (tn.note.startTime - targetStartTime).abs() < (gridSeconds * 0.8),
      );
    });
    _saveToDb();
  }

  @override
  Widget build(BuildContext context) {
    const tabRenderer = TabRenderer();
    final sheet = tabRenderer.render(
      notes: _tabNotes,
      tempo: widget.result.tempo,
      tuning: Tuning.standard,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tabı Düzenle (Düzeltme)'),
        actions: [
          IconButton(
            tooltip: 'Geri Al',
            icon: const Icon(Icons.undo, color: AppColors.accent),
            onPressed: _undoStack.isNotEmpty ? _undo : null,
          ),
          IconButton(
            tooltip: 'Tamam',
            icon: const Icon(Icons.check, color: AppColors.accent),
            onPressed: () {
              Navigator.pop(context, _currentRecording);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppColors.surface,
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.accent, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Düzenlemek istediğiniz nota veya boş hücreye dokunun. Değişiklikler anında kaydedilir.',
                      style: TextStyle(
                        fontFamily: 'Archivo',
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: TabGridWidget(
                sheet: sheet,
                onCellTap: _handleCellTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

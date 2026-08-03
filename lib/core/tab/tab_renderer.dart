import '../music/tempo.dart';
import 'guitar.dart';
import 'tab_arranger.dart';

/// Tek bir tab hücresi. Boşsa [fret] null.
class TabCell {
  final int? fret;
  final double? confidence;

  const TabCell({this.fret, this.confidence});

  bool get isEmpty => fret == null;

  /// UI'da düşük güvenli notaları soluk göstermek için.
  bool get isUncertain => confidence != null && confidence! < 0.5;
}

/// Bir ölçü: 6 tel × [columns] sütun.
class TabMeasure {
  final int index;
  final int columns;

  /// rows[tel][sütun] — tel 0 = en tiz (gösterimde en üst).
  final List<List<TabCell>> rows;

  const TabMeasure(this.index, this.columns, this.rows);
}

class TabSheet {
  final List<TabMeasure> measures;
  final Tuning tuning;
  final double bpm;
  final int subdivision;

  const TabSheet({
    required this.measures,
    required this.tuning,
    required this.bpm,
    required this.subdivision,
  });

  int get measureCount => measures.length;
}

/// Yerleşmiş notaları ölçülere bölünmüş tab tablosuna çevirir.
class TabRenderer {
  /// Ölçü başına vuruş (4/4 için 4).
  final int beatsPerMeasure;

  const TabRenderer({this.beatsPerMeasure = 4});

  TabSheet render({
    required List<TabNote> notes,
    required TempoEstimate tempo,
    required Tuning tuning,
    int subdivision = 4,
  }) {
    if (notes.isEmpty) {
      return TabSheet(
        measures: const [],
        tuning: tuning,
        bpm: tempo.bpm,
        subdivision: subdivision,
      );
    }

    final gridSeconds = 60.0 / tempo.bpm / subdivision;
    final columnsPerMeasure = beatsPerMeasure * subdivision;
    final stringCount = tuning.stringCount;

    // Her notanın hangi global sütuna düştüğünü bul
    var maxColumn = 0;
    final placed = <int, TabNote>{};
    for (final n in notes) {
      final col = ((n.note.startTime - tempo.phase) / gridSeconds).round();
      if (col < 0) continue;
      placed[col] = n; // aynı sütunda çakışma olursa son nota kazanır
      if (col > maxColumn) maxColumn = col;
    }

    final measureCount = (maxColumn ~/ columnsPerMeasure) + 1;
    final measures = <TabMeasure>[];

    for (var m = 0; m < measureCount; m++) {
      final rows = List.generate(
        stringCount,
        (_) => List<TabCell>.filled(columnsPerMeasure, const TabCell()),
      );

      for (var c = 0; c < columnsPerMeasure; c++) {
        final global = m * columnsPerMeasure + c;
        final n = placed[global];
        if (n == null) continue;
        // Tel indeksini gösterim satırına çevir: tel 5 (ince e) -> satır 0
        final row = stringCount - 1 - n.position.string;
        rows[row][c] = TabCell(
          fret: n.position.fret,
          confidence: n.note.confidence,
        );
      }
      measures.add(TabMeasure(m, columnsPerMeasure, rows));
    }

    return TabSheet(
      measures: measures,
      tuning: tuning,
      bpm: tempo.bpm,
      subdivision: subdivision,
    );
  }

  /// Metin tab çıktısı. CLI testinde ve panoya kopyalamada kullanılır.
  String toAscii(TabSheet sheet, {int measuresPerLine = 2}) {
    if (sheet.measures.isEmpty) return '(nota bulunamadı)';

    final labels = sheet.tuning.displayLabels;
    final buffer = StringBuffer();

    for (var start = 0;
        start < sheet.measures.length;
        start += measuresPerLine) {
      final chunk = sheet.measures.skip(start).take(measuresPerLine).toList();

      for (var row = 0; row < sheet.tuning.stringCount; row++) {
        buffer.write('${labels[row]}|');
        for (final m in chunk) {
          for (final cell in m.rows[row]) {
            buffer.write(cell.isEmpty ? '--' : cell.fret!.toString().padLeft(2, '-'));
            buffer.write('-');
          }
          buffer.write('|');
        }
        buffer.writeln();
      }
      buffer.writeln();
    }
    return buffer.toString();
  }
}

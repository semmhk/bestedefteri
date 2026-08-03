import 'package:beste_defteri/core/tab/guitar.dart';
import 'package:beste_defteri/core/tab/tab_renderer.dart';
import 'package:beste_defteri/data/export/musicxml_exporter.dart';
import 'package:beste_defteri/data/export/pdf_exporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Stage 3 Exporters', () {
    const sheet = TabSheet(
      measures: [
        TabMeasure(
          0,
          4,
          [
            [TabCell(fret: 1), TabCell(), TabCell(), TabCell()],
            [TabCell(), TabCell(), TabCell(), TabCell()],
            [TabCell(), TabCell(), TabCell(), TabCell()],
            [TabCell(), TabCell(), TabCell(), TabCell()],
            [TabCell(), TabCell(), TabCell(), TabCell()],
            [TabCell(), TabCell(), TabCell(), TabCell()],
          ],
        ),
      ],
      tuning: Tuning.standard,
      bpm: 90,
      subdivision: 4,
    );

    test('MusicXmlExporter generates valid MusicXML string', () {
      final xml = MusicXmlExporter.exportToMusicXml(
        title: 'Test Song',
        sheet: sheet,
      );
      expect(xml, contains('<work-title>Test Song</work-title>'));
      expect(xml, contains('<fret>1</fret>'));
      expect(xml, contains('</score-partwise>'));
    });

    test('PdfExporter generates valid PDF byte stream', () async {
      final pdfBytes = await PdfExporter.generatePdf(
        title: 'Test Song',
        summaryLine: 'A minör · 90 bpm · 1 ölçü',
        sheet: sheet,
      );
      expect(pdfBytes, isNotEmpty);
      expect(pdfBytes.length, greaterThan(100));
    });
  });
}

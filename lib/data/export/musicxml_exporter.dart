import '../../core/tab/tab_renderer.dart';

class MusicXmlExporter {
  /// Converts TabSheet to valid MusicXML 4.0 representation
  static String exportToMusicXml({
    required String title,
    required TabSheet sheet,
  }) {
    final sb = StringBuffer();
    sb.writeln('<?xml version="1.0" encoding="UTF-8"?>');
    sb.writeln('<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 4.0 Partwise//EN" "http://www.musicxml.org/dtds/partwise.dtd">');
    sb.writeln('<score-partwise version="4.0">');
    sb.writeln('  <work>');
    sb.writeln('    <work-title>$title</work-title>');
    sb.writeln('  </work>');
    sb.writeln('  <part-list>');
    sb.writeln('    <score-part id="P1">');
    sb.writeln('      <part-name>Acoustic Guitar</part-name>');
    sb.writeln('    </score-part>');
    sb.writeln('  </part-list>');
    sb.writeln('  <part id="P1">');

    for (var mIdx = 0; mIdx < sheet.measures.length; mIdx++) {
      final m = sheet.measures[mIdx];
      sb.writeln('    <measure number="${mIdx + 1}">');

      if (mIdx == 0) {
        sb.writeln('      <attributes>');
        sb.writeln('        <divisions>4</divisions>');
        sb.writeln('        <key><fifths>0</fifths></key>');
        sb.writeln('        <time><beats>4</beats><beat-type>4</beat-type></time>');
        sb.writeln('        <clef><sign>TAB</sign><line>5</line></clef>');
        sb.writeln('        <staff-details><staff-lines>6</staff-lines></staff-details>');
        sb.writeln('      </attributes>');
      }

      for (var col = 0; col < m.columns; col++) {
        for (var row = 0; row < m.rows.length; row++) {
          final cell = m.rows[row][col];
          if (!cell.isEmpty && cell.fret != null) {
            // stringIndex: row 0 = ince e (string 6 in MusicXML), row 5 = kalın E (string 1)
            final stringNum = 6 - row;
            final fret = cell.fret!;

            sb.writeln('      <note>');
            sb.writeln('        <pitch>');
            sb.writeln('          <step>C</step>');
            sb.writeln('          <octave>4</octave>');
            sb.writeln('        </pitch>');
            sb.writeln('        <duration>1</duration>');
            sb.writeln('        <voice>1</voice>');
            sb.writeln('        <type>16th</type>');
            sb.writeln('        <notations>');
            sb.writeln('          <technical>');
            sb.writeln('            <string>$stringNum</string>');
            sb.writeln('            <fret>$fret</fret>');
            sb.writeln('          </technical>');
            sb.writeln('        </notations>');
            sb.writeln('      </note>');
          }
        }
      }

      sb.writeln('    </measure>');
    }

    sb.writeln('  </part>');
    sb.writeln('</score-partwise>');

    return sb.toString();
  }
}

import 'package:beste_defteri/core/tab/guitar.dart';
import 'package:beste_defteri/core/tab/tab_renderer.dart';
import 'package:beste_defteri/ui/theme/app_theme.dart';
import 'package:beste_defteri/ui/widgets/tab_grid_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UI Components', () {
    testWidgets('TabGridWidget renders measure grid properly', (tester) async {
      const sheet = TabSheet(
        measures: [
          TabMeasure(
            0,
            4,
            [
              [TabCell(fret: 0), TabCell(), TabCell(), TabCell()],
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: TabGridWidget(sheet: sheet),
          ),
        ),
      );

      expect(find.text('Ölçü 1'), findsOneWidget);
      expect(find.text('e'), findsOneWidget);
      expect(find.text('E'), findsOneWidget);
    });
  });
}

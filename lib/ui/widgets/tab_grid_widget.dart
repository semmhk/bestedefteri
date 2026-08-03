import 'package:flutter/material.dart';

import '../../core/tab/tab_renderer.dart';
import '../theme/app_theme.dart';

class TabGridWidget extends StatelessWidget {
  final TabSheet sheet;
  final Function(int measureIndex, int stringRow, int columnIndex, TabCell cell)? onCellTap;

  const TabGridWidget({
    super.key,
    required this.sheet,
    this.onCellTap,
  });

  @override
  Widget build(BuildContext context) {
    if (sheet.measures.isEmpty) {
      return const Center(
        child: Text(
          'Tab oluşturulacak nota bulunamadı.',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }

    final labels = sheet.tuning.displayLabels; // ['e', 'B', 'G', 'D', 'A', 'E']

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tel etiketleri sütunu
            Column(
              children: List.generate(6, (rowIdx) {
                return Container(
                  height: 36,
                  width: 30,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    labels[rowIdx],
                    style: const TextStyle(
                      fontFamily: 'Archivo',
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                      fontSize: 14,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(width: 8),

            // Ölçüler
            Row(
              children: List.generate(sheet.measures.length, (mIdx) {
                final measure = sheet.measures[mIdx];
                return Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Ölçü başlığı
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 4),
                        child: Text(
                          'Ölçü ${mIdx + 1}',
                          style: const TextStyle(
                            fontFamily: 'Archivo',
                            fontSize: 10,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      // 6 satır
                      ...List.generate(6, (rowIdx) {
                        return Container(
                          height: 36,
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: AppColors.border,
                                width: 1.0,
                              ),
                            ),
                          ),
                          child: Row(
                            children: List.generate(measure.columns, (colIdx) {
                              final cell = measure.rows[rowIdx][colIdx];
                              final isUncertain = cell.isUncertain;

                              return InkWell(
                                onTap: onCellTap != null
                                    ? () => onCellTap!(mIdx, rowIdx, colIdx, cell)
                                    : null,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  margin: const EdgeInsets.symmetric(horizontal: 2),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: cell.isEmpty
                                        ? Colors.transparent
                                        : (isUncertain
                                            ? AppColors.accentDark
                                            : AppColors.border),
                                    borderRadius: BorderRadius.circular(4),
                                    border: isUncertain
                                        ? Border.all(color: AppColors.accent, width: 1.5)
                                        : null,
                                  ),
                                  child: Text(
                                    cell.isEmpty ? '-' : '${cell.fret}',
                                    style: TextStyle(
                                      fontFamily: 'Archivo',
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isUncertain
                                          ? AppColors.accent
                                          : (cell.isEmpty
                                              ? AppColors.textMuted
                                              : AppColors.text),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        );
                      }),
                    ],
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

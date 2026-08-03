import 'package:flutter/material.dart';

import '../../core/music/chords.dart';
import '../theme/app_theme.dart';

class ChordStripWidget extends StatelessWidget {
  final ChordSet? chordSet;
  final VoidCallback? onSuggestTap;

  const ChordStripWidget({
    super.key,
    this.chordSet,
    this.onSuggestTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AppColors.surface,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chordSet != null ? chordSet!.name : 'Akor Dizilimi',
                  style: const TextStyle(
                    fontFamily: 'Archivo',
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: (chordSet?.names ?? ['-']).map((chord) {
                      return Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.accentDark,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.accent),
                        ),
                        child: Text(
                          chord,
                          style: const TextStyle(
                            fontFamily: 'Archivo',
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppColors.accent,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          if (onSuggestTap != null)
            TextButton.icon(
              onPressed: onSuggestTap,
              icon: const Icon(Icons.auto_awesome, color: AppColors.accent, size: 18),
              label: const Text(
                'Akor Önerileri',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

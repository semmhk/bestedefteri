import 'package:flutter/material.dart';

import '../../core/music/chords.dart';
import '../theme/app_theme.dart';

class ChordSuggestionsScreen extends StatelessWidget {
  final List<ChordSet> chordSets;

  const ChordSuggestionsScreen({
    super.key,
    required this.chordSets,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Uygun Akor Önerileri')),
      body: SafeArea(
        child: chordSets.isEmpty
            ? const Center(
                child: Text(
                  'Akor önerisi üretilemedi.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: chordSets.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final set = chordSets[index];

                  return InkWell(
                    onTap: () {
                      Navigator.pop(context, set);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                set.name,
                                style: const TextStyle(
                                  fontFamily: 'Archivo',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.accent,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.accentDark,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  set.mood,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: set.names.map((chordName) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Text(
                                  chordName,
                                  style: const TextStyle(
                                    fontFamily: 'Archivo',
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: AppColors.text,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

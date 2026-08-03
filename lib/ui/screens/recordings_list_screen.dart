import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'tab_view_screen.dart';

class RecordingsListScreen extends ConsumerWidget {
  const RecordingsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncRecordings = ref.watch(recordingsListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kayıtlarım')),
      body: SafeArea(
        child: asyncRecordings.when(
          data: (recordings) {
            if (recordings.isEmpty) {
              return const Center(
                child: Text(
                  'Henüz kaydedilmiş melodi yok.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: recordings.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final rec = recordings[index];
                final sec = (rec.durationMs / 1000).toStringAsFixed(1);
                final isGitar = rec.source == 'gitar';

                return Dismissible(
                  key: Key('rec_${rec.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: AppColors.error,
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    ref.read(recordingRepositoryProvider).deleteRecording(rec.id);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('${rec.title} silindi')),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      title: Text(
                        rec.title,
                        style: const TextStyle(
                          fontFamily: 'Archivo',
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '$sec sn · ${rec.createdAt.day}.${rec.createdAt.month}.${rec.createdAt.year}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isGitar
                              ? AppColors.accentDark
                              : AppColors.border,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isGitar ? Icons.mic : Icons.grid_on,
                          color: AppColors.accent,
                          size: 20,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              rec.source.toUpperCase(),
                              style: const TextStyle(
                                fontFamily: 'Archivo',
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_ios,
                            color: AppColors.textSecondary,
                            size: 16,
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => TabViewScreen(recording: rec),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            );
          },
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.accent),
          ),
          error: (err, _) => Center(
            child: Text(
              'Hata: $err',
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ),
      ),
    );
  }
}

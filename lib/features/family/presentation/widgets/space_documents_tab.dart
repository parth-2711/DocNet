import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/vault_ui.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../controllers/family_controller.dart';

/// Shared Documents tab inside SpaceDetailScreen.
class SpaceDocumentsTab extends ConsumerWidget {
  const SpaceDocumentsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUid =
        ref.watch(familyControllerProvider.notifier).currentUserUid;
    final spaceDocs = ref
        .watch(documentsControllerProvider)
        .rawDocuments
        .where(
          (d) =>
              d.category == 'Shared' ||
              d.category == 'Family' ||
              d.ownerUid != currentUid,
        )
        .toList();

    return RefreshIndicator(
      onRefresh: () =>
          ref.read(documentsControllerProvider.notifier).loadDocuments(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.standard),
        children: [
          VaultSurface(
            padding: const EdgeInsets.all(AppSpacing.standard),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Shared Documents (${spaceDocs.length})',
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.upload_file_outlined, size: 17),
                      label: const Text('Share'),
                      onPressed: () => context.go('/documents'),
                    ),
                  ],
                ),
                if (spaceDocs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        Icon(
                          Icons.folder_shared_outlined,
                          size: 36,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No shared documents yet',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Share any file from your vault or fulfill a document request.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  for (int index = 0; index < spaceDocs.length; index++) ...[
                    if (index > 0) const VaultHairlineDivider(indent: 52),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          borderRadius: AppRadius.smallBorderRadius,
                        ),
                        child: Icon(
                          Icons.file_present_outlined,
                          color: theme.colorScheme.secondary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        spaceDocs[index].decryptedName ?? 'Shared Document',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${spaceDocs[index].category} • ${(spaceDocs[index].originalSizeBytes / 1024).toStringAsFixed(1)} KB',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, size: 19),
                      onTap: () => context.go(
                        '/documents/${spaceDocs[index].documentId}',
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

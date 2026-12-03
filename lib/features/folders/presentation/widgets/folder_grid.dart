import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../controllers/folder_controller.dart';
import 'create_folder_dialog.dart';
import 'folder_actions.dart';
import 'folder_card.dart';

/// Responsive folder grid for the Home dashboard (2 columns on phone, 3 on tablet/desktop).
class FolderGrid extends ConsumerWidget {
  const FolderGrid({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folderState = ref.watch(folderControllerProvider);
    final docsState = ref.watch(documentsControllerProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= AppConstants.compactMaxWidth ? 3 : 2;
    final folders = folderState.folders;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: folders.length + 1,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.52,
      ),
      itemBuilder: (context, index) {
        if (index == folders.length) {
          return Material(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: AppRadius.largeBorderRadius,
            child: InkWell(
              onTap: () => showCreateOrEditFolderSheet(context, ref),
              borderRadius: AppRadius.largeBorderRadius,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: AppRadius.largeBorderRadius,
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkOutline
                        : AppColors.lightOutline,
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.create_new_folder_outlined,
                      size: 26,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'New Folder',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final folder = folders[index];
        final count = FolderController.countDocsInFolder(
          folder,
          docsState.rawDocuments,
        );

        return FolderCard(
          folder: folder,
          documentCount: count,
          onTap: () => context.go('/folder/${folder.folderId}'),
          onLongPress: () => showFolderActionsSheet(context, ref, folder),
        );
      },
    );
  }
}

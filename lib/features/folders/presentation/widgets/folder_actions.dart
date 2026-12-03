import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../../domain/entities/folder_record.dart';
import '../controllers/folder_controller.dart';
import 'create_folder_dialog.dart';

/// Opens the long-press action sheet for [folder] with Open, Edit, and Delete options.
Future<void> showFolderActionsSheet(
  BuildContext context,
  WidgetRef ref,
  FolderRecord folder,
) async {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final docs = ref.read(documentsControllerProvider).rawDocuments;
  final docCount = FolderController.countDocsInFolder(folder, docs);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.standard,
          0,
          AppSpacing.standard,
          AppSpacing.standard,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Text(
                folder.iconEmoji,
                style: const TextStyle(fontSize: 22),
              ),
              title: Text(
                folder.name,
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(
                '${folder.isSmartFolder ? 'Smart category folder' : 'Custom vault folder'} • $docCount ${docCount == 1 ? 'doc' : 'docs'}',
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.folder_open_rounded),
              title: const Text('Open Folder'),
              onTap: () {
                Navigator.pop(sheetCtx);
                context.go('/folder/${folder.folderId}');
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(
                folder.isSmartFolder
                    ? 'Edit Icon & Color'
                    : 'Edit Folder',
              ),
              onTap: () {
                Navigator.pop(sheetCtx);
                showCreateOrEditFolderSheet(
                  context,
                  ref,
                  existingFolder: folder,
                );
              },
            ),
            if (!folder.isSmartFolder)
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: isDark ? AppColors.darkError : AppColors.lightError,
                ),
                title: Text(
                  'Delete Folder',
                  style: TextStyle(
                    color: isDark ? AppColors.darkError : AppColors.lightError,
                  ),
                ),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  await confirmAndDeleteFolder(context, ref, folder);
                },
              ),
          ],
        ),
      ),
    ),
  );
}

/// Checks if [folder] is empty before deleting.
/// If non-empty, instructs the user to empty it or move its documents first.
Future<void> confirmAndDeleteFolder(
  BuildContext context,
  WidgetRef ref,
  FolderRecord folder, {
  VoidCallback? onDeleted,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final docs = ref.read(documentsControllerProvider).rawDocuments;
  final docCount = FolderController.countDocsInFolder(folder, docs);

  if (docCount > 0) {
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        title: const Text('Folder Is Not Empty'),
        content: Text(
          '"${folder.name}" contains $docCount document${docCount == 1 ? '' : 's'}. '
          'Please empty this folder or move the documents to another folder before deleting it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dlgCtx);
              context.go('/folder/${folder.folderId}');
            },
            child: const Text('Open Folder'),
          ),
        ],
      ),
    );
    return;
  }

  final confirm = await showDialog<bool>(
    context: context,
    builder: (dlgCtx) => AlertDialog(
      title: const Text('Delete Folder?'),
      content: Text(
        'Are you sure you want to delete "${folder.name}"?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dlgCtx, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: isDark ? AppColors.darkError : AppColors.lightError,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(dlgCtx, true),
          child: const Text('Delete Folder'),
        ),
      ],
    ),
  );

  if (confirm == true) {
    await ref
        .read(folderControllerProvider.notifier)
        .deleteFolder(folder.folderId, documents: docs);
    onDeleted?.call();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Deleted folder "${folder.name}"')),
      );
    }
  }
}

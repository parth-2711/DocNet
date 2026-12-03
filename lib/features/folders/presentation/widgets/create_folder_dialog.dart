import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../documents/domain/entities/document_record.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../../domain/entities/folder_record.dart';
import '../controllers/folder_controller.dart';

/// Opens a modal bottom sheet to create a new folder or edit an existing one.
Future<FolderRecord?> showCreateOrEditFolderSheet(
  BuildContext context,
  WidgetRef ref, {
  FolderRecord? existingFolder,
}) {
  final isEditing = existingFolder != null;
  final isSmart = existingFolder?.isSmartFolder ?? false;
  final nameController = TextEditingController(
    text: existingFolder?.name ?? '',
  );
  final formKey = GlobalKey<FormState>();
  String selectedEmoji = existingFolder?.iconEmoji ?? '📁';
  String selectedColor =
      existingFolder?.colorHex ?? FolderPresets.colorHexPalette.first;

  return showModalBottomSheet<FolderRecord>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (context, setState) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.large,
            0,
            AppSpacing.large,
            AppSpacing.large + bottomInset,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    isEditing
                        ? (isSmart
                              ? 'Customize Smart Folder'
                              : 'Edit Folder')
                        : 'New Folder',
                    style: theme.textTheme.titleLarge,
                  ),
                  if (isSmart) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Smart folder names match their category. You can customize the icon and color.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.standard),
                  TextFormField(
                    controller: nameController,
                    enabled: !isSmart,
                    autofocus: !isEditing,
                    decoration: InputDecoration(
                      labelText: 'Folder Name',
                      hintText: 'e.g. Tax 2026, Passports, Property',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          selectedEmoji,
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter a folder name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.standard),
                  Text(
                    'ICON',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 0.6,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: FolderPresets.emojis.map((emoji) {
                      final isSelected = selectedEmoji == emoji;
                      return InkWell(
                        onTap: () => setState(() => selectedEmoji = emoji),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 42,
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? theme.colorScheme.secondary.withAlpha(32)
                                : (isDark
                                      ? AppColors.darkSurfaceVariant
                                      : AppColors.lightSurfaceVariant),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? theme.colorScheme.secondary
                                  : Colors.transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 20),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.standard),
                  Text(
                    'ACCENT COLOR',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 0.6,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: FolderPresets.colorHexPalette.map((hex) {
                      final color = Color(
                        int.parse('FF${hex.replaceFirst('#', '')}', radix: 16),
                      );
                      final isSelected =
                          selectedColor.toUpperCase() == hex.toUpperCase();
                      return InkWell(
                        onTap: () => setState(() => selectedColor = hex),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? (isDark ? Colors.white : Colors.black)
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.large),
                  ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final notifier = ref.read(
                        folderControllerProvider.notifier,
                      );
                      FolderRecord result;
                      if (isEditing) {
                        result = existingFolder.copyWith(
                          name: isSmart
                              ? existingFolder.name
                              : nameController.text.trim(),
                          iconEmoji: selectedEmoji,
                          colorHex: selectedColor,
                        );
                        await notifier.updateFolder(result);
                      } else {
                        result = await notifier.createFolder(
                          name: nameController.text.trim(),
                          iconEmoji: selectedEmoji,
                          colorHex: selectedColor,
                        );
                      }
                      if (sheetCtx.mounted) {
                        Navigator.pop(sheetCtx, result);
                      }
                    },
                    child: Text(isEditing ? 'Save Changes' : 'Create Folder'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Opens a clean bottom sheet to move [document] into any folder or remove it from folders.
Future<void> showMoveToFolderSheet(
  BuildContext context,
  WidgetRef ref,
  DocumentRecord document,
) {
  final folderState = ref.read(folderControllerProvider);
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  return showModalBottomSheet<void>(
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Move to Folder',
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        document.decryptedName ?? 'Encrypted Document',
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                  label: const Text('New'),
                  onPressed: () async {
                    final created = await showCreateOrEditFolderSheet(
                      sheetCtx,
                      ref,
                    );
                    if (created != null && sheetCtx.mounted) {
                      await ref
                          .read(documentsControllerProvider.notifier)
                          .moveDocumentToFolder(
                            documentId: document.documentId,
                            targetFolderId: created.folderId,
                          );
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.compact),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.inputBorderRadius,
                    ),
                    leading: const Icon(Icons.folder_off_outlined),
                    title: const Text('No Custom Folder (Auto-sort)'),
                    trailing: document.folderId == null
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: theme.colorScheme.secondary,
                          )
                        : null,
                    onTap: () async {
                      await ref
                          .read(documentsControllerProvider.notifier)
                          .moveDocumentToFolder(
                            documentId: document.documentId,
                            targetFolderId: null,
                          );
                      if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                    },
                  ),
                  for (final folder in folderState.folders)
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.inputBorderRadius,
                      ),
                      leading: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: folder.accentColor.withAlpha(isDark ? 35 : 22),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          folder.iconEmoji,
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                      title: Text(folder.name),
                      subtitle: folder.isSmartFolder
                          ? const Text('Smart category folder')
                          : null,
                      trailing: document.folderId == folder.folderId
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: theme.colorScheme.secondary,
                            )
                          : null,
                      onTap: () async {
                        await ref
                            .read(documentsControllerProvider.notifier)
                            .moveDocumentToFolder(
                              documentId: document.documentId,
                              targetFolderId: folder.folderId,
                            );
                        if (sheetCtx.mounted) {
                          Navigator.pop(sheetCtx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Moved to "${folder.name}"'),
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

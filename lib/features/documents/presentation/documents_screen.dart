import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../folders/presentation/controllers/folder_controller.dart';
import '../../folders/presentation/widgets/create_folder_dialog.dart';
import '../../folders/presentation/widgets/folder_actions.dart';
import '../../sync/domain/entities/conflict_resolution.dart';
import '../../sync/domain/entities/sync_operation.dart';
import '../../sync/presentation/controllers/sync_controller.dart';
import '../domain/entities/document_record.dart';
import '../domain/services/document_search_engine.dart';
import 'controllers/documents_controller.dart';
import 'widgets/manage_document_access_sheet.dart';
import 'widgets/upload_document_dialog.dart';

/// Documents Screen with clean search bar, crisp filter pills, and grouped document rows.
class DocumentsScreen extends ConsumerWidget {
  const DocumentsScreen({super.key});

  void _showUploadDialog(BuildContext context, WidgetRef ref) {
    showUploadDocumentDialog(context, ref);
  }

  void _showConflictDialog(
    BuildContext context,
    WidgetRef ref,
    SyncOperation conflictOp,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.lightWarning),
            SizedBox(width: 8),
            Text('Version Conflict'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'A newer version of this document was committed from another authorized device.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: AppSpacing.standard),
            Text(
              'Document ID: ${conflictOp.documentId.substring(0, conflictOp.documentId.length > 8 ? 8 : conflictOp.documentId.length)}...',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            ),
            if (conflictOp.expectedParentVersionId != null)
              Text(
                'Expected Parent: ${conflictOp.expectedParentVersionId!.substring(0, conflictOp.expectedParentVersionId!.length > 8 ? 8 : conflictOp.expectedParentVersionId!.length)}...',
                style: const TextStyle(fontSize: 12),
              ),
            const SizedBox(height: AppSpacing.standard),
            const Text(
              'How would you like to resolve this conflict?',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              ref
                  .read(syncControllerProvider.notifier)
                  .resolveConflict(
                    operationId: conflictOp.operationId,
                    strategy: ConflictResolutionStrategy.keepRemote,
                  );
            },
            child: const Text('Keep Remote'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              ref
                  .read(syncControllerProvider.notifier)
                  .resolveConflict(
                    operationId: conflictOp.operationId,
                    strategy: ConflictResolutionStrategy.saveBoth,
                  );
            },
            child: const Text('Save Both'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              ref
                  .read(syncControllerProvider.notifier)
                  .resolveConflict(
                    operationId: conflictOp.operationId,
                    strategy: ConflictResolutionStrategy.keepLocal,
                  );
            },
            child: const Text('Keep Local as New Version'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(documentsControllerProvider);
    final syncState = ref.watch(syncControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Documents'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            tooltip: 'Sync & Refresh Documents',
            onPressed: () {
              ref.read(documentsControllerProvider.notifier).loadDocuments();
            },
          ),
          IconButton(
            icon: Icon(
              state.filter.favoritesOnly
                  ? Icons.star_rounded
                  : Icons.star_outline_rounded,
              size: 22,
              color: state.filter.favoritesOnly ? Colors.amber : null,
            ),
            tooltip: state.filter.favoritesOnly
                ? 'Show All Documents'
                : 'Filter Favorites',
            onPressed: () {
              ref
                  .read(documentsControllerProvider.notifier)
                  .toggleFavoritesOnly();
            },
          ),
          PopupMenuButton<DocumentSortOption>(
            icon: const Icon(Icons.sort_rounded, size: 22),
            tooltip: 'Sort Documents',
            initialValue: state.filter.sortBy,
            onSelected: (option) {
              ref
                  .read(documentsControllerProvider.notifier)
                  .setSortOption(option);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: DocumentSortOption.dateDesc,
                child: Row(
                  children: [
                    Icon(Icons.calendar_today_rounded, size: 16),
                    SizedBox(width: 8),
                    Text('Newest First'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: DocumentSortOption.dateAsc,
                child: Row(
                  children: [
                    Icon(Icons.history_rounded, size: 16),
                    SizedBox(width: 8),
                    Text('Oldest First'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: DocumentSortOption.nameAsc,
                child: Row(
                  children: [
                    Icon(Icons.sort_by_alpha_rounded, size: 16),
                    SizedBox(width: 8),
                    Text('Name (A - Z)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: DocumentSortOption.nameDesc,
                child: Row(
                  children: [
                    Icon(Icons.sort_by_alpha_rounded, size: 16),
                    SizedBox(width: 8),
                    Text('Name (Z - A)'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: DocumentSortOption.sizeDesc,
                child: Row(
                  children: [
                    Icon(Icons.data_usage_rounded, size: 16),
                    SizedBox(width: 8),
                    Text('Size (Largest First)'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.standard,
                vertical: 6,
              ),
              child: VaultSurface(
                backgroundColor:
                    (isDark ? AppColors.darkWarning : AppColors.lightWarning)
                        .withAlpha(18),
                borderColor:
                    (isDark ? AppColors.darkWarning : AppColors.lightWarning)
                        .withAlpha(70),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_off_rounded,
                      size: 18,
                      color: isDark
                          ? AppColors.darkWarning
                          : AppColors.lightWarning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        state.errorMessage!,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? AppColors.darkWarning
                              : AppColors.lightWarning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (syncState.conflicts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.standard,
                vertical: AppSpacing.compact,
              ),
              child: VaultSurface(
                backgroundColor:
                    (isDark ? AppColors.darkError : AppColors.lightError)
                        .withAlpha(18),
                borderColor:
                    (isDark ? AppColors.darkError : AppColors.lightError)
                        .withAlpha(70),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.standard,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: isDark
                          ? AppColors.darkError
                          : AppColors.lightError,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.small),
                    Expanded(
                      child: Text(
                        '${syncState.conflicts.length} conflict(s) need attention.',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.darkError
                              : AppColors.lightError,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.darkError
                            : AppColors.lightError,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        minimumSize: const Size(60, 32),
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.smallBorderRadius,
                        ),
                      ),
                      onPressed: () {
                        _showConflictDialog(
                          context,
                          ref,
                          syncState.conflicts.first,
                        );
                      },
                      child: const Text(
                        'Resolve',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Search Bar (SEARCH-001)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.standard,
              AppSpacing.compact,
              AppSpacing.standard,
              AppSpacing.compact,
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search decrypted names, tags...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: state.filter.searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          ref
                              .read(documentsControllerProvider.notifier)
                              .setSearchQuery('');
                        },
                      )
                    : null,
                fillColor: isDark
                    ? AppColors.darkSurface
                    : AppColors.lightSurface,
              ),
              onChanged: (val) {
                ref
                    .read(documentsControllerProvider.notifier)
                    .setSearchQuery(val);
              },
            ),
          ),

          // Filter Chips Strip
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.standard,
              vertical: 4,
            ),
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.compact),
                  child: FilterChip(
                    avatar: state.filter.favoritesOnly
                        ? const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: Colors.amber,
                          )
                        : null,
                    label: const Text('Favorites'),
                    selected: state.filter.favoritesOnly,
                    onSelected: (_) {
                      ref
                          .read(documentsControllerProvider.notifier)
                          .toggleFavoritesOnly();
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.compact),
                  child: FilterChip(
                    label: const Text('All'),
                    selected:
                        state.selectedCategory == 'All' &&
                        state.filter.folderId == null &&
                        !state.filter.favoritesOnly &&
                        state.filter.ownershipScope ==
                            DocumentOwnershipScope.all,
                    onSelected: (_) {
                      final notifier = ref.read(
                        documentsControllerProvider.notifier,
                      );
                      notifier.selectCategory('All');
                      notifier.selectFolder();
                      notifier.setOwnershipScope(DocumentOwnershipScope.all);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.compact),
                  child: FilterChip(
                    avatar: Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color:
                          state.filter.ownershipScope ==
                              DocumentOwnershipScope.myVault
                          ? (isDark ? AppColors.darkBackground : Colors.white)
                          : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary),
                    ),
                    label: const Text('My Vault'),
                    selected:
                        state.filter.ownershipScope ==
                        DocumentOwnershipScope.myVault,
                    onSelected: (_) {
                      final isAlready =
                          state.filter.ownershipScope ==
                          DocumentOwnershipScope.myVault;
                      ref
                          .read(documentsControllerProvider.notifier)
                          .setOwnershipScope(
                            isAlready
                                ? DocumentOwnershipScope.all
                                : DocumentOwnershipScope.myVault,
                          );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.compact),
                  child: FilterChip(
                    avatar: Icon(
                      Icons.people_outline_rounded,
                      size: 15,
                      color:
                          state.filter.ownershipScope ==
                              DocumentOwnershipScope.sharedWithMe
                          ? (isDark ? AppColors.darkBackground : Colors.white)
                          : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary),
                    ),
                    label: const Text('Shared with Me'),
                    selected:
                        state.filter.ownershipScope ==
                        DocumentOwnershipScope.sharedWithMe,
                    onSelected: (_) {
                      final isAlready =
                          state.filter.ownershipScope ==
                          DocumentOwnershipScope.sharedWithMe;
                      ref
                          .read(documentsControllerProvider.notifier)
                          .setOwnershipScope(
                            isAlready
                                ? DocumentOwnershipScope.all
                                : DocumentOwnershipScope.sharedWithMe,
                          );
                    },
                  ),
                ),
                ...AppConstants.defaultCategories.map((category) {
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.compact),
                    child: FilterChip(
                      label: Text(category),
                      selected: state.selectedCategory == category,
                      onSelected: (_) {
                        ref
                            .read(documentsControllerProvider.notifier)
                            .selectCategory(category);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Compact Horizontal Folders Strip
          Builder(
            builder: (context) {
              final folderState = ref.watch(folderControllerProvider);
              if (folderState.folders.isEmpty) {
                return const SizedBox.shrink();
              }
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.standard,
                  0,
                  AppSpacing.standard,
                  6,
                ),
                child: Row(
                  children: [
                    if (state.filter.folderId != null)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.compact),
                        child: ActionChip(
                          avatar: const Icon(Icons.close_rounded, size: 15),
                          label: const Text('All Folders'),
                          onPressed: () {
                            ref
                                .read(documentsControllerProvider.notifier)
                                .selectFolder();
                          },
                        ),
                      ),
                    ...folderState.folders.map((folder) {
                      final isSelected =
                          state.filter.folderId == folder.folderId;
                      final count = FolderController.countDocsInFolder(
                        folder,
                        state.rawDocuments,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.compact),
                        child: GestureDetector(
                          onLongPress: () =>
                              showFolderActionsSheet(context, ref, folder),
                          child: FilterChip(
                            label: Text(
                              '${folder.iconEmoji} ${folder.name} ($count)',
                            ),
                            selected: isSelected,
                            onSelected: (_) {
                              final notifier = ref.read(
                                documentsControllerProvider.notifier,
                              );
                              if (isSelected) {
                                notifier.selectFolder();
                              } else {
                                notifier.selectFolder(
                                  folderId: folder.folderId,
                                  smartCategory: folder.isSmartFolder
                                      ? folder.smartCategory
                                      : null,
                                );
                              }
                            },
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
          ),

          // Documents Content
          Expanded(
            child: state.isUploading
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: AppSpacing.standard),
                        Text(
                          'Encrypting file on this device...',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref
                        .read(documentsControllerProvider.notifier)
                        .loadDocuments(),
                    child: state.documents.isEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minHeight: constraints.maxHeight,
                                    ),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(
                                          AppSpacing.large,
                                        ),
                                        child: VaultSurface(
                                          padding: const EdgeInsets.all(
                                            AppSpacing.large,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 52,
                                                height: 52,
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? AppColors
                                                            .darkSurfaceVariant
                                                      : AppColors
                                                            .lightSurfaceVariant,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: Icon(
                                                  Icons.folder_open_rounded,
                                                  size: 26,
                                                  color: theme
                                                      .colorScheme
                                                      .secondary,
                                                ),
                                              ),
                                              const SizedBox(
                                                height: AppSpacing.standard,
                                              ),
                                              Text(
                                                'No documents in this category',
                                                style:
                                                    theme.textTheme.titleMedium,
                                                textAlign: TextAlign.center,
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                'Files added here are encrypted locally with AES-256-GCM before syncing.',
                                                textAlign: TextAlign.center,
                                                style:
                                                    theme.textTheme.bodySmall,
                                              ),
                                              const SizedBox(
                                                height: AppSpacing.section,
                                              ),
                                              ElevatedButton.icon(
                                                icon: const Icon(
                                                  Icons.add_rounded,
                                                  size: 19,
                                                ),
                                                label: const Text(
                                                  'Add Document',
                                                ),
                                                onPressed: () =>
                                                    _showUploadDialog(
                                                      context,
                                                      ref,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                          )
                        : SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.standard,
                              AppSpacing.compact,
                              AppSpacing.standard,
                              88,
                            ),
                            child: VaultSurface(
                              child: Column(
                                children: [
                                  for (
                                    int i = 0;
                                    i < state.documents.length;
                                    i++
                                  ) ...[
                                    if (i > 0)
                                      const VaultHairlineDivider(indent: 68),
                                    _DocumentCard(
                                      doc: state.documents[i],
                                      isDark: isDark,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        onPressed: () => _showUploadDialog(context, ref),
        child: const Icon(Icons.add_rounded, size: 26),
      ),
    );
  }
}

/// Architectural document row with restrained file icon, metadata, and sharing indicator.
class _DocumentCard extends ConsumerWidget {
  final DocumentRecord doc;
  final bool isDark;

  const _DocumentCard({required this.doc, required this.isDark});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentUid =
        ref.watch(authControllerProvider).userProfile?.uid ?? 'guest-uid';
    final isSharedWithMe = doc.ownerUid != currentUid;
    final isPdf =
        doc.mimeType == 'application/pdf' ||
        doc.decryptedName?.toLowerCase().endsWith('.pdf') == true;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.standard,
        vertical: 6,
      ),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceVariant
              : AppColors.lightSurfaceVariant,
          borderRadius: AppRadius.smallBorderRadius,
        ),
        child: Icon(
          isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
          color: isPdf ? const Color(0xFFDC2626) : theme.colorScheme.secondary,
          size: 21,
        ),
      ),
      title: Text(
        doc.decryptedName ?? 'Encrypted Document',
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 3),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                '${doc.category} • ${(doc.originalSizeBytes / 1024).toStringAsFixed(1)} KB',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (isSharedWithMe)
                VaultPillBadge(
                  label: 'SHARED',
                  color: theme.colorScheme.secondary,
                ),
            ],
          ),
          if (doc.decryptedTags.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: doc.decryptedTags
                  .map(
                    (tag) => Text(
                      '#$tag',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              doc.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: doc.isFavorite
                  ? Colors.amber
                  : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary),
              size: 21,
            ),
            tooltip: doc.isFavorite ? 'Unfavorite' : 'Favorite',
            onPressed: () {
              ref
                  .read(documentsControllerProvider.notifier)
                  .toggleFavorite(doc.documentId);
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded, size: 20),
            tooltip: 'More actions',
            onSelected: (value) {
              if (value == 'open') {
                context.go('/documents/${doc.documentId}');
              } else if (value == 'move') {
                showMoveToFolderSheet(context, ref, doc);
              } else if (value == 'share') {
                showManageDocumentAccessSheet(
                  context: context,
                  ref: ref,
                  document: doc,
                );
              } else if (value == 'delete') {
                _confirmAndDelete(context, ref, doc);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'open',
                child: Row(
                  children: [
                    Icon(Icons.visibility_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Open'),
                  ],
                ),
              ),
              if (!isSharedWithMe)
                const PopupMenuItem(
                  value: 'move',
                  child: Row(
                    children: [
                      Icon(Icons.drive_file_move_outline, size: 18),
                      SizedBox(width: 8),
                      Text('Move to Folder'),
                    ],
                  ),
                ),
              if (!isSharedWithMe)
                const PopupMenuItem(
                  value: 'share',
                  child: Row(
                    children: [
                      Icon(Icons.admin_panel_settings_outlined, size: 18),
                      SizedBox(width: 8),
                      Text('Manage Access'),
                    ],
                  ),
                ),
              if (!isSharedWithMe)
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: AppColors.lightError,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Delete',
                        style: TextStyle(color: AppColors.lightError),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
      onTap: () {
        context.go('/documents/${doc.documentId}');
      },
      onLongPress: isSharedWithMe
          ? null
          : () => showMoveToFolderSheet(context, ref, doc),
    );
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    WidgetRef ref,
    DocumentRecord doc,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text(
          'Are you sure you want to delete "${doc.decryptedName ?? 'this document'}"?\n\nIt will be moved to trash and removed from your vault.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightError,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await ref
          .read(documentsControllerProvider.notifier)
          .deleteDocument(documentId: doc.documentId, ownerUid: doc.ownerUid);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '"${doc.decryptedName ?? 'Document'}" moved to trash',
            ),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                ref
                    .read(documentsControllerProvider.notifier)
                    .restoreDocument(doc.documentId);
              },
            ),
          ),
        );
      }
    }
  }
}

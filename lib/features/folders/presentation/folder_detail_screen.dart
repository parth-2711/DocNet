import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../documents/domain/entities/document_record.dart';
import '../../documents/domain/services/document_search_engine.dart';
import '../../documents/presentation/controllers/documents_controller.dart';
import '../../documents/presentation/widgets/manage_document_access_sheet.dart';
import '../../documents/presentation/widgets/upload_document_dialog.dart';
import 'controllers/folder_controller.dart';
import 'widgets/create_folder_dialog.dart';
import 'widgets/folder_actions.dart';

/// Folder detail view displaying encrypted documents belonging to a specific folder,
/// with sorting, inline search, move-to-folder, and folder-scoped upload.
class FolderDetailScreen extends ConsumerStatefulWidget {
  final String folderId;

  const FolderDetailScreen({super.key, required this.folderId});

  @override
  ConsumerState<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends ConsumerState<FolderDetailScreen> {
  bool _showSearch = false;
  String _searchQuery = '';
  DocumentSortOption _sortBy = DocumentSortOption.dateDesc;

  String _formatUpdated(DateTime dt) {
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Future<void> _confirmAndDeleteDoc(DocumentRecord doc) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: Text(
          'Are you sure you want to delete "${doc.decryptedName ?? 'this document'}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark
                  ? AppColors.darkError
                  : AppColors.lightError,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref
          .read(documentsControllerProvider.notifier)
          .deleteDocument(documentId: doc.documentId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final folderState = ref.watch(folderControllerProvider);
    final docsState = ref.watch(documentsControllerProvider);
    final currentUserUid = ref.watch(authControllerProvider).userProfile?.uid;

    final folder = folderState.folders
        .where((f) => f.folderId == widget.folderId)
        .firstOrNull;

    if (folder == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Folder')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Folder not found.'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => context.go('/home'),
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      );
    }

    final filteredDocs = DocumentSearchEngine.applyFilter(
      documents: docsState.rawDocuments,
      filter: DocumentFilter(
        folderId: folder.folderId,
        folderSmartCategory: folder.isSmartFolder ? folder.smartCategory : null,
        searchQuery: _searchQuery,
        sortBy: _sortBy,
      ),
    );

    void triggerUpload() {
      showUploadDocumentDialog(
        context,
        ref,
        preselectedCategory: folder.smartCategory,
        preselectedFolderId: folder.folderId,
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go('/home'),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(folder.iconEmoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                folder.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            tooltip: folder.isSmartFolder
                ? 'Edit Icon & Color'
                : 'Edit Folder',
            onPressed: () => showCreateOrEditFolderSheet(
              context,
              ref,
              existingFolder: folder,
            ),
          ),
          if (!folder.isSmartFolder)
            IconButton(
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 21,
                color: isDark ? AppColors.darkError : AppColors.lightError,
              ),
              tooltip: 'Delete Folder',
              onPressed: () => confirmAndDeleteFolder(
                context,
                ref,
                folder,
                onDeleted: () {
                  if (context.mounted) context.go('/home');
                },
              ),
            ),
          IconButton(
            icon: Icon(
              _showSearch ? Icons.search_off_rounded : Icons.search_rounded,
              size: 21,
            ),
            tooltip: 'Search in Folder',
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) _searchQuery = '';
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline_rounded, size: 22),
            tooltip: 'Upload to Folder',
            onPressed: triggerUpload,
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: triggerUpload,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Upload'),
      ),
      body: Column(
        children: [
          // Folder Metadata & Sort Header
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.standard,
              AppSpacing.compact,
              AppSpacing.standard,
              AppSpacing.compact,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${filteredDocs.length} document${filteredDocs.length == 1 ? '' : 's'} · Updated ${_formatUpdated(folder.updatedAt)}',
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<DocumentSortOption>(
                  initialValue: _sortBy,
                  onSelected: (val) => setState(() => _sortBy = val),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sort_rounded,
                          size: 16,
                          color: theme.colorScheme.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _sortLabel(_sortBy),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: DocumentSortOption.dateDesc,
                      child: Text('Newest First'),
                    ),
                    PopupMenuItem(
                      value: DocumentSortOption.dateAsc,
                      child: Text('Oldest First'),
                    ),
                    PopupMenuItem(
                      value: DocumentSortOption.nameAsc,
                      child: Text('Name (A - Z)'),
                    ),
                    PopupMenuItem(
                      value: DocumentSortOption.sizeDesc,
                      child: Text('Size (Largest First)'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.standard,
                0,
                AppSpacing.standard,
                AppSpacing.compact,
              ),
              child: TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search inside ${folder.name}...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => setState(() => _searchQuery = ''),
                        )
                      : null,
                ),
                onChanged: (val) => setState(() => _searchQuery = val),
              ),
            ),

          Expanded(
            child: docsState.isUploading
                ? const Center(child: CircularProgressIndicator())
                : filteredDocs.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.large),
                      child: VaultSurface(
                        padding: const EdgeInsets.all(AppSpacing.large),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              folder.iconEmoji,
                              style: const TextStyle(fontSize: 40),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No documents in ${folder.name}',
                              style: theme.textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Upload a file directly into this folder or move existing documents here.',
                              style: theme.textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.standard),
                            ElevatedButton.icon(
                              onPressed: triggerUpload,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Upload Document'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.standard,
                      0,
                      AppSpacing.standard,
                      90,
                    ),
                    children: [
                      VaultSurface(
                        child: Column(
                          children: [
                            for (int i = 0; i < filteredDocs.length; i++) ...[
                              if (i > 0) const VaultHairlineDivider(indent: 68),
                              _FolderDocTile(
                                doc: filteredDocs[i],
                                isDark: isDark,
                                currentUserUid: currentUserUid,
                                onOpen: () => context.go(
                                  '/documents/${filteredDocs[i].documentId}',
                                ),
                                onMove: () => showMoveToFolderSheet(
                                  context,
                                  ref,
                                  filteredDocs[i],
                                ),
                                onShare: () => showManageDocumentAccessSheet(
                                  context: context,
                                  ref: ref,
                                  document: filteredDocs[i],
                                ),
                                onDelete: () =>
                                    _confirmAndDeleteDoc(filteredDocs[i]),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  String _sortLabel(DocumentSortOption option) {
    switch (option) {
      case DocumentSortOption.dateDesc:
        return 'Date';
      case DocumentSortOption.dateAsc:
        return 'Oldest';
      case DocumentSortOption.nameAsc:
        return 'Name A-Z';
      case DocumentSortOption.nameDesc:
        return 'Name Z-A';
      case DocumentSortOption.sizeDesc:
        return 'Size';
    }
  }
}

class _FolderDocTile extends ConsumerWidget {
  final DocumentRecord doc;
  final bool isDark;
  final String? currentUserUid;
  final VoidCallback onOpen;
  final VoidCallback onMove;
  final VoidCallback onShare;
  final VoidCallback onDelete;

  const _FolderDocTile({
    required this.doc,
    required this.isDark,
    required this.currentUserUid,
    required this.onOpen,
    required this.onMove,
    required this.onShare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isPdf = doc.mimeType == 'application/pdf';
    final isShared = currentUserUid != null && doc.ownerUid != currentUserUid;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceVariant
              : AppColors.lightSurfaceVariant,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
          size: 20,
          color: isPdf
              ? (isDark ? AppColors.darkError : AppColors.lightError)
              : theme.colorScheme.secondary,
        ),
      ),
      title: Text(
        doc.decryptedName ?? 'Encrypted Document',
        style: theme.textTheme.titleSmall?.copyWith(fontSize: 14.5),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${doc.category} · ${(doc.originalSizeBytes / 1024).toStringAsFixed(1)} KB · v${doc.versionCount}',
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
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
              size: 20,
            ),
            onPressed: () => ref
                .read(documentsControllerProvider.notifier)
                .toggleFavorite(doc.documentId),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz_rounded, size: 20),
            onSelected: (value) {
              if (value == 'open') {
                onOpen();
              } else if (value == 'move') {
                onMove();
              } else if (value == 'share') {
                onShare();
              } else if (value == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'open', child: Text('Open')),
              const PopupMenuItem(value: 'move', child: Text('Move to Folder')),
              if (!isShared)
                const PopupMenuItem(
                  value: 'share',
                  child: Text('Manage Access'),
                ),
              if (!isShared)
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
      onTap: onOpen,
      onLongPress: onMove,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../../documents/domain/entities/document_record.dart';
import '../../documents/presentation/controllers/documents_controller.dart';
import '../../documents/presentation/widgets/upload_document_dialog.dart';
import '../../folders/presentation/controllers/folder_controller.dart';
import '../../folders/presentation/widgets/create_folder_dialog.dart';
import '../../folders/presentation/widgets/folder_grid.dart';
import '../../sync/presentation/controllers/sync_controller.dart';

/// Home Dashboard with clean architectural surfaces, restrained typography, and zero card clutter.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final syncState = ref.watch(syncControllerProvider);
    final docsState = ref.watch(documentsControllerProvider);
    ref.watch(folderControllerProvider);

    final totalBytes = docsState.documents.fold<int>(
      0,
      (sum, d) => sum + d.encryptedSizeBytes,
    );
    final usedMB = totalBytes / (1024 * 1024);
    final storageFraction = (totalBytes / (2 * 1024 * 1024 * 1024)).clamp(
      0.01,
      1.0,
    );
    final usedPercentage = ((totalBytes / (2 * 1024 * 1024 * 1024)) * 100)
        .toStringAsFixed(0);
    final recentDocs = docsState.documents.take(4).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_rounded, size: 22),
            tooltip: 'Activity & Audit Log',
            onPressed: () => context.go('/activity'),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded, size: 21),
            tooltip: 'Settings & Security',
            onPressed: () => context.go('/settings'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(syncControllerProvider.notifier).syncNow();
          await ref.read(documentsControllerProvider.notifier).loadDocuments();
          await ref.read(folderControllerProvider.notifier).loadFolders();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.standard,
            AppSpacing.compact,
            AppSpacing.standard,
            AppSpacing.large,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quiet Sync Status Strip
              VaultSurface(
                borderRadius: AppRadius.inputBorderRadius,
                child: InkWell(
                  onTap: () async {
                    await ref.read(syncControllerProvider.notifier).syncNow();
                    await ref
                        .read(documentsControllerProvider.notifier)
                        .loadDocuments();
                  },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      _SyncStatusDot(
                        color: _getSyncToneColor(syncState.status, isDark),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _getSyncMessage(syncState),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (syncState.isSyncing)
                        const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      else
                        Icon(
                          Icons.refresh_rounded,
                          size: 17,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.standard),

            // Architectural Vault Overview Card
            VaultSurface(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Encrypted Storage',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      VaultPillBadge(
                        label: '$usedPercentage% Used',
                        color: theme.colorScheme.secondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${usedMB.toStringAsFixed(1)} MB of 2.0 GB used',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${docsState.documents.length} file(s)',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: storageFraction,
                      minHeight: 5,
                      backgroundColor: isDark
                          ? AppColors.darkSurfaceVariant
                          : AppColors.lightSurfaceVariant,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        theme.colorScheme.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const VaultHairlineDivider(),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'AES-256-GCM encrypted locally before cloud sync',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.small),

            // Clean Primary Action Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Upload Document'),
                onPressed: () => showUploadDocumentDialog(context, ref),
              ),
            ),
            const SizedBox(height: AppSpacing.large),

            // My Folders (Smart + Custom Folder Grid)
            VaultSectionLabel(
              'MY FOLDERS',
              trailing: InkWell(
                onTap: () => showCreateOrEditFolderSheet(context, ref),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'New',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const FolderGrid(),
            const SizedBox(height: AppSpacing.large),

            // Recent Documents Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Documents',
                  style: theme.textTheme.titleLarge,
                ),
                if (docsState.documents.isNotEmpty)
                  TextButton(
                    onPressed: () => context.go('/documents'),
                    child: const Text('See All'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.compact),

            if (recentDocs.isEmpty)
              VaultSurface(
                padding: const EdgeInsets.all(AppSpacing.large),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceVariant
                            : AppColors.lightSurfaceVariant,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.folder_open_rounded,
                        size: 24,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your vault is ready',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add documents to encrypt and sync them across your devices.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.standard),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add First Document'),
                      onPressed: () => showUploadDocumentDialog(context, ref),
                    ),
                  ],
                ),
              )
            else
              VaultSurface(
                child: Column(
                  children: [
                    for (int i = 0; i < recentDocs.length; i++) ...[
                      if (i > 0) const VaultHairlineDivider(indent: 64),
                      _RecentDocumentRow(
                        doc: recentDocs[i],
                        isDark: isDark,
                        onDelete: () =>
                            _confirmAndDelete(context, ref, recentDocs[i]),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
      ),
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

  Color _getSyncToneColor(SyncStatus status, bool isDark) {
    switch (status) {
      case SyncStatus.conflictNeedsAttention:
      case SyncStatus.syncFailed:
        return isDark ? AppColors.darkError : AppColors.lightError;
      case SyncStatus.waitingForConnection:
        return isDark ? AppColors.darkWarning : AppColors.lightWarning;
      case SyncStatus.syncing:
      case SyncStatus.uploadPending:
      case SyncStatus.downloadPending:
        return isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
      case SyncStatus.upToDate:
        return isDark ? AppColors.darkSuccess : AppColors.lightSuccess;
    }
  }

  String _getSyncMessage(SyncState state) {
    switch (state.status) {
      case SyncStatus.conflictNeedsAttention:
        return '${state.conflicts.length} conflict(s) need attention.';
      case SyncStatus.syncFailed:
        return 'Sync failed. Tap to retry.';
      case SyncStatus.waitingForConnection:
        return 'Offline. Waiting for network connection...';
      case SyncStatus.syncing:
        return 'Syncing encrypted documents...';
      case SyncStatus.uploadPending:
        return '${state.pendingUploadCount} item(s) pending sync.';
      case SyncStatus.downloadPending:
        return 'New remote versions available.';
      case SyncStatus.upToDate:
        return 'This device is up to date.';
    }
  }
}

class _SyncStatusDot extends StatelessWidget {
  final Color color;

  const _SyncStatusDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _RecentDocumentRow extends StatelessWidget {
  final DocumentRecord doc;
  final bool isDark;
  final VoidCallback onDelete;

  const _RecentDocumentRow({
    required this.doc,
    required this.isDark,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sizeKb = (doc.originalSizeBytes / 1024).toStringAsFixed(1);
    final isPdf =
        doc.decryptedName?.toLowerCase().endsWith('.pdf') == true ||
        doc.mimeType == 'application/pdf';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceVariant
              : AppColors.lightSurfaceVariant,
          borderRadius: AppRadius.smallBorderRadius,
        ),
        child: Icon(
          isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
          color: isPdf ? const Color(0xFFDC2626) : theme.colorScheme.secondary,
          size: 20,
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
      subtitle: Text(
        '${doc.category} • $sizeKb KB',
        style: theme.textTheme.bodySmall?.copyWith(
          fontSize: 12,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_horiz_rounded, size: 19),
        tooltip: 'Document actions',
        onSelected: (value) {
          if (value == 'open') {
            context.push('/documents/${doc.documentId}');
          } else if (value == 'delete') {
            onDelete();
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
                Text('Delete', style: TextStyle(color: AppColors.lightError)),
              ],
            ),
          ),
        ],
      ),
      onTap: () => context.push('/documents/${doc.documentId}'),
    );
  }
}

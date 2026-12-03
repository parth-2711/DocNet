import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/storage/local_vault_storage_service.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../documents/domain/entities/document_record.dart';
import '../../../documents/domain/services/document_search_engine.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../../data/repositories/persistent_folder_repository.dart';
import '../../domain/entities/folder_record.dart';
import '../../domain/repositories/folder_repository.dart';

class FolderState {
  final List<FolderRecord> folders;
  final bool isLoading;
  final String? errorMessage;

  const FolderState({
    this.folders = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  FolderState copyWith({
    List<FolderRecord>? folders,
    bool? isLoading,
    String? errorMessage,
  }) {
    return FolderState(
      folders: folders ?? this.folders,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

final folderRepositoryProvider = Provider<FolderRepository>((ref) {
  final storageService = ref.watch(localVaultStorageServiceProvider);
  return PersistentFolderRepository(storageService);
});

final folderControllerProvider =
    StateNotifierProvider<FolderController, FolderState>((ref) {
      final repo = ref.watch(folderRepositoryProvider);
      final authState = ref.watch(authControllerProvider);
      final uid = authState.userProfile?.uid ?? 'guest-uid';

      final controller = FolderController(
        folderRepo: repo,
        currentUserUid: uid,
      );

      // Keep smart auto-folders in sync with the user's document categories.
      ref.listen<DocumentsState>(documentsControllerProvider, (prev, next) {
        if (!next.isLoading) {
          controller.syncSmartFoldersFromDocuments(next.rawDocuments);
        }
      }, fireImmediately: true);

      return controller;
    });

/// Default preset styling for smart category folders.
class FolderPresets {
  FolderPresets._();

  static const List<String> emojis = [
    '📁',
    '🪪',
    '💼',
    '🎓',
    '💰',
    '🏥',
    '🏠',
    '🏆',
    '🛡️',
    '🧾',
    '✈️',
    '⭐',
  ];

  static const List<String> colorHexPalette = [
    '#2563EB', // Cobalt Blue
    '#4F46E5', // Indigo
    '#15803D', // Emerald Green
    '#D97706', // Warm Amber
    '#DC2626', // Crimson Red
    '#7C3AED', // Violet
    '#0D9488', // Teal
  ];

  static ({String emoji, String colorHex}) defaultsForCategory(
    String category,
  ) {
    switch (category.toLowerCase()) {
      case 'identity':
        return (emoji: '🪪', colorHex: '#2563EB');
      case 'work':
      case 'employment':
        return (emoji: '💼', colorHex: '#0284C7');
      case 'education':
        return (emoji: '🎓', colorHex: '#15803D');
      case 'financial':
      case 'finance':
        return (emoji: '💰', colorHex: '#D97706');
      case 'medical':
      case 'health':
        return (emoji: '🏥', colorHex: '#DC2626');
      case 'certificates':
        return (emoji: '🏆', colorHex: '#7C3AED');
      case 'property':
        return (emoji: '🏠', colorHex: '#0D9488');
      case 'insurance':
        return (emoji: '🛡️', colorHex: '#4F46E5');
      case 'shared':
        return (emoji: '👥', colorHex: '#2563EB');
      default:
        return (emoji: '📁', colorHex: '#64748B');
    }
  }
}

class FolderController extends StateNotifier<FolderState> {
  final FolderRepository folderRepo;
  final String currentUserUid;
  final Uuid uuid;
  bool _initialLoadDone = false;

  FolderController({
    required this.folderRepo,
    required this.currentUserUid,
    this.uuid = const Uuid(),
  }) : super(const FolderState()) {
    loadFolders();
  }

  /// Counts how many active documents belong to [folder].
  static int countDocsInFolder(
    FolderRecord folder,
    List<DocumentRecord> documents,
  ) {
    return documents
        .where(
          (doc) =>
              !doc.isDeleted &&
              DocumentSearchEngine.matchesFolder(
                doc: doc,
                folderId: folder.folderId,
                smartCategory: folder.isSmartFolder
                    ? folder.smartCategory
                    : null,
              ),
        )
        .length;
  }

  Future<void> loadFolders() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final folders = await folderRepo.getFolders(ownerUid: currentUserUid);
      _initialLoadDone = true;
      state = state.copyWith(
        folders: folders,
        isLoading: false,
        errorMessage: folderRepo.lastCloudError,
      );
    } catch (e) {
      _initialLoadDone = true;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  /// Auto-creates smart folders for unique categories present in [documents].
  Future<void> syncSmartFoldersFromDocuments(
    List<DocumentRecord> documents,
  ) async {
    if (currentUserUid.isEmpty) return;
    if (!_initialLoadDone) {
      await loadFolders();
    }

    final categories = documents
        .where((d) => !d.isDeleted && d.category.trim().isNotEmpty)
        .map((d) => d.category.trim())
        .toSet();

    if (categories.isEmpty) return;

    final existingSmartCategories = state.folders
        .where((f) => f.isSmartFolder && f.smartCategory != null)
        .map((f) => f.smartCategory!.toLowerCase())
        .toSet();

    var createdAny = false;
    var nextOrder = state.folders.length;

    for (final category in categories) {
      if (existingSmartCategories.contains(category.toLowerCase())) continue;

      final preset = FolderPresets.defaultsForCategory(category);
      final now = DateTime.now().toUtc();
      final deterministicId =
          'smart_${currentUserUid}_${category.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}';

      final smartFolder = FolderRecord(
        folderId: deterministicId,
        ownerUid: currentUserUid,
        name: category,
        iconEmoji: preset.emoji,
        colorHex: preset.colorHex,
        isSmartFolder: true,
        smartCategory: category,
        sortOrder: nextOrder++,
        createdAt: now,
        updatedAt: now,
      );

      await folderRepo.saveFolder(smartFolder);
      existingSmartCategories.add(category.toLowerCase());
      createdAny = true;
    }

    if (createdAny) {
      await loadFolders();
    }
  }

  Future<FolderRecord> createFolder({
    required String name,
    String iconEmoji = '📁',
    String colorHex = '#2563EB',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Folder name cannot be empty.');
    }

    final now = DateTime.now().toUtc();
    final folder = FolderRecord(
      folderId: uuid.v4(),
      ownerUid: currentUserUid,
      name: trimmed,
      iconEmoji: iconEmoji,
      colorHex: colorHex,
      isSmartFolder: false,
      smartCategory: null,
      sortOrder: state.folders.length,
      createdAt: now,
      updatedAt: now,
    );

    await folderRepo.saveFolder(folder);
    final updated = [...state.folders, folder];
    state = state.copyWith(folders: updated, errorMessage: folderRepo.lastCloudError);
    return folder;
  }

  Future<void> updateFolder(FolderRecord updatedFolder) async {
    final saved = updatedFolder.copyWith(updatedAt: DateTime.now().toUtc());
    await folderRepo.saveFolder(saved);
    final updated = state.folders
        .map((f) => f.folderId == saved.folderId ? saved : f)
        .toList();
    state = state.copyWith(folders: updated, errorMessage: folderRepo.lastCloudError);
  }

  Future<void> deleteFolder(
    String folderId, {
    List<DocumentRecord>? documents,
  }) async {
    if (documents != null) {
      final target =
          state.folders.where((f) => f.folderId == folderId).firstOrNull;
      if (target != null && countDocsInFolder(target, documents) > 0) {
        throw StateError(
          'Folder "${target.name}" is not empty. Empty it or move documents first.',
        );
      }
    }
    await folderRepo.deleteFolder(folderId);
    final updated = state.folders
        .where((f) => f.folderId != folderId)
        .toList();
    state = state.copyWith(folders: updated, errorMessage: folderRepo.lastCloudError);
  }
}

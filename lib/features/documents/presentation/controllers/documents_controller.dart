import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/native.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../activity/domain/entities/activity_event.dart';
import '../../../activity/domain/repositories/activity_repository.dart';
import '../../../activity/presentation/controllers/activity_controller.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../family/presentation/controllers/family_controller.dart';
import '../../../security/data/crypto/cryptography_crypto_service.dart';
import '../../../security/domain/services/crypto_service.dart';
import '../../../sync/data/database/app_database.dart';
import '../../../sync/data/repositories/drift_sync_queue_repository.dart';
import '../../../sync/domain/entities/sync_operation.dart';
import '../../../sync/domain/repositories/sync_queue_repository.dart';
import 'package:docnet/core/storage/local_vault_storage_service.dart';
import '../../data/repositories/persistent_document_repository.dart';
import '../../data/repositories/persistent_storage_repository.dart';
import '../../domain/entities/document_record.dart';
import '../../domain/repositories/document_repository.dart';
import '../../domain/repositories/storage_repository.dart';
import '../../domain/services/document_search_engine.dart';
import '../../domain/usecases/download_and_decrypt_usecase.dart';
import '../../domain/usecases/upload_document_usecase.dart';

class DocumentsState {
  final List<DocumentRecord> rawDocuments;
  final DocumentFilter filter;
  final bool isLoading;
  final bool isUploading;
  final String? errorMessage;

  const DocumentsState({
    List<DocumentRecord> rawDocuments = const [],
    List<DocumentRecord>? documents,
    this.filter = const DocumentFilter(),
    this.isLoading = false,
    this.isUploading = false,
    this.errorMessage,
  }) : rawDocuments = documents ?? rawDocuments;

  List<DocumentRecord> get documents {
    final sharedIds = rawDocuments
        .where((d) => filter.ownerUid != null && d.ownerUid != filter.ownerUid)
        .map((d) => d.documentId)
        .toSet();
    final effectiveFilter = sharedIds.isEmpty
        ? filter
        : filter.copyWith(
            sharedDocumentIds: {...filter.sharedDocumentIds, ...sharedIds},
          );
    return DocumentSearchEngine.applyFilter(
      documents: rawDocuments,
      filter: effectiveFilter,
    );
  }

  String get selectedCategory => filter.category;

  DocumentsState copyWith({
    List<DocumentRecord>? rawDocuments,
    List<DocumentRecord>? documents,
    DocumentFilter? filter,
    bool? isLoading,
    bool? isUploading,
    String? errorMessage,
  }) {
    return DocumentsState(
      rawDocuments: documents ?? rawDocuments ?? this.rawDocuments,
      filter: filter ?? this.filter,
      isLoading: isLoading ?? this.isLoading,
      isUploading: isUploading ?? this.isUploading,
      errorMessage: errorMessage,
    );
  }
}

final cryptoServiceProvider = Provider<CryptoService>((ref) {
  return CryptographyCryptoService();
});

final documentRepositoryProvider = Provider<DocumentRepository>((ref) {
  final storageService = ref.watch(localVaultStorageServiceProvider);
  return PersistentDocumentRepository(storageService);
});

final storageRepositoryProvider = Provider<StorageRepository>((ref) {
  final storageService = ref.watch(localVaultStorageServiceProvider);
  return PersistentStorageRepository(storageService);
});

// Provides the sync queue repository using an in-memory Drift database
final syncQueueRepositoryProvider = Provider<SyncQueueRepository>((ref) {
  final db = AppDatabase(NativeDatabase.memory());
  ref.onDispose(() => db.close());
  return DriftSyncQueueRepository(db);
});

final uploadDocumentUseCaseProvider = Provider<UploadDocumentUseCase>((ref) {
  final cryptoService = ref.watch(cryptoServiceProvider);
  final docRepo = ref.watch(documentRepositoryProvider);
  final syncRepo = ref.watch(syncQueueRepositoryProvider);
  final storageRepo = ref.watch(storageRepositoryProvider);
  final activityRepo = ref.watch(activityRepositoryProvider);

  return UploadDocumentUseCase(
    cryptoService: cryptoService,
    documentRepository: docRepo,
    syncQueueRepository: syncRepo,
    storageRepository: storageRepo,
    activityRepository: activityRepo,
  );
});

final downloadAndDecryptUseCaseProvider = Provider<DownloadAndDecryptUseCase>((
  ref,
) {
  final cryptoService = ref.watch(cryptoServiceProvider);
  final docRepo = ref.watch(documentRepositoryProvider);
  final storageRepo = ref.watch(storageRepositoryProvider);
  final familyRepo = ref.watch(familyRepositoryProvider);

  return DownloadAndDecryptUseCase(
    cryptoService: cryptoService,
    documentRepository: docRepo,
    storageRepository: storageRepo,
    familyRepository: familyRepo,
  );
});

final documentsControllerProvider =
    StateNotifierProvider<DocumentsController, DocumentsState>((ref) {
      final docRepo = ref.watch(documentRepositoryProvider);
      final uploadUseCase = ref.watch(uploadDocumentUseCaseProvider);
      final authState = ref.watch(authControllerProvider);
      final activityRepo = ref.watch(activityRepositoryProvider);
      final syncRepo = ref.watch(syncQueueRepositoryProvider);

      return DocumentsController(
        docRepo: docRepo,
        uploadUseCase: uploadUseCase,
        currentUserUid: authState.userProfile?.uid ?? 'guest-uid',
        currentUserEmail: authState.userProfile?.email,
        activityRepo: activityRepo,
        syncRepo: syncRepo,
      );
    });

class DocumentsController extends StateNotifier<DocumentsState> {
  final DocumentRepository docRepo;
  final UploadDocumentUseCase uploadUseCase;
  final String currentUserUid;
  final String? currentUserEmail;
  final ActivityRepository? activityRepo;
  final SyncQueueRepository? syncRepo;
  final List<StreamSubscription<dynamic>> _cloudSubs = [];
  Timer? _syncDebounce;

  static bool get _isTestEnvironment =>
      Platform.environment.containsKey('FLUTTER_TEST') ||
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  DocumentsController({
    required this.docRepo,
    required this.uploadUseCase,
    required this.currentUserUid,
    this.currentUserEmail,
    this.activityRepo,
    this.syncRepo,
  }) : super(DocumentsState(filter: DocumentFilter(ownerUid: currentUserUid))) {
    loadDocuments();
    _attachCloudListeners();
  }

  void _attachCloudListeners() {
    if (_isTestEnvironment ||
        Firebase.apps.isEmpty ||
        currentUserUid == 'guest-uid' ||
        currentUserUid.isEmpty) {
      return;
    }

    final firestore = FirebaseFirestore.instance;
    final normalizedEmail = currentUserEmail?.trim().toLowerCase() ?? '';

    void scheduleReload() {
      _syncDebounce?.cancel();
      _syncDebounce = Timer(const Duration(milliseconds: 250), () {
        if (mounted) {
          loadDocuments();
        }
      });
    }

    bool skippedInitialUidEnv = false;
    _cloudSubs.add(
      firestore
          .collection('key_envelopes')
          .where('recipientId', isEqualTo: currentUserUid)
          .snapshots()
          .listen((_) {
            if (!skippedInitialUidEnv) {
              skippedInitialUidEnv = true;
              return;
            }
            scheduleReload();
          }, onError: (_) {}),
    );

    if (normalizedEmail.isNotEmpty) {
      bool skippedInitialEmailEnv = false;
      _cloudSubs.add(
        firestore
            .collection('key_envelopes')
            .where('recipientEmail', isEqualTo: normalizedEmail)
            .snapshots()
            .listen((_) {
              if (!skippedInitialEmailEnv) {
                skippedInitialEmailEnv = true;
                return;
              }
              scheduleReload();
            }, onError: (_) {}),
      );
    }

    bool skippedInitialPerm = false;
    _cloudSubs.add(
      firestore
          .collection('document_permissions')
          .where('granteeId', isEqualTo: currentUserUid)
          .snapshots()
          .listen((_) {
            if (!skippedInitialPerm) {
              skippedInitialPerm = true;
              return;
            }
            scheduleReload();
          }, onError: (_) {}),
    );
  }

  @override
  void dispose() {
    _syncDebounce?.cancel();
    for (final sub in _cloudSubs) {
      sub.cancel();
    }
    _cloudSubs.clear();
    super.dispose();
  }

  Future<void> loadDocuments() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final docs = await docRepo.getDocuments(
        ownerUid: currentUserUid,
        ownerEmail: currentUserEmail,
      );
      state = state.copyWith(
        rawDocuments: docs,
        isLoading: false,
        errorMessage: docRepo.lastCloudError,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  void setOwnershipScope(DocumentOwnershipScope scope) {
    state = state.copyWith(
      filter: state.filter.copyWith(
        ownershipScope: scope,
        ownerUid: currentUserUid,
      ),
    );
  }

  Future<void> selectCategory(String category) async {
    state = state.copyWith(
      filter: state.filter.copyWith(category: category, ownerUid: currentUserUid),
    );
  }

  void selectFolder({String? folderId, String? smartCategory}) {
    if (folderId == null) {
      state = state.copyWith(
        filter: state.filter.copyWith(
          clearFolderFilter: true,
          ownerUid: currentUserUid,
        ),
      );
      return;
    }
    state = state.copyWith(
      filter: state.filter.copyWith(
        folderId: folderId,
        folderSmartCategory: smartCategory,
        ownerUid: currentUserUid,
      ),
    );
  }

  Future<void> moveDocumentToFolder({
    required String documentId,
    required String? targetFolderId,
  }) async {
    try {
      final existing = await docRepo.getDocumentById(documentId) ??
          state.rawDocuments
              .where((d) => d.documentId == documentId)
              .firstOrNull;
      if (existing == null) return;

      final updated = existing.copyWith(
        folderId: targetFolderId,
        clearFolderId: targetFolderId == null,
        updatedAt: DateTime.now().toUtc(),
      );
      await docRepo.saveDocument(updated);
      final updatedRaw = state.rawDocuments
          .map((d) => d.documentId == documentId ? updated : d)
          .toList();
      state = state.copyWith(rawDocuments: updatedRaw);
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  Future<void> clearFolderReferences(String deletedFolderId) async {
    final affected = state.rawDocuments
        .where((d) => d.folderId == deletedFolderId)
        .toList();
    if (affected.isEmpty) return;

    for (final doc in affected) {
      final updated = doc.copyWith(
        clearFolderId: true,
        updatedAt: DateTime.now().toUtc(),
      );
      await docRepo.saveDocument(updated);
    }
    await loadDocuments();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(
      filter: state.filter.copyWith(searchQuery: query, ownerUid: currentUserUid),
    );
  }

  void toggleFavoritesOnly() {
    state = state.copyWith(
      filter: state.filter.copyWith(
        favoritesOnly: !state.filter.favoritesOnly,
        ownerUid: currentUserUid,
      ),
    );
  }

  void setSortOption(DocumentSortOption sortBy) {
    state = state.copyWith(
      filter: state.filter.copyWith(sortBy: sortBy, ownerUid: currentUserUid),
    );
  }

  Future<void> toggleFavorite(String documentId) async {
    try {
      await docRepo.toggleFavorite(documentId);
      final updatedRaw = state.rawDocuments.map((doc) {
        if (doc.documentId == documentId) {
          return doc.copyWith(isFavorite: !doc.isFavorite);
        }
        return doc;
      }).toList();
      state = state.copyWith(rawDocuments: updatedRaw);
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  /// Deletes a document either via recoverable soft-delete (DOC-013) or permanent purge (DOC-014).
  /// Immediately updates state so the UI reflects the removal instantaneously.
  Future<void> deleteDocument({
    required String documentId,
    String? ownerUid,
    bool permanently = false,
  }) async {
    try {
      if (permanently) {
        await docRepo.permanentlyDeleteDocument(documentId);
      } else {
        await docRepo.softDeleteDocument(documentId);
      }

      // Immediately filter out from in-memory rawDocuments
      final updatedRaw = state.rawDocuments
          .where((doc) => doc.documentId != documentId)
          .toList();
      state = state.copyWith(rawDocuments: updatedRaw);

      // Log zero-knowledge activity event
      if (activityRepo != null) {
        try {
          await activityRepo!.logEvent(
            ActivityEvent(
              activityId: const Uuid().v4(),
              actorUid: ownerUid ?? currentUserUid,
              targetDocumentId: documentId,
              eventType: ActivityEventType.documentDeleted,
              summary: permanently
                  ? 'Document permanently deleted'
                  : 'Document moved to trash',
              timestamp: DateTime.now().toUtc(),
            ),
          );
        } catch (_) {}
      }

      // Record tombstone in sync queue
      if (syncRepo != null) {
        try {
          final now = DateTime.now().toUtc();
          await syncRepo!.enqueue(
            SyncOperation(
              operationId: const Uuid().v4(),
              userId: ownerUid ?? currentUserUid,
              deviceId: 'device-local-1',
              operationType: SyncOperationType.delete,
              documentId: documentId,
              versionId: 'v-deleted',
              encryptedPayloadReference: '',
              status: SyncOperationStatus.queued,
              idempotencyKey:
                  '${documentId}_delete_${now.millisecondsSinceEpoch}',
              createdAt: now,
              updatedAt: now,
            ),
          );
        } catch (_) {}
      }
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  /// Restores a soft-deleted document back to active status (DOC-013 Undo).
  Future<void> restoreDocument(String documentId) async {
    try {
      final doc = await docRepo.getDocumentById(documentId);
      if (doc != null && doc.isDeleted) {
        final restored = doc.copyWith(isDeleted: false);
        await docRepo.saveDocument(restored);
        await loadDocuments();
      }
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  Future<UploadDocumentResult> uploadDocument({
    required Uint8List fileBytes,
    required String fileName,
    required String category,
    String? folderId,
    String? description,
    List<String>? tags,
  }) async {
    state = state.copyWith(isUploading: true, errorMessage: null);
    try {
      final result = await uploadUseCase.execute(
        fileBytes: fileBytes,
        fileName: fileName,
        category: category,
        ownerUid: currentUserUid,
        folderId: folderId,
        description: description,
        tags: tags,
      );
      state = state.copyWith(isUploading: false);
      await loadDocuments();
      return result;
    } catch (e) {
      state = state.copyWith(isUploading: false, errorMessage: e.toString());
      rethrow;
    }
  }
}

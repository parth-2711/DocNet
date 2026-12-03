import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:docnet/core/logging/app_logger.dart';
import 'package:docnet/core/storage/local_vault_storage_service.dart';
import '../../domain/entities/folder_record.dart';
import '../../domain/repositories/folder_repository.dart';

/// Persistent implementation of [FolderRepository] backed by local JSON storage
/// and Cloud Firestore `folders` collection.
class PersistentFolderRepository implements FolderRepository {
  final LocalVaultStorageService storageService;

  final Map<String, FolderRecord> _folders = {};
  bool _loaded = false;
  String? _lastCloudError;

  PersistentFolderRepository(this.storageService);

  @override
  String? get lastCloudError => _lastCloudError;

  static bool get _isTestEnvironment =>
      Platform.environment.containsKey('FLUTTER_TEST') ||
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool get _canUseFirestore => Firebase.apps.isNotEmpty && !_isTestEnvironment;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  String _formatCloudError(String action, Object e) {
    if (e is FirebaseException) {
      return '$action [${e.code}]: ${e.message ?? e.code}';
    }
    return '$action: $e';
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    try {
      final data = await storageService.readJson('folders');
      if (data is Map<String, dynamic> && data['folders'] is List) {
        for (final item in data['folders']) {
          if (item is Map<String, dynamic>) {
            final folder = FolderRecord.fromFirestoreMap(item);
            _folders[folder.folderId] = folder;
          }
        }
      }
    } catch (_) {
      // Ignore missing initial file
    } finally {
      _loaded = true;
    }
  }

  Future<void> _persistToDisk() async {
    try {
      await storageService.saveJson('folders', {
        'folders': _folders.values.map((f) => f.toFirestoreMap()).toList(),
      });
    } catch (e) {
      AppLogger.warn('PersistentFolderRepository', 'Disk persist error: $e');
    }
  }

  @override
  Future<List<FolderRecord>> getFolders({required String ownerUid}) async {
    await _ensureLoaded();
    _lastCloudError = null;

    if (_canUseFirestore && ownerUid.isNotEmpty && ownerUid != 'guest-uid') {
      try {
        final snapshot = await _firestore
            .collection('folders')
            .where('ownerUid', isEqualTo: ownerUid)
            .get();

        final cloudIds = <String>{};
        for (final doc in snapshot.docs) {
          final folder = FolderRecord.fromFirestoreMap(doc.data());
          cloudIds.add(folder.folderId);
          _folders[folder.folderId] = folder;
        }
        await _persistToDisk();
      } catch (e) {
        _lastCloudError = _formatCloudError('folders read failed', e);
        AppLogger.warn('PersistentFolderRepository', _lastCloudError!);
      }
    }

    final list = _folders.values
        .where((f) => f.ownerUid == ownerUid)
        .toList();
    list.sort((a, b) {
      // Smart folders first, then custom folders, ordered by sortOrder & createdAt
      if (a.isSmartFolder != b.isSmartFolder) {
        return a.isSmartFolder ? -1 : 1;
      }
      final orderCmp = a.sortOrder.compareTo(b.sortOrder);
      if (orderCmp != 0) return orderCmp;
      return a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  @override
  Future<FolderRecord?> getFolderById(String folderId) async {
    await _ensureLoaded();
    if (_folders.containsKey(folderId)) return _folders[folderId];

    if (_canUseFirestore) {
      try {
        final snap = await _firestore.collection('folders').doc(folderId).get();
        if (snap.exists && snap.data() != null) {
          final folder = FolderRecord.fromFirestoreMap(snap.data()!);
          _folders[folder.folderId] = folder;
          await _persistToDisk();
          return folder;
        }
      } catch (e) {
        _lastCloudError = _formatCloudError('folder read failed', e);
      }
    }
    return null;
  }

  @override
  Future<void> saveFolder(FolderRecord folder) async {
    await _ensureLoaded();
    _folders[folder.folderId] = folder;
    await _persistToDisk();

    if (_canUseFirestore &&
        folder.ownerUid.isNotEmpty &&
        folder.ownerUid != 'guest-uid') {
      try {
        await _firestore
            .collection('folders')
            .doc(folder.folderId)
            .set(folder.toFirestoreMap());
      } catch (e) {
        _lastCloudError = _formatCloudError('folder write failed', e);
        AppLogger.warn('PersistentFolderRepository', _lastCloudError!);
      }
    }
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    await _ensureLoaded();
    _folders.remove(folderId);
    await _persistToDisk();

    if (_canUseFirestore) {
      try {
        await _firestore.collection('folders').doc(folderId).delete();
      } catch (e) {
        _lastCloudError = _formatCloudError('folder delete failed', e);
        AppLogger.warn('PersistentFolderRepository', _lastCloudError!);
      }
    }
  }
}

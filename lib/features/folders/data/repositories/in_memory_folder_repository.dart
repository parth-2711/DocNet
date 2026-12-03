import '../../domain/entities/folder_record.dart';
import '../../domain/repositories/folder_repository.dart';

/// In-memory implementation of [FolderRepository] for unit and widget tests.
class InMemoryFolderRepository implements FolderRepository {
  final Map<String, FolderRecord> _folders = {};

  @override
  String? get lastCloudError => null;

  @override
  Future<List<FolderRecord>> getFolders({required String ownerUid}) async {
    final list = _folders.values
        .where((f) => f.ownerUid == ownerUid)
        .toList();
    list.sort((a, b) {
      final orderCmp = a.sortOrder.compareTo(b.sortOrder);
      if (orderCmp != 0) return orderCmp;
      return a.createdAt.compareTo(b.createdAt);
    });
    return list;
  }

  @override
  Future<FolderRecord?> getFolderById(String folderId) async {
    return _folders[folderId];
  }

  @override
  Future<void> saveFolder(FolderRecord folder) async {
    _folders[folder.folderId] = folder;
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    _folders.remove(folderId);
  }
}

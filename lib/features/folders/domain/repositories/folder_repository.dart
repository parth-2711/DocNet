import '../entities/folder_record.dart';

/// Repository contract for managing user and smart folders.
abstract class FolderRepository {
  /// Returns all folders owned by [ownerUid], ordered by sortOrder then createdAt.
  Future<List<FolderRecord>> getFolders({required String ownerUid});

  /// Returns a single folder by [folderId], or null if not found.
  Future<FolderRecord?> getFolderById(String folderId);

  /// Creates or updates a folder record.
  Future<void> saveFolder(FolderRecord folder);

  /// Permanently removes a folder record.
  Future<void> deleteFolder(String folderId);

  /// Last cloud synchronization error message encountered by this repository, if any.
  String? get lastCloudError;
}

import '../entities/document_record.dart';

/// Available sort criteria for vault documents.
enum DocumentSortOption { dateDesc, dateAsc, nameAsc, nameDesc, sizeDesc }

/// Scope for filtering personal vs. shared documents.
enum DocumentOwnershipScope { all, myVault, sharedWithMe }

/// Filter criteria for querying vault documents locally on-device
/// (PRD.md SEARCH-001 through SEARCH-007).
class DocumentFilter {
  final String searchQuery;
  final String category;
  final String? folderId;
  final String? folderSmartCategory;
  final bool favoritesOnly;
  final String? ownerUid;
  final Set<String> sharedDocumentIds;
  final DocumentOwnershipScope ownershipScope;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final DocumentSortOption sortBy;

  const DocumentFilter({
    this.searchQuery = '',
    this.category = 'All',
    this.folderId,
    this.folderSmartCategory,
    this.favoritesOnly = false,
    this.ownerUid,
    this.sharedDocumentIds = const {},
    this.ownershipScope = DocumentOwnershipScope.all,
    this.dateFrom,
    this.dateTo,
    this.sortBy = DocumentSortOption.dateDesc,
  });

  DocumentFilter copyWith({
    String? searchQuery,
    String? category,
    String? folderId,
    String? folderSmartCategory,
    bool clearFolderFilter = false,
    bool? favoritesOnly,
    String? ownerUid,
    Set<String>? sharedDocumentIds,
    DocumentOwnershipScope? ownershipScope,
    DateTime? dateFrom,
    DateTime? dateTo,
    DocumentSortOption? sortBy,
  }) {
    return DocumentFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      category: category ?? this.category,
      folderId: clearFolderFilter ? null : (folderId ?? this.folderId),
      folderSmartCategory: clearFolderFilter
          ? null
          : (folderSmartCategory ?? this.folderSmartCategory),
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      ownerUid: ownerUid ?? this.ownerUid,
      sharedDocumentIds: sharedDocumentIds ?? this.sharedDocumentIds,
      ownershipScope: ownershipScope ?? this.ownershipScope,
      dateFrom: dateFrom ?? this.dateFrom,
      dateTo: dateTo ?? this.dateTo,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

/// Zero-knowledge local search and filter engine (PRD.md SEARCH-001, SEARCH-007).
///
/// Executes multi-criteria filtering completely on-device against decrypted in-memory
/// metadata, ensuring no sensitive queries or plaintext names leak to cloud search indexes.
class DocumentSearchEngine {
  const DocumentSearchEngine._();

  /// Returns whether [doc] belongs to a folder identified by [folderId]
  /// (and optional [smartCategory] for smart auto-folders).
  static bool matchesFolder({
    required DocumentRecord doc,
    required String folderId,
    String? smartCategory,
  }) {
    if (doc.folderId == folderId) return true;
    if (smartCategory != null &&
        (doc.folderId == null || doc.folderId!.isEmpty) &&
        doc.category.toLowerCase() == smartCategory.toLowerCase()) {
      return true;
    }
    return false;
  }

  static List<DocumentRecord> applyFilter({
    required List<DocumentRecord> documents,
    required DocumentFilter filter,
  }) {
    var result = documents.where((doc) {
      // 1. Exclude soft-deleted documents
      if (doc.isDeleted) return false;

      // 2. Category filter (SEARCH-002)
      if (filter.category != 'All' &&
          doc.category.toLowerCase() != filter.category.toLowerCase()) {
        return false;
      }

      // 2b. Folder filter
      if (filter.folderId != null &&
          !matchesFolder(
            doc: doc,
            folderId: filter.folderId!,
            smartCategory: filter.folderSmartCategory,
          )) {
        return false;
      }

      // 3. Favorites filter (SEARCH-005)
      if (filter.favoritesOnly && !doc.isFavorite) {
        return false;
      }

      // 4. Strict owner / explicit share isolation filter (SEARCH-003)
      if (filter.ownerUid != null && filter.ownerUid!.isNotEmpty) {
        final isOwner = doc.ownerUid == filter.ownerUid;
        final isExplicitlyShared = filter.sharedDocumentIds.contains(
          doc.documentId,
        );
        switch (filter.ownershipScope) {
          case DocumentOwnershipScope.myVault:
            if (!isOwner) return false;
            break;
          case DocumentOwnershipScope.sharedWithMe:
            if (isOwner || !isExplicitlyShared) return false;
            break;
          case DocumentOwnershipScope.all:
            if (!isOwner && !isExplicitlyShared) return false;
            break;
        }
      }

      // 5. Date filter (SEARCH-004)
      if (filter.dateFrom != null && doc.updatedAt.isBefore(filter.dateFrom!)) {
        return false;
      }
      if (filter.dateTo != null && doc.updatedAt.isAfter(filter.dateTo!)) {
        return false;
      }

      // 6. Text query search (SEARCH-001: decrypted names, descriptions, tags, and category)
      final query = filter.searchQuery.trim().toLowerCase();
      if (query.isNotEmpty) {
        final nameMatch =
            doc.decryptedName?.toLowerCase().contains(query) ?? false;
        final descMatch =
            doc.decryptedDescription?.toLowerCase().contains(query) ?? false;
        final catMatch = doc.category.toLowerCase().contains(query);
        final tagMatch = doc.decryptedTags.any(
          (t) => t.toLowerCase().contains(query),
        );

        if (!nameMatch && !descMatch && !catMatch && !tagMatch) {
          return false;
        }
      }

      return true;
    }).toList();

    // 7. Sort documents according to selected option
    switch (filter.sortBy) {
      case DocumentSortOption.dateDesc:
        result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        break;
      case DocumentSortOption.dateAsc:
        result.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
        break;
      case DocumentSortOption.nameAsc:
        result.sort((a, b) {
          final nameA = a.decryptedName ?? a.documentId;
          final nameB = b.decryptedName ?? b.documentId;
          return nameA.toLowerCase().compareTo(nameB.toLowerCase());
        });
        break;
      case DocumentSortOption.nameDesc:
        result.sort((a, b) {
          final nameA = a.decryptedName ?? a.documentId;
          final nameB = b.decryptedName ?? b.documentId;
          return nameB.toLowerCase().compareTo(nameA.toLowerCase());
        });
        break;
      case DocumentSortOption.sizeDesc:
        result.sort(
          (a, b) => b.originalSizeBytes.compareTo(a.originalSizeBytes),
        );
        break;
    }

    return result;
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Represents a user-created or smart auto-generated folder in DocNet.
class FolderRecord {
  final String folderId;
  final String ownerUid;
  final String name;
  final String iconEmoji;
  final String colorHex;
  final bool isSmartFolder;
  final String? smartCategory;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FolderRecord({
    required this.folderId,
    required this.ownerUid,
    required this.name,
    this.iconEmoji = '📁',
    this.colorHex = '#2563EB',
    this.isSmartFolder = false,
    this.smartCategory,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Parses [colorHex] into a Material [Color], falling back to Cobalt blue.
  Color get accentColor {
    final cleaned = colorHex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (cleaned.length == 8) {
      final parsed = int.tryParse(cleaned, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return const Color(0xFF2563EB);
  }

  Map<String, dynamic> toFirestoreMap() {
    return {
      'folderId': folderId,
      'ownerUid': ownerUid,
      'name': name,
      'iconEmoji': iconEmoji,
      'colorHex': colorHex,
      'isSmartFolder': isSmartFolder,
      'smartCategory': smartCategory,
      'sortOrder': sortOrder,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toUtc() ?? DateTime.now().toUtc();
    }
    return DateTime.now().toUtc();
  }

  factory FolderRecord.fromFirestoreMap(Map<String, dynamic> map) {
    return FolderRecord(
      folderId: map['folderId'] as String,
      ownerUid: map['ownerUid'] as String,
      name: map['name'] as String,
      iconEmoji: (map['iconEmoji'] as String?)?.isNotEmpty == true
          ? map['iconEmoji'] as String
          : '📁',
      colorHex: (map['colorHex'] as String?)?.isNotEmpty == true
          ? map['colorHex'] as String
          : '#2563EB',
      isSmartFolder: map['isSmartFolder'] as bool? ?? false,
      smartCategory: map['smartCategory'] as String?,
      sortOrder: map['sortOrder'] as int? ?? 0,
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  FolderRecord copyWith({
    String? name,
    String? iconEmoji,
    String? colorHex,
    bool? isSmartFolder,
    String? smartCategory,
    int? sortOrder,
    DateTime? updatedAt,
  }) {
    return FolderRecord(
      folderId: folderId,
      ownerUid: ownerUid,
      name: name ?? this.name,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      colorHex: colorHex ?? this.colorHex,
      isSmartFolder: isSmartFolder ?? this.isSmartFolder,
      smartCategory: smartCategory ?? this.smartCategory,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }
}

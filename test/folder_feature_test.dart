import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:docnet/features/documents/domain/entities/document_record.dart';
import 'package:docnet/features/documents/domain/services/document_search_engine.dart';
import 'package:docnet/features/folders/data/repositories/in_memory_folder_repository.dart';
import 'package:docnet/features/folders/domain/entities/folder_record.dart';
import 'package:docnet/features/folders/presentation/controllers/folder_controller.dart';
import 'package:docnet/features/folders/presentation/widgets/folder_card.dart';
import 'package:docnet/features/security/domain/entities/encrypted_metadata.dart';

DocumentRecord _makeDoc({
  required String id,
  required String category,
  String? folderId,
  String name = 'Doc.pdf',
}) {
  final now = DateTime.utc(2026, 11, 29);
  return DocumentRecord(
    documentId: id,
    ownerUid: 'user-1',
    currentVersionId: 'v1',
    category: category,
    folderId: folderId,
    encryptedMetadata: EncryptedMetadata(
      nonce: Uint8List.fromList([4, 5, 6]),
      cipherText: Uint8List.fromList([1, 2, 3]),
      macTag: Uint8List.fromList([7, 8, 9]),
    ),
    mimeType: 'application/pdf',
    originalSizeBytes: 1024,
    encryptedSizeBytes: 1056,
    createdAt: now,
    updatedAt: now,
    decryptedName: name,
  );
}

void main() {
  group('FolderRecord & Search Engine Tests', () {
    test('FolderRecord serializes and deserializes cleanly', () {
      final now = DateTime.utc(2026, 11, 29, 10, 0);
      final folder = FolderRecord(
        folderId: 'f-1',
        ownerUid: 'user-1',
        name: 'Tax 2026',
        iconEmoji: '💰',
        colorHex: '#D97706',
        isSmartFolder: false,
        sortOrder: 2,
        createdAt: now,
        updatedAt: now,
      );

      final roundTrip = FolderRecord.fromFirestoreMap(folder.toFirestoreMap());
      expect(roundTrip.folderId, 'f-1');
      expect(roundTrip.name, 'Tax 2026');
      expect(roundTrip.iconEmoji, '💰');
      expect(roundTrip.colorHex, '#D97706');
      expect(roundTrip.accentColor, const Color(0xFFD97706));
      expect(roundTrip.isSmartFolder, false);
    });

    test('DocumentSearchEngine matches smart and custom folders accurately', () {
      final smartWork = FolderRecord(
        folderId: 'smart_user-1_work',
        ownerUid: 'user-1',
        name: 'Work',
        isSmartFolder: true,
        smartCategory: 'Work',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final customTax = FolderRecord(
        folderId: 'custom-tax',
        ownerUid: 'user-1',
        name: 'Tax 2026',
        isSmartFolder: false,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );

      final docAutoWork = _makeDoc(id: 'd1', category: 'Work');
      final docExplicitSmart = _makeDoc(
        id: 'd2',
        category: 'Other',
        folderId: smartWork.folderId,
      );
      final docMovedToCustom = _makeDoc(
        id: 'd3',
        category: 'Work',
        folderId: customTax.folderId,
      );

      final docs = [docAutoWork, docExplicitSmart, docMovedToCustom];

      final inSmartWork = DocumentSearchEngine.applyFilter(
        documents: docs,
        filter: DocumentFilter(
          folderId: smartWork.folderId,
          folderSmartCategory: smartWork.smartCategory,
        ),
      );
      expect(inSmartWork.map((d) => d.documentId).toSet(), {'d1', 'd2'});

      final inCustomTax = DocumentSearchEngine.applyFilter(
        documents: docs,
        filter: DocumentFilter(folderId: customTax.folderId),
      );
      expect(inCustomTax.map((d) => d.documentId).toList(), ['d3']);
    });
  });

  group('FolderController Tests', () {
    test('Creates, updates, deletes custom folders and auto-creates smart folders', () async {
      final repo = InMemoryFolderRepository();
      final controller = FolderController(
        folderRepo: repo,
        currentUserUid: 'user-1',
      );
      await controller.loadFolders();

      await controller.syncSmartFoldersFromDocuments([
        _makeDoc(id: 'd1', category: 'Identity'),
        _makeDoc(id: 'd2', category: 'Work'),
        _makeDoc(id: 'd3', category: 'Identity'),
      ]);

      expect(controller.state.folders.length, 2);
      expect(
        controller.state.folders.where((f) => f.isSmartFolder).length,
        2,
      );

      final created = await controller.createFolder(
        name: 'Passports',
        iconEmoji: '🪪',
        colorHex: '#2563EB',
      );
      expect(controller.state.folders.length, 3);
      expect(created.name, 'Passports');

      await controller.updateFolder(created.copyWith(name: 'Travel IDs'));
      expect(
        controller.state.folders
            .firstWhere((f) => f.folderId == created.folderId)
            .name,
        'Travel IDs',
      );

      await controller.deleteFolder(created.folderId);
      expect(controller.state.folders.length, 2);
    });

    test('Refuses to delete non-empty folder and deletes when empty', () async {
      final repo = InMemoryFolderRepository();
      final controller = FolderController(
        folderRepo: repo,
        currentUserUid: 'user-1',
      );
      await controller.loadFolders();

      final folder = await controller.createFolder(name: 'Bills');
      final docInside = _makeDoc(
        id: 'd-bill-1',
        category: 'Other',
        folderId: folder.folderId,
      );

      await expectLater(
        () => controller.deleteFolder(folder.folderId, documents: [docInside]),
        throwsA(isA<StateError>()),
      );
      expect(controller.state.folders.length, 1);

      await controller.deleteFolder(folder.folderId, documents: []);
      expect(controller.state.folders, isEmpty);
    });
  });

  group('FolderCard Widget Tests', () {
    testWidgets('FolderCard displays emoji, name, doc count, and AUTO badge', (
      tester,
    ) async {
      final folder = FolderRecord(
        folderId: 'smart_1',
        ownerUid: 'user-1',
        name: 'Identity',
        iconEmoji: '🪪',
        colorHex: '#2563EB',
        isSmartFolder: true,
        smartCategory: 'Identity',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );

      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 120,
              child: FolderCard(
                folder: folder,
                documentCount: 3,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('🪪'), findsOneWidget);
      expect(find.text('Identity'), findsOneWidget);
      expect(find.text('3 docs'), findsOneWidget);
      expect(find.text('AUTO'), findsOneWidget);

      await tester.tap(find.byType(FolderCard));
      expect(tapped, isTrue);
    });
  });
}

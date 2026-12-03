import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:docnet/features/documents/data/repositories/in_memory_document_repository.dart';
import 'package:docnet/features/documents/domain/entities/document_record.dart';
import 'package:docnet/features/documents/domain/entities/key_envelope.dart';
import 'package:docnet/features/family/data/repositories/in_memory_family_repository.dart';
import 'package:docnet/features/family/domain/entities/document_permission.dart';
import 'package:docnet/features/family/domain/entities/family_member.dart';
import 'package:docnet/features/family/domain/entities/family_space.dart';
import 'package:docnet/features/family/domain/usecases/create_family_usecase.dart';
import 'package:docnet/features/family/presentation/controllers/family_controller.dart';
import 'package:docnet/features/security/domain/entities/encrypted_metadata.dart';

void main() {
  late InMemoryFamilyRepository familyRepo;
  late CreateFamilyUseCase createFamilyUseCase;
  late FamilyController controller;

  setUp(() {
    familyRepo = InMemoryFamilyRepository();
    createFamilyUseCase = CreateFamilyUseCase(familyRepository: familyRepo);
    controller = FamilyController(
      familyRepo: familyRepo,
      createFamilyUseCase: createFamilyUseCase,
      currentUserUid: 'uid-user-1',
      currentDisplayName: 'User One',
      currentUserEmail: 'user1@example.com',
    );
  });

  group('FamilyController Tests', () {
    test('Initial state has no family', () {
      expect(controller.state.family, isNull);
      expect(controller.state.members, isEmpty);
    });

    test('Creates family space and designates creator as owner', () async {
      await controller.createFamily('Test Family');

      expect(controller.state.family, isNotNull);
      expect(controller.state.family!.name, equals('Test Family'));
      expect(controller.state.members.length, equals(1));
      expect(controller.state.members.first.role, equals(FamilyRole.owner));
    });

    test('Invites member and updates member count', () async {
      await controller.createFamily('Test Family');

      await controller.inviteMember(
        email: 'member@example.com',
        displayName: 'Invited Member',
        role: FamilyRole.member,
      );

      expect(controller.state.members.length, equals(2));
      expect(
        controller.state.members.any((m) => m.displayName == 'Invited Member'),
        isTrue,
      );
    });

    test('Removes member and refreshes member list (FAM-008)', () async {
      await controller.createFamily('Test Family');

      await controller.inviteMember(
        email: 'temp@example.com',
        displayName: 'Temporary Member',
        role: FamilyRole.viewer,
      );
      expect(controller.state.members.length, equals(2));

      final tempMember = controller.state.members.firstWhere(
        (m) => m.displayName == 'Temporary Member',
      );
      await controller.removeMember(tempMember.uid);

      expect(controller.state.members.length, equals(1));
      expect(
        controller.state.members.any(
          (m) => m.displayName == 'Temporary Member',
        ),
        isFalse,
      );
    });

    test(
      'removeMember revokes space document permissions & envelopes while preserving other spaces',
      () async {
        final docRepo = InMemoryDocumentRepository();
        final ownerController = FamilyController(
          familyRepo: familyRepo,
          createFamilyUseCase: createFamilyUseCase,
          documentRepo: docRepo,
          currentUserUid: 'uid-owner',
          currentDisplayName: 'Owner',
          currentUserEmail: 'owner@example.com',
        );
        await ownerController.createFamily('Space A');
        final spaceA = ownerController.state.family!;

        final now = DateTime.now().toUtc();
        await familyRepo.addMember(
          FamilyMember(
            uid: 'uid-member',
            familyId: spaceA.familyId,
            displayName: 'Member',
            email: 'member@example.com',
            role: FamilyRole.member,
            joinedAt: now,
          ),
        );

        // Also put both users in Space B
        const spaceBId = 'space-b';
        await familyRepo.saveFamily(
          FamilySpace(
            familyId: spaceBId,
            name: 'Space B',
            ownerUid: 'uid-owner',
            createdAt: now,
            updatedAt: now,
          ),
        );
        await familyRepo.addMember(
          FamilyMember(
            uid: 'uid-member',
            familyId: spaceBId,
            displayName: 'Member',
            email: 'member@example.com',
            role: FamilyRole.member,
            joinedAt: now,
          ),
        );
        await familyRepo.setActiveFamily(
          uid: 'uid-owner',
          familyId: spaceA.familyId,
        );
        await ownerController.loadFamily();

        for (final docId in ['doc-space-a', 'doc-space-b']) {
          await docRepo.saveDocument(
            DocumentRecord(
              documentId: docId,
              ownerUid: 'uid-owner',
              currentVersionId: 'v1',
              category: 'Shared',
              encryptedMetadata: EncryptedMetadata(
                nonce: Uint8List.fromList([1, 2, 3]),
                cipherText: Uint8List.fromList([4, 5, 6]),
                macTag: Uint8List.fromList([7, 8, 9]),
              ),
              mimeType: 'application/pdf',
              originalSizeBytes: 100,
              encryptedSizeBytes: 120,
              createdAt: now,
              updatedAt: now,
            ),
          );
          await docRepo.saveKeyEnvelope(
            KeyEnvelope(
              envelopeId: 'env-$docId',
              documentId: docId,
              recipientType: 'user',
              recipientId: 'uid-member',
              recipientEmail: 'member@example.com',
              wrappedDek: 'dek',
              wrappingAlgorithm: 'AES-GCM',
              keyEpoch: 1,
              createdAt: now,
            ),
          );
        }

        await familyRepo.savePermission(
          DocumentPermission(
            permissionId: 'perm-a',
            documentId: 'doc-space-a',
            granteeType: 'user',
            granteeId: 'uid-member',
            familyId: spaceA.familyId,
            granteeEmail: 'member@example.com',
            grantedBy: 'uid-owner',
            grantedAt: now,
          ),
        );
        await familyRepo.savePermission(
          DocumentPermission(
            permissionId: 'perm-b',
            documentId: 'doc-space-b',
            granteeType: 'user',
            granteeId: 'uid-member',
            familyId: spaceBId,
            granteeEmail: 'member@example.com',
            grantedBy: 'uid-owner',
            grantedAt: now,
          ),
        );

        await ownerController.removeMember('uid-member');

        // Space A access is revoked
        expect(
          await familyRepo.getPermission(
            documentId: 'doc-space-a',
            granteeId: 'uid-member',
          ),
          isNull,
        );
        expect(
          await docRepo.getKeyEnvelope(
            documentId: 'doc-space-a',
            recipientId: 'uid-member',
          ),
          isNull,
        );

        // Space B access remains intact
        expect(
          await familyRepo.getPermission(
            documentId: 'doc-space-b',
            granteeId: 'uid-member',
          ),
          isNotNull,
        );
        expect(
          await docRepo.getKeyEnvelope(
            documentId: 'doc-space-b',
            recipientId: 'uid-member',
          ),
          isNotNull,
        );
      },
    );

    test(
      'leaveFamily revokes leaving member document permissions & envelopes',
      () async {
        final docRepo = InMemoryDocumentRepository();
        final now = DateTime.now().toUtc();
        const spaceId = 'space-leave-test';

        await familyRepo.saveFamily(
          FamilySpace(
            familyId: spaceId,
            name: 'Shared Team',
            ownerUid: 'uid-owner',
            createdAt: now,
            updatedAt: now,
          ),
        );
        await familyRepo.addMember(
          FamilyMember(
            uid: 'uid-leaver',
            familyId: spaceId,
            displayName: 'Leaver',
            email: 'leaver@example.com',
            role: FamilyRole.member,
            joinedAt: now,
          ),
        );
        await docRepo.saveKeyEnvelope(
          KeyEnvelope(
            envelopeId: 'env-leave',
            documentId: 'doc-team-1',
            recipientType: 'user',
            recipientId: 'uid-leaver',
            recipientEmail: 'leaver@example.com',
            wrappedDek: 'dek',
            wrappingAlgorithm: 'AES-GCM',
            keyEpoch: 1,
            createdAt: now,
          ),
        );
        await familyRepo.savePermission(
          DocumentPermission(
            permissionId: 'perm-leave',
            documentId: 'doc-team-1',
            granteeType: 'user',
            granteeId: 'uid-leaver',
            familyId: spaceId,
            granteeEmail: 'leaver@example.com',
            grantedBy: 'uid-owner',
            grantedAt: now,
          ),
        );

        final memberController = FamilyController(
          familyRepo: familyRepo,
          createFamilyUseCase: createFamilyUseCase,
          documentRepo: docRepo,
          currentUserUid: 'uid-leaver',
          currentDisplayName: 'Leaver',
          currentUserEmail: 'leaver@example.com',
        );
        await memberController.loadFamily();

        await memberController.leaveFamily();

        expect(
          await familyRepo.getPermission(
            documentId: 'doc-team-1',
            granteeId: 'uid-leaver',
          ),
          isNull,
        );
        expect(
          await docRepo.getKeyEnvelope(
            documentId: 'doc-team-1',
            recipientId: 'uid-leaver',
          ),
          isNull,
        );
      },
    );

    test(
      'syncDisplayNameAcrossAllSpaces updates user display name in all joined spaces',
      () async {
        final now = DateTime.now().toUtc();
        for (final spaceId in ['space-1', 'space-2']) {
          await familyRepo.saveFamily(
            FamilySpace(
              familyId: spaceId,
              name: 'Space $spaceId',
              ownerUid: 'uid-owner',
              createdAt: now,
              updatedAt: now,
            ),
          );
          await familyRepo.addMember(
            FamilyMember(
              uid: 'uid-user',
              familyId: spaceId,
              displayName: 'Old Name',
              email: 'user@example.com',
              role: FamilyRole.member,
              joinedAt: now,
            ),
          );
        }

        final userController = FamilyController(
          familyRepo: familyRepo,
          createFamilyUseCase: createFamilyUseCase,
          currentUserUid: 'uid-user',
          currentDisplayName: 'Old Name',
          currentUserEmail: 'user@example.com',
        );
        await userController.loadFamily();

        await userController.syncDisplayNameAcrossAllSpaces('New Name');

        for (final spaceId in ['space-1', 'space-2']) {
          final members = await familyRepo.getMembers(spaceId);
          final updated = members.firstWhere((m) => m.uid == 'uid-user');
          expect(updated.displayName, 'New Name');
        }
      },
    );
  });
}

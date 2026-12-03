import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../activity/domain/entities/activity_event.dart';
import '../../../activity/domain/repositories/activity_repository.dart';
import '../../../activity/presentation/controllers/activity_controller.dart';
import '../../../auth/domain/entities/user_profile.dart';
import '../../../auth/domain/repositories/user_profile_repository.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import 'package:docnet/core/storage/local_vault_storage_service.dart';
import '../../../documents/domain/repositories/document_repository.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../../data/repositories/in_memory_family_invitation_repository.dart';
import '../../data/repositories/persistent_family_invitation_repository.dart';
import '../../data/repositories/persistent_family_repository.dart';
import '../../domain/entities/family_invitation.dart';
import '../../domain/entities/family_member.dart';
import '../../domain/entities/family_space.dart';
import '../../domain/repositories/family_invitation_repository.dart';
import '../../domain/repositories/family_repository.dart';
import '../../domain/usecases/create_family_usecase.dart';
import '../../domain/usecases/revoke_document_access_usecase.dart';
import '../../domain/usecases/share_document_usecase.dart';

class FamilyState {
  final FamilySpace? family;
  final List<FamilySpace> spaces;
  final List<FamilyMember> members;
  final List<FamilyInvitation> incomingInvitations;
  final List<FamilyInvitation> outgoingInvitations;
  final bool isLoading;
  final String? errorMessage;

  const FamilyState({
    this.family,
    this.spaces = const [],
    this.members = const [],
    this.incomingInvitations = const [],
    this.outgoingInvitations = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  FamilyState copyWith({
    FamilySpace? family,
    List<FamilySpace>? spaces,
    List<FamilyMember>? members,
    List<FamilyInvitation>? incomingInvitations,
    List<FamilyInvitation>? outgoingInvitations,
    bool? isLoading,
    String? errorMessage,
  }) {
    return FamilyState(
      family: family ?? this.family,
      spaces: spaces ?? this.spaces,
      members: members ?? this.members,
      incomingInvitations: incomingInvitations ?? this.incomingInvitations,
      outgoingInvitations: outgoingInvitations ?? this.outgoingInvitations,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

final familyRepositoryProvider = Provider<FamilyRepository>((ref) {
  final storageService = ref.watch(localVaultStorageServiceProvider);
  return PersistentFamilyRepository(storageService);
});

final familyInvitationRepositoryProvider =
    Provider<FamilyInvitationRepository>((ref) {
      final storageService = ref.watch(localVaultStorageServiceProvider);
      return PersistentFamilyInvitationRepository(storageService);
    });

final createFamilyUseCaseProvider = Provider<CreateFamilyUseCase>((ref) {
  final repo = ref.watch(familyRepositoryProvider);
  return CreateFamilyUseCase(familyRepository: repo);
});

final shareDocumentUseCaseProvider = Provider<ShareDocumentUseCase>((ref) {
  final docRepo = ref.watch(documentRepositoryProvider);
  final familyRepo = ref.watch(familyRepositoryProvider);
  final storageRepo = ref.watch(storageRepositoryProvider);
  final activityRepo = ref.watch(activityRepositoryProvider);

  return ShareDocumentUseCase(
    documentRepository: docRepo,
    familyRepository: familyRepo,
    storageRepository: storageRepo,
    activityRepository: activityRepo,
  );
});

final revokeDocumentAccessUseCaseProvider =
    Provider<RevokeDocumentAccessUseCase>((ref) {
  final docRepo = ref.watch(documentRepositoryProvider);
  final familyRepo = ref.watch(familyRepositoryProvider);
  final activityRepo = ref.watch(activityRepositoryProvider);

  return RevokeDocumentAccessUseCase(
    documentRepository: docRepo,
    familyRepository: familyRepo,
    activityRepository: activityRepo,
  );
});

final familyControllerProvider =
    StateNotifierProvider<FamilyController, FamilyState>((ref) {
      final familyRepo = ref.watch(familyRepositoryProvider);
      final invitationRepo = ref.watch(familyInvitationRepositoryProvider);
      final userProfileRepo = ref.watch(userProfileRepositoryProvider);
      final createFamilyUseCase = ref.watch(createFamilyUseCaseProvider);
      final activityRepo = ref.watch(activityRepositoryProvider);
      final documentRepo = ref.watch(documentRepositoryProvider);
      final authState = ref.watch(authControllerProvider);
      final userProfile = authState.userProfile;

      return FamilyController(
        familyRepo: familyRepo,
        invitationRepo: invitationRepo,
        userProfileRepo: userProfileRepo,
        createFamilyUseCase: createFamilyUseCase,
        activityRepo: activityRepo,
        documentRepo: documentRepo,
        currentUserUid: userProfile?.uid ?? 'guest-uid',
        currentDisplayName: userProfile?.effectiveDisplayName ?? 'User',
        currentUserEmail: userProfile?.email ?? '',
      );
    });

class FamilyController extends StateNotifier<FamilyState> {
  final FamilyRepository familyRepo;
  final FamilyInvitationRepository invitationRepo;
  final UserProfileRepository? userProfileRepo;
  final CreateFamilyUseCase createFamilyUseCase;
  final ActivityRepository? activityRepo;
  final DocumentRepository? documentRepo;
  final String currentUserUid;
  final String currentDisplayName;
  final String currentUserEmail;
  late String _effectiveDisplayName;

  FamilyController({
    required this.familyRepo,
    FamilyInvitationRepository? invitationRepo,
    this.userProfileRepo,
    required this.createFamilyUseCase,
    this.activityRepo,
    this.documentRepo,
    required this.currentUserUid,
    required this.currentDisplayName,
    required this.currentUserEmail,
  }) : invitationRepo =
           invitationRepo ?? InMemoryFamilyInvitationRepository(),
       super(const FamilyState()) {
    _effectiveDisplayName = currentDisplayName;
    loadFamily();
  }

  Future<void> loadFamily() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final spaces = await familyRepo.getUserFamilies(currentUserUid);
      final family = await familyRepo.getUserFamily(currentUserUid);
      var members = <FamilyMember>[];

      if (family != null) {
        final rawMembers = await familyRepo.getMembers(family.familyId);
        final membersList = List<FamilyMember>.from(rawMembers);

        // Ensure the family space owner is always included in the members list
        if (!membersList.any((m) => m.uid == family.ownerUid)) {
          final ownerMember = FamilyMember(
            uid: family.ownerUid,
            familyId: family.familyId,
            displayName: (family.ownerUid == currentUserUid &&
                    _effectiveDisplayName.isNotEmpty &&
                    _effectiveDisplayName != 'User')
                ? _effectiveDisplayName
                : 'Space Owner',
            email: (family.ownerUid == currentUserUid) ? currentUserEmail : '',
            role: FamilyRole.owner,
            joinedAt: family.createdAt,
          );
          await familyRepo.addMember(ownerMember);
          membersList.insert(0, ownerMember);
        }

        for (final m in membersList) {
          if (m.uid == currentUserUid) {
            final isDummyEmail =
                m.email.isEmpty ||
                m.email == 'user@familyvault.app' ||
                m.email == 'google.user@familyvault.app' ||
                m.email.endsWith('@familyvault.app') ||
                (currentUserEmail.isNotEmpty && m.email != currentUserEmail);
            final isDummyName =
                m.displayName.isEmpty ||
                m.displayName == 'Vault User' ||
                m.displayName == 'Google User' ||
                m.displayName == 'Google Account User' ||
                (_effectiveDisplayName.isNotEmpty &&
                    _effectiveDisplayName != 'User' &&
                    m.displayName != _effectiveDisplayName);

            if ((isDummyEmail && currentUserEmail.isNotEmpty) ||
                (isDummyName &&
                    _effectiveDisplayName.isNotEmpty &&
                    _effectiveDisplayName != 'User')) {
              final healedMember = FamilyMember(
                uid: m.uid,
                familyId: m.familyId,
                displayName:
                    (_effectiveDisplayName.isNotEmpty &&
                        _effectiveDisplayName != 'User')
                    ? _effectiveDisplayName
                    : m.displayName,
                email: currentUserEmail.isNotEmpty ? currentUserEmail : m.email,
                role: m.role,
                joinedAt: m.joinedAt,
                invitedBy: m.invitedBy,
              );
              await familyRepo.addMember(healedMember);
              members.add(healedMember);
              continue;
            }
          }
          members.add(m);
        }
      }

      // Sync current user's display name across any other joined spaces too
      if (_effectiveDisplayName.isNotEmpty && _effectiveDisplayName != 'User') {
        for (final space in spaces) {
          if (family != null && space.familyId == family.familyId) continue;
          final spaceMembers = await familyRepo.getMembers(space.familyId);
          for (final m in spaceMembers) {
            if (m.uid == currentUserUid && m.displayName != _effectiveDisplayName) {
              await familyRepo.addMember(
                m.copyWith(
                  displayName: _effectiveDisplayName,
                  email: currentUserEmail.isNotEmpty ? currentUserEmail : m.email,
                ),
              );
            }
          }
        }
      }

      // Load incoming invitations for current user
      final incoming = await invitationRepo.getIncomingInvitations(
        recipientUid: currentUserUid,
        recipientEmail: currentUserEmail,
      );

      // Load outgoing invitations if user is part of a family
      var outgoing = <FamilyInvitation>[];
      if (family != null) {
        outgoing = await invitationRepo.getOutgoingInvitations(family.familyId);
      }

      state = state.copyWith(
        family: family,
        spaces: spaces,
        members: members,
        incomingInvitations: incoming,
        outgoingInvitations: outgoing,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  /// Looks up whether an account exists with the provided email, or synthesizes
  /// an invite profile if valid email format (supporting cloud/cross-device accounts).
  Future<UserProfile?> lookupUserByEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty || !normalized.contains('@') || !normalized.contains('.')) {
      return null;
    }

    // 1. Check local profile repository
    if (userProfileRepo != null) {
      final local = await userProfileRepo!.getProfileByEmail(normalized);
      if (local != null) return local;
    }

    // 2. For any valid email address, synthesize a profile so cross-device/cloud users can be invited
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (emailRegex.hasMatch(normalized)) {
      final derivedName = AuthController.deriveDisplayName(normalized);
      return UserProfile(
        uid: 'user-${normalized.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}',
        email: normalized,
        displayName: derivedName,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
    }

    return null;
  }

  /// Propagates an updated [newDisplayName] to the current user's member
  /// record in every joined space so all other members see the new name.
  Future<void> syncDisplayNameAcrossAllSpaces(String newDisplayName) async {
    final trimmed = newDisplayName.trim();
    if (trimmed.isEmpty) return;
    _effectiveDisplayName = trimmed;

    final spaces = await familyRepo.getUserFamilies(currentUserUid);
    for (final space in spaces) {
      final spaceMembers = await familyRepo.getMembers(space.familyId);
      for (final m in spaceMembers) {
        if (m.uid == currentUserUid && m.displayName != trimmed) {
          await familyRepo.addMember(
            m.copyWith(
              displayName: trimmed,
              email: currentUserEmail.isNotEmpty ? currentUserEmail : m.email,
            ),
          );
        }
      }
    }
    await loadFamily();
  }

  /// Switches the user's active space when belonging to multiple groups.
  Future<void> switchSpace(String familyId) async {
    await familyRepo.setActiveFamily(uid: currentUserUid, familyId: familyId);
    await loadFamily();
  }

  Future<void> createFamily(String familyName) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final family = await createFamilyUseCase.execute(
        familyName: familyName,
        ownerUid: currentUserUid,
        ownerDisplayName: currentDisplayName,
        ownerEmail: currentUserEmail,
      );
      await familyRepo.setActiveFamily(
        uid: currentUserUid,
        familyId: family.familyId,
      );
      if (activityRepo != null) {
        await activityRepo!.logEvent(
          ActivityEvent(
            activityId: const Uuid().v4(),
            familyId: family.familyId,
            eventType: ActivityEventType.familyCreated,
            actorUid: currentUserUid,
            summary: 'Created shared space "$familyName"',
            timestamp: DateTime.now().toUtc(),
          ),
        );
      }
      state = state.copyWith(family: family, isLoading: false);
      await loadFamily();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  /// Sends a pending invitation to an account verified by email.
  Future<void> sendInvitation({
    required String recipientEmail,
    FamilyRole role = FamilyRole.member,
  }) async {
    if (state.family == null) {
      throw const FormatException('You must have a shared space to invite members.');
    }

    final normalizedEmail = recipientEmail.trim().toLowerCase();
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (normalizedEmail.isEmpty || !emailRegex.hasMatch(normalizedEmail)) {
      throw const FormatException('Please enter a valid email address.');
    }

    if (normalizedEmail == currentUserEmail.trim().toLowerCase()) {
      throw const FormatException('You cannot invite your own account.');
    }

    // Check if user is already a member
    if (state.members.any(
      (m) => m.email.trim().toLowerCase() == normalizedEmail,
    )) {
      throw const FormatException('This user is already a member of this shared space.');
    }

    // Check if an invitation is already pending
    if (state.outgoingInvitations.any(
      (inv) =>
          inv.recipientEmail.trim().toLowerCase() == normalizedEmail &&
          inv.status == InvitationStatus.pending,
    )) {
      throw const FormatException('An invitation is already pending for this user.');
    }

    // Verify or synthesize account profile
    UserProfile? profile;
    if (userProfileRepo != null) {
      profile = await userProfileRepo!.getProfileByEmail(normalizedEmail);
    }

    final effectiveDisplayName = profile?.effectiveDisplayName ??
        AuthController.deriveDisplayName(normalizedEmail);
    final targetUid = profile?.uid;

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      const uuid = Uuid();
      final invitation = FamilyInvitation(
        invitationId: uuid.v4(),
        familyId: state.family!.familyId,
        familyName: state.family!.name,
        inviterUid: currentUserUid,
        inviterDisplayName: currentDisplayName,
        inviterEmail: currentUserEmail,
        recipientEmail: normalizedEmail,
        recipientUid: targetUid,
        recipientDisplayName: effectiveDisplayName,
        role: role,
        status: InvitationStatus.pending,
        createdAt: DateTime.now().toUtc(),
      );

      await invitationRepo.saveInvitation(invitation);

      // Cache synthesized profile if not in userProfileRepo
      if (profile == null && userProfileRepo != null) {
        final newProfile = UserProfile(
          uid: targetUid ?? 'user-${uuid.v4().substring(0, 8)}',
          email: normalizedEmail,
          displayName: effectiveDisplayName,
          createdAt: DateTime.now().toUtc(),
          updatedAt: DateTime.now().toUtc(),
        );
        try {
          await userProfileRepo!.saveProfile(newProfile);
        } catch (_) {}
      }

      if (activityRepo != null) {
        await activityRepo!.logEvent(
          ActivityEvent(
            activityId: uuid.v4(),
            familyId: state.family!.familyId,
            eventType: ActivityEventType.familyInvitationSent,
            actorUid: currentUserUid,
            targetMemberUid: targetUid,
            summary: 'Sent space invitation to $effectiveDisplayName ($normalizedEmail)',
            metadata: {'role': role.name, 'email': normalizedEmail},
            timestamp: DateTime.now().toUtc(),
          ),
        );
      }

      await loadFamily();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      rethrow;
    }
  }

  /// Accepts an incoming family invitation and adds the user as an active member.
  Future<void> acceptInvitation(String invitationId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final invitation = await invitationRepo.getInvitation(invitationId);
      if (invitation == null) {
        throw const FormatException('Invitation not found.');
      }

      final newMember = FamilyMember(
        uid: currentUserUid,
        familyId: invitation.familyId,
        displayName: currentDisplayName,
        email: currentUserEmail,
        role: invitation.role,
        joinedAt: DateTime.now().toUtc(),
        invitedBy: invitation.inviterUid,
        status: 'active',
      );

      // Ensure target family space exists locally
      var targetFamily = await familyRepo.getFamily(invitation.familyId);
      if (targetFamily == null) {
        targetFamily = FamilySpace(
          familyId: invitation.familyId,
          name: invitation.familyName,
          ownerUid: invitation.inviterUid,
          createdAt: invitation.createdAt,
          updatedAt: DateTime.now().toUtc(),
          memberCount: 2,
        );
        await familyRepo.saveFamily(targetFamily);
      }

      await familyRepo.addMember(newMember);
      await familyRepo.setActiveFamily(
        uid: currentUserUid,
        familyId: invitation.familyId,
      );
      await invitationRepo.updateInvitationStatus(
        invitationId: invitationId,
        status: InvitationStatus.accepted,
      );

      if (activityRepo != null) {
        await activityRepo!.logEvent(
          ActivityEvent(
            activityId: const Uuid().v4(),
            familyId: invitation.familyId,
            eventType: ActivityEventType.familyMemberJoined,
            actorUid: currentUserUid,
            summary: 'Joined shared space "${invitation.familyName}" as ${invitation.role.name}',
            timestamp: DateTime.now().toUtc(),
          ),
        );
      }

      await loadFamily();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      rethrow;
    }
  }

  /// Declines an incoming family invitation.
  Future<void> declineInvitation(String invitationId) async {
    try {
      await invitationRepo.updateInvitationStatus(
        invitationId: invitationId,
        status: InvitationStatus.declined,
      );
      await loadFamily();
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  /// Cancels an outgoing pending invitation.
  Future<void> cancelInvitation(String invitationId) async {
    try {
      await invitationRepo.updateInvitationStatus(
        invitationId: invitationId,
        status: InvitationStatus.canceled,
      );
      await loadFamily();
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      rethrow;
    }
  }

  /// Revokes all document permissions and key envelopes granted to [memberUid]
  /// within [familyId] so they can no longer access space documents after
  /// leaving or being removed.
  Future<void> _revokeSpaceDocumentsForMember({
    required String familyId,
    required String memberUid,
    String? memberEmail,
  }) async {
    final docRepo = documentRepo;
    if (docRepo == null) return;

    final normalizedEmail = memberEmail?.trim().toLowerCase();
    final spaceMemberUids = state.members.map((m) => m.uid).toSet();
    if (state.family != null) {
      spaceMemberUids.add(state.family!.ownerUid);
    }

    // Preserve legacy (familyId == null) permissions if the user still shares
    // another active space with the granter.
    final remainingSpaces = (await familyRepo.getUserFamilies(memberUid))
        .where((s) => s.familyId != familyId)
        .toList();
    final otherSpacePeerUids = <String>{};
    for (final space in remainingSpaces) {
      otherSpacePeerUids.add(space.ownerUid);
      final peers = await familyRepo.getMembers(space.familyId);
      for (final p in peers) {
        otherSpacePeerUids.add(p.uid);
      }
    }

    final perms = await familyRepo.getPermissionsForUser(
      uid: memberUid,
      email: normalizedEmail,
    );

    for (final perm in perms) {
      final matchesThisSpace = perm.familyId == familyId;
      final isLegacySpacePerm =
          perm.familyId == null &&
          (spaceMemberUids.contains(perm.grantedBy) ||
              perm.grantedBy == currentUserUid) &&
          !otherSpacePeerUids.contains(perm.grantedBy);

      if (matchesThisSpace || isLegacySpacePerm) {
        await docRepo.deleteKeyEnvelope(
          documentId: perm.documentId,
          recipientId: memberUid,
          recipientEmail: normalizedEmail ?? perm.granteeEmail,
        );
        await familyRepo.revokePermission(
          documentId: perm.documentId,
          granteeId: memberUid,
          granteeEmail: normalizedEmail ?? perm.granteeEmail,
        );
      }
    }
  }

  /// Allows the current user (if non-owner) to voluntarily leave their current shared space.
  Future<void> leaveFamily() async {
    if (state.family == null) return;
    if (state.family!.ownerUid == currentUserUid) {
      throw const FormatException(
        'The owner cannot leave the shared space. Delete the space or transfer ownership instead.',
      );
    }

    final familyId = state.family!.familyId;
    final familyName = state.family!.name;

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _revokeSpaceDocumentsForMember(
        familyId: familyId,
        memberUid: currentUserUid,
        memberEmail: currentUserEmail,
      );

      await familyRepo.removeMember(
        familyId: familyId,
        uid: currentUserUid,
      );

      if (activityRepo != null) {
        await activityRepo!.logEvent(
          ActivityEvent(
            activityId: const Uuid().v4(),
            familyId: familyId,
            eventType: ActivityEventType.familyMemberRemoved,
            actorUid: currentUserUid,
            targetMemberUid: currentUserUid,
            summary: '$currentDisplayName left the shared space "$familyName"',
            timestamp: DateTime.now().toUtc(),
          ),
        );
      }

      state = const FamilyState();
      await loadFamily();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      rethrow;
    }
  }

  /// Legacy helper retained for direct member additions in tests.
  Future<void> inviteMember({
    required String email,
    required String displayName,
    FamilyRole role = FamilyRole.member,
  }) async {
    if (state.family == null) return;

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      const uuid = Uuid();
      final newMember = FamilyMember(
        uid: uuid.v4(),
        familyId: state.family!.familyId,
        displayName: displayName,
        email: email,
        role: role,
        joinedAt: DateTime.now().toUtc(),
        invitedBy: currentUserUid,
      );

      await familyRepo.addMember(newMember);
      await loadFamily();
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> removeMember(String memberUid) async {
    if (state.family == null) return;
    final familyId = state.family!.familyId;
    final targetMember = state.members
        .where((m) => m.uid == memberUid)
        .firstOrNull;
    try {
      await _revokeSpaceDocumentsForMember(
        familyId: familyId,
        memberUid: memberUid,
        memberEmail: targetMember?.email,
      );
      await familyRepo.removeMember(
        familyId: familyId,
        uid: memberUid,
      );
      await loadFamily();
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }
}

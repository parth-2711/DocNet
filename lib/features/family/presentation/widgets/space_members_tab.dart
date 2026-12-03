import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/vault_ui.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../../documents/presentation/controllers/documents_controller.dart';
import '../../domain/entities/family_invitation.dart';
import '../../domain/entities/family_member.dart';
import '../controllers/family_controller.dart';
import 'invite_member_sheet.dart';
import 'space_avatar.dart';

/// Members tab inside SpaceDetailScreen: lists members, role badges, and pending/declined invites.
class SpaceMembersTab extends ConsumerWidget {
  const SpaceMembersTab({super.key});

  Color _roleColor(FamilyRole role, ThemeData theme) {
    switch (role) {
      case FamilyRole.owner:
        return const Color(0xFFB45309); // Amber/gold
      case FamilyRole.admin:
        return const Color(0xFF2563EB); // Blue
      case FamilyRole.member:
        return const Color(0xFF059669); // Green
      case FamilyRole.viewer:
        return theme.colorScheme.secondary; // Grey/secondary
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(familyControllerProvider);
    final currentUid =
        ref.watch(familyControllerProvider.notifier).currentUserUid;
    final currentProfile = ref.watch(authControllerProvider).userProfile;
    final space = state.family;

    if (space == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final pendingInvites = state.outgoingInvitations.where((inv) {
      if (inv.status != InvitationStatus.pending) return false;
      final alreadyMember = state.members.any(
        (m) =>
            m.email.trim().toLowerCase() ==
            inv.recipientEmail.trim().toLowerCase(),
      );
      return !alreadyMember;
    }).toList();

    final declinedInvites = state.outgoingInvitations
        .where((inv) => inv.status == InvitationStatus.declined)
        .toList();

    return RefreshIndicator(
      onRefresh: () => ref.read(familyControllerProvider.notifier).loadFamily(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.standard),
        children: [
          VaultSurface(
            padding: const EdgeInsets.all(AppSpacing.standard),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                VaultSectionLabel('MEMBERS (${state.members.length})'),
                const SizedBox(height: 4),
                for (int index = 0; index < state.members.length; index++) ...[
                  if (index > 0) const VaultHairlineDivider(indent: 52),
                  Builder(
                    builder: (context) {
                      final member = state.members[index];
                      final isOwner = member.role == FamilyRole.owner;
                      final isCurrentUser = member.uid == currentUid;

                      final displayTitle =
                          isCurrentUser && currentProfile != null
                              ? currentProfile.effectiveDisplayName
                              : (member.displayName.isNotEmpty &&
                                      member.displayName != 'Vault User' &&
                                      member.displayName != 'Google User'
                                  ? member.displayName
                                  : (member.email.contains('@')
                                      ? member.email.split('@').first
                                      : 'Space Member'));

                      final displayEmail = isCurrentUser &&
                              currentProfile?.email != null &&
                              currentProfile!.email!.isNotEmpty &&
                              currentProfile.email != 'user@familyvault.app'
                          ? currentProfile.email!
                          : member.email;

                      final roleColor = _roleColor(member.role, theme);

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: SpaceAvatar(name: displayTitle, size: 40),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                isCurrentUser ? '$displayTitle (You)' : displayTitle,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayEmail,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            VaultPillBadge(
                              label: member.role.name.toUpperCase(),
                              color: roleColor,
                            ),
                          ],
                        ),
                        trailing: !isOwner
                            ? IconButton(
                                icon: Icon(
                                  isCurrentUser
                                      ? Icons.exit_to_app_rounded
                                      : Icons.remove_circle_outline_rounded,
                                  color: isDark
                                      ? AppColors.darkError
                                      : AppColors.lightError,
                                  size: 20,
                                ),
                                tooltip: isCurrentUser
                                    ? 'Leave Shared Space'
                                    : 'Remove Member',
                                onPressed: () => _confirmLeaveOrRemove(
                                  context: context,
                                  ref: ref,
                                  spaceName: space.name,
                                  memberUid: member.uid,
                                  displayTitle: displayTitle,
                                  isCurrentUser: isCurrentUser,
                                ),
                              )
                            : null,
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          if (pendingInvites.isNotEmpty || declinedInvites.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.standard),
            VaultSurface(
              padding: const EdgeInsets.all(AppSpacing.standard),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (pendingInvites.isNotEmpty) ...[
                    VaultSectionLabel(
                      'PENDING INVITATIONS (${pendingInvites.length})',
                    ),
                    for (int i = 0; i < pendingInvites.length; i++) ...[
                      if (i > 0) const VaultHairlineDivider(),
                      _OutgoingInviteRow(
                        invitation: pendingInvites[i],
                        actionLabel: 'Cancel Invite',
                        subtitle:
                            '${pendingInvites[i].recipientEmail} • ${pendingInvites[i].role.name.toUpperCase()}',
                        isDeclined: false,
                        onAction: () => ref
                            .read(familyControllerProvider.notifier)
                            .cancelInvitation(pendingInvites[i].invitationId),
                      ),
                    ],
                  ],
                  if (declinedInvites.isNotEmpty) ...[
                    if (pendingInvites.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const VaultHairlineDivider(),
                      const SizedBox(height: 12),
                    ],
                    VaultSectionLabel(
                      'DECLINED INVITATIONS (${declinedInvites.length})',
                    ),
                    for (int i = 0; i < declinedInvites.length; i++) ...[
                      if (i > 0) const VaultHairlineDivider(),
                      _OutgoingInviteRow(
                        invitation: declinedInvites[i],
                        actionLabel: 'Dismiss',
                        subtitle: '${declinedInvites[i].recipientEmail} • Declined',
                        isDeclined: true,
                        onAction: () => ref
                            .read(familyControllerProvider.notifier)
                            .cancelInvitation(declinedInvites[i].invitationId),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.standard),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.person_add_outlined, size: 19),
              label: const Text('Invite Member'),
              onPressed: () => showInviteMemberSheet(context, ref),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLeaveOrRemove({
    required BuildContext context,
    required WidgetRef ref,
    required String spaceName,
    required String memberUid,
    required String displayTitle,
    required bool isCurrentUser,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isCurrentUser ? 'Leave Shared Space?' : 'Remove Member?'),
        content: Text(
          isCurrentUser
              ? 'Are you sure you want to leave "$spaceName"? You will lose access to shared space documents.'
              : 'Remove $displayTitle from "$spaceName"? They will lose access to shared documents.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightError,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(isCurrentUser ? 'Leave' : 'Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      if (isCurrentUser) {
        await ref.read(familyControllerProvider.notifier).leaveFamily();
        await ref.read(documentsControllerProvider.notifier).loadDocuments();
        if (context.mounted) {
          context.go('/family');
        }
      } else {
        await ref
            .read(familyControllerProvider.notifier)
            .removeMember(memberUid);
      }
    }
  }
}

class _OutgoingInviteRow extends StatelessWidget {
  final FamilyInvitation invitation;
  final String actionLabel;
  final String subtitle;
  final bool isDeclined;
  final VoidCallback onAction;

  const _OutgoingInviteRow({
    required this.invitation,
    required this.actionLabel,
    required this.subtitle,
    required this.isDeclined,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final errorColor = isDark ? AppColors.darkError : AppColors.lightError;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  invitation.recipientDisplayName ?? invitation.recipientEmail,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: isDeclined ? errorColor : null,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: errorColor,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onAction,
            child: Text(actionLabel, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

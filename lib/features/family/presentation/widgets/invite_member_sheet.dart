import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/domain/entities/user_profile.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../../domain/entities/family_invitation.dart';
import '../../domain/entities/family_member.dart';
import '../controllers/family_controller.dart';

/// Shows a WhatsApp-style modal bottom sheet to invite a member by email.
void showInviteMemberSheet(BuildContext context, WidgetRef ref) {
  final messenger = ScaffoldMessenger.of(context);
  final emailController = TextEditingController();
  var selectedRole = FamilyRole.member;
  UserProfile? matchedUser;
  bool isChecking = false;
  String? statusMessage;
  bool isSuccess = false;
  bool isSending = false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (context, setSheetState) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final familyState = ref.watch(familyControllerProvider);
        final currentEmail =
            ref.watch(authControllerProvider).userProfile?.email ?? '';
        final spaceName = familyState.family?.name ?? 'Shared Space';

        Future<void> checkEmail(String email) async {
          final trimmed = email.trim().toLowerCase();
          if (trimmed.isEmpty) {
            setSheetState(() {
              matchedUser = null;
              statusMessage = null;
              isSuccess = false;
              isChecking = false;
            });
            return;
          }

          if (trimmed == currentEmail.trim().toLowerCase()) {
            setSheetState(() {
              matchedUser = null;
              statusMessage = 'You cannot invite your own account.';
              isSuccess = false;
              isChecking = false;
            });
            return;
          }

          if (familyState.members.any(
            (m) => m.email.trim().toLowerCase() == trimmed,
          )) {
            setSheetState(() {
              matchedUser = null;
              statusMessage = 'User is already a member of this shared space.';
              isSuccess = false;
              isChecking = false;
            });
            return;
          }

          if (familyState.outgoingInvitations.any(
            (inv) =>
                inv.recipientEmail.trim().toLowerCase() == trimmed &&
                inv.status == InvitationStatus.pending,
          )) {
            setSheetState(() {
              matchedUser = null;
              statusMessage = 'An invitation is already pending for this user.';
              isSuccess = false;
              isChecking = false;
            });
            return;
          }

          setSheetState(() {
            isChecking = true;
            statusMessage = null;
          });

          try {
            final profile = await ref
                .read(familyControllerProvider.notifier)
                .lookupUserByEmail(trimmed);
            setSheetState(() {
              isChecking = false;
              if (profile != null) {
                matchedUser = profile;
                isSuccess = true;
                final isSynthesized = profile.uid.startsWith('user-') ||
                    profile.uid.startsWith('pending-');
                statusMessage = isSynthesized
                    ? 'Ready to invite: ${profile.effectiveDisplayName}'
                    : 'Account found: ${profile.effectiveDisplayName}';
              } else {
                matchedUser = null;
                isSuccess = false;
                statusMessage = 'Please enter a valid email address.';
              }
            });
          } catch (_) {
            setSheetState(() {
              isChecking = false;
              matchedUser = null;
              isSuccess = false;
              statusMessage = 'Failed to lookup account. Please try again.';
            });
          }
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            24 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkOutline
                          : AppColors.lightOutline,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: (isDark
                                ? AppColors.darkPrimary
                                : AppColors.lightPrimary)
                            .withAlpha(25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.person_add_alt_1_rounded,
                        color: isDark
                            ? AppColors.darkPrimary
                            : AppColors.lightPrimary,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Invite to $spaceName',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Verified account details will be fetched automatically.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Recipient Email Address',
                    hintText: 'user@example.com',
                    prefixIcon: const Icon(Icons.email_outlined, size: 20),
                    suffixIcon: isChecking
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : (isSuccess
                            ? const Icon(
                                Icons.check_circle,
                                color: Color(0xFF10B981),
                              )
                            : null),
                    filled: true,
                    fillColor: isDark
                        ? AppColors.darkSurfaceVariant.withAlpha(80)
                        : AppColors.lightBackground,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onChanged: checkEmail,
                ),
                const SizedBox(height: 12),
                if (statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSuccess
                          ? const Color(0xFF10B981).withAlpha(25)
                          : Colors.amber.withAlpha(25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSuccess
                            ? const Color(0xFF10B981).withAlpha(80)
                            : Colors.amber.withAlpha(80),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSuccess
                              ? Icons.verified_user_rounded
                              : Icons.info_outline_rounded,
                          size: 18,
                          color: isSuccess
                              ? const Color(0xFF10B981)
                              : Colors.amber.shade800,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            statusMessage!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSuccess
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSuccess
                                  ? const Color(0xFF10B981)
                                  : (isDark
                                      ? Colors.amber.shade200
                                      : Colors.amber.shade900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  'Member Role',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Admin'),
                      selected: selectedRole == FamilyRole.admin,
                      onSelected: (_) => setSheetState(
                        () => selectedRole = FamilyRole.admin,
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Member'),
                      selected: selectedRole == FamilyRole.member,
                      onSelected: (_) => setSheetState(
                        () => selectedRole = FamilyRole.member,
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Viewer'),
                      selected: selectedRole == FamilyRole.viewer,
                      onSelected: (_) => setSheetState(
                        () => selectedRole = FamilyRole.viewer,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  switch (selectedRole) {
                    FamilyRole.admin => 'Admin: Full access & can invite others',
                    FamilyRole.member => 'Member: Share & view space documents',
                    FamilyRole.viewer => 'Viewer: Read-only access to shared docs',
                    FamilyRole.owner => 'Owner: Full space control',
                  },
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark
                          ? AppColors.darkPrimary
                          : AppColors.lightPrimary,
                      foregroundColor:
                          isDark ? AppColors.darkBackground : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: (isSuccess && matchedUser != null && !isSending)
                        ? () async {
                            setSheetState(() => isSending = true);
                            try {
                              final targetEmail = emailController.text.trim();
                              await ref
                                  .read(familyControllerProvider.notifier)
                                  .sendInvitation(
                                    recipientEmail: targetEmail,
                                    role: selectedRole,
                                  );
                              if (sheetCtx.mounted) {
                                Navigator.pop(sheetCtx);
                              }
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Invitation sent to ${matchedUser!.effectiveDisplayName} ($targetEmail)!',
                                  ),
                                  backgroundColor: const Color(0xFF10B981),
                                ),
                              );
                            } catch (e) {
                              setSheetState(() {
                                isSending = false;
                                statusMessage = e
                                    .toString()
                                    .replaceFirst('FormatException: ', '');
                                isSuccess = false;
                              });
                            }
                          }
                        : null,
                    child: isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Send Invitation'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

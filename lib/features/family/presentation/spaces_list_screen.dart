import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../../documents/presentation/controllers/documents_controller.dart';
import '../domain/entities/family_space.dart';
import 'controllers/family_controller.dart';
import 'space_dialogs.dart';
import 'widgets/space_group_card.dart';

/// Main Spaces tab: WhatsApp-style group list with collapsible invitations banner.
class SpacesListScreen extends ConsumerStatefulWidget {
  const SpacesListScreen({super.key});

  @override
  ConsumerState<SpacesListScreen> createState() => _SpacesListScreenState();
}

class _SpacesListScreenState extends ConsumerState<SpacesListScreen> {
  bool _invitesExpanded = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(familyControllerProvider);
    final currentUid =
        ref.watch(familyControllerProvider.notifier).currentUserUid;

    final sortedSpaces = List<FamilySpace>.from(state.spaces)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shared Spaces'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Spaces & Invitations',
            onPressed: () async {
              await ref.read(familyControllerProvider.notifier).loadFamily();
              await ref
                  .read(documentsControllerProvider.notifier)
                  .loadDocuments();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Refreshed spaces, invitations & shared docs'),
                    duration: Duration(seconds: 1),
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.group_add_outlined),
            tooltip: 'Create New Space',
            onPressed: () => showCreateSpaceDialog(context, ref),
          ),
        ],
      ),
      floatingActionButton: sortedSpaces.isNotEmpty
          ? FloatingActionButton(
              tooltip: 'Create Shared Space',
              onPressed: () => showCreateSpaceDialog(context, ref),
              child: const Icon(Icons.add_rounded),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(familyControllerProvider.notifier).loadFamily();
          await ref
              .read(documentsControllerProvider.notifier)
              .loadDocuments();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.standard,
            AppSpacing.compact,
            AppSpacing.standard,
            88,
          ),
          children: [
            // Quiet Privacy Notice
            VaultSurface(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 19,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Members can decrypt only documents you explicitly share with them. Personal vault files remain private.',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.standard),

            // Collapsible Incoming Invitations Banner
            if (state.incomingInvitations.isNotEmpty) ...[
              VaultSurface(
                backgroundColor:
                    (isDark ? AppColors.darkSuccess : AppColors.lightSuccess)
                        .withAlpha(isDark ? 20 : 12),
                borderColor:
                    (isDark ? AppColors.darkSuccess : AppColors.lightSuccess)
                        .withAlpha(70),
                padding: const EdgeInsets.all(AppSpacing.standard),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => setState(
                        () => _invitesExpanded = !_invitesExpanded,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.mark_email_unread_outlined,
                            size: 19,
                            color: isDark
                                ? AppColors.darkSuccess
                                : AppColors.lightSuccess,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Space Invitation (${state.incomingInvitations.length})',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: isDark
                                    ? AppColors.darkSuccess
                                    : AppColors.lightSuccess,
                              ),
                            ),
                          ),
                          Icon(
                            _invitesExpanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: isDark
                                ? AppColors.darkSuccess
                                : AppColors.lightSuccess,
                          ),
                        ],
                      ),
                    ),
                    if (_invitesExpanded) ...[
                      const SizedBox(height: 12),
                      for (
                        int i = 0;
                        i < state.incomingInvitations.length;
                        i++
                      ) ...[
                        if (i > 0) const VaultHairlineDivider(),
                        if (i > 0) const SizedBox(height: 12),
                        Builder(
                          builder: (context) {
                            final inv = state.incomingInvitations[i];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Invited to "${inv.familyName}"',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'By ${inv.inviterDisplayName} (${inv.inviterEmail}) • ${inv.role.name.toUpperCase()}',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: () async {
                                        await ref
                                            .read(
                                              familyControllerProvider.notifier,
                                            )
                                            .declineInvitation(
                                              inv.invitationId,
                                            );
                                      },
                                      child: const Text('Decline'),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: isDark
                                            ? AppColors.darkSuccess
                                            : AppColors.lightSuccess,
                                        foregroundColor: isDark
                                            ? AppColors.darkBackground
                                            : Colors.white,
                                        minimumSize: const Size(88, 38),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.check_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Accept & Join'),
                                      onPressed: () async {
                                        await ref
                                            .read(
                                              familyControllerProvider.notifier,
                                            )
                                            .acceptInvitation(inv.invitationId);
                                        ref
                                            .read(
                                              documentsControllerProvider
                                                  .notifier,
                                            )
                                            .loadDocuments();
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Joined "${inv.familyName}" successfully!',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.standard),
            ],

            if (state.isLoading && sortedSpaces.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (sortedSpaces.isEmpty)
              VaultSurface(
                padding: const EdgeInsets.all(AppSpacing.large),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.workspaces_outline,
                          size: 26,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.standard),
                      Text(
                        'Create a Shared Space',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Collaborate securely with classmates, teams, clients, or family without exposing your personal vault.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.standard),
                      const Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _AudiencePill(
                            label: 'Students',
                            icon: Icons.school_outlined,
                          ),
                          _AudiencePill(
                            label: 'Professionals',
                            icon: Icons.work_outline,
                          ),
                          _AudiencePill(
                            label: 'Teams',
                            icon: Icons.groups_outlined,
                          ),
                          _AudiencePill(
                            label: 'Family',
                            icon: Icons.home_outlined,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.section),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.add_rounded, size: 19),
                        label: const Text('Create Shared Space'),
                        onPressed: () => showCreateSpaceDialog(context, ref),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              VaultSectionLabel('MY SPACES (${sortedSpaces.length})'),
              const SizedBox(height: 8),
              for (int i = 0; i < sortedSpaces.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                SpaceGroupCard(
                  space: sortedSpaces[i],
                  isOwner: sortedSpaces[i].ownerUid == currentUid,
                  isActive:
                      sortedSpaces[i].familyId == state.family?.familyId,
                  onTap: () => context.go('/space/${sortedSpaces[i].familyId}'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _AudiencePill extends StatelessWidget {
  final String label;
  final IconData icon;

  const _AudiencePill({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceVariant
            : AppColors.lightSurfaceVariant,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: isDark ? AppColors.darkSecondary : AppColors.lightSecondary,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

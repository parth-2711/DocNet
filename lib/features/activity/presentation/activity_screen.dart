import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../domain/entities/activity_event.dart';
import 'controllers/activity_controller.dart';

/// Activity Screen with clean grouped audit timeline and restrained semantic markers.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(activityControllerProvider);
    final filteredEvents = state.filteredEvents;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity Log'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            tooltip: 'Refresh',
            onPressed: () {
              ref.read(activityControllerProvider.notifier).loadEvents();
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.standard,
              vertical: AppSpacing.compact,
            ),
            child: Row(
              children: [
                _buildFilterChip(context, ref, 'All', state.filter),
                _buildFilterChip(context, ref, 'Documents', state.filter),
                _buildFilterChip(context, ref, 'Sharing', state.filter),
                _buildFilterChip(context, ref, 'Spaces', state.filter),
                _buildFilterChip(context, ref, 'Security', state.filter),
              ],
            ),
          ),
          const VaultHairlineDivider(),

          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredEvents.isEmpty
                ? _buildEmptyState(context, state.filter, isDark)
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.standard),
                    child: VaultSurface(
                      child: Column(
                        children: [
                          for (int i = 0; i < filteredEvents.length; i++) ...[
                            if (i > 0) const VaultHairlineDivider(indent: 64),
                            _buildActivityRow(
                              context,
                              filteredEvents[i],
                              isDark,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    WidgetRef ref,
    String label,
    String currentFilter,
  ) {
    final isSelected = currentFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.compact),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) {
          ref.read(activityControllerProvider.notifier).setFilter(label);
        },
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    String currentFilter,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final filterText = currentFilter == 'All'
        ? 'No security or vault events recorded yet.'
        : 'No events under the "$currentFilter" category.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.large),
        child: VaultSurface(
          padding: const EdgeInsets.all(AppSpacing.large),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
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
                    Icons.history_toggle_off_rounded,
                    size: 26,
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.standard),
                Text('No Activity Found', style: theme.textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  filterText,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActivityRow(
    BuildContext context,
    ActivityEvent event,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final iconData = _getEventIcon(event.eventType);
    final iconColor = _getEventColor(event.eventType, isDark);
    final formattedTime = DateFormat(
      'MMM d, y • h:mm a',
    ).format(event.timestamp.toLocal());

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceVariant
                  : AppColors.lightSurfaceVariant,
              borderRadius: AppRadius.smallBorderRadius,
            ),
            child: Icon(iconData, color: iconColor, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.summary,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      formattedTime,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (event.targetDocumentId != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          'Doc ${event.targetDocumentId!.substring(0, event.targetDocumentId!.length > 6 ? 6 : event.targetDocumentId!.length)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 10,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _getEventIcon(ActivityEventType type) {
    switch (type) {
      case ActivityEventType.documentCreated:
        return Icons.upload_file_outlined;
      case ActivityEventType.documentReplaced:
        return Icons.update_outlined;
      case ActivityEventType.documentDeleted:
        return Icons.delete_outline;
      case ActivityEventType.documentRestored:
        return Icons.restore_page_outlined;
      case ActivityEventType.documentExported:
        return Icons.file_download_outlined;
      case ActivityEventType.shareGranted:
        return Icons.share_outlined;
      case ActivityEventType.shareRevoked:
        return Icons.person_remove_outlined;
      case ActivityEventType.familyCreated:
        return Icons.workspaces_outline;
      case ActivityEventType.familyInvitationSent:
        return Icons.mail_outline;
      case ActivityEventType.familyMemberJoined:
        return Icons.person_add_alt_1_outlined;
      case ActivityEventType.familyMemberRemoved:
        return Icons.group_remove_outlined;
      case ActivityEventType.familyRoleUpdated:
        return Icons.admin_panel_settings_outlined;
      case ActivityEventType.recoveryPhraseGenerated:
      case ActivityEventType.recoveryPhraseVerified:
        return Icons.vpn_key_outlined;
      case ActivityEventType.deviceEnrolled:
      case ActivityEventType.deviceRevoked:
        return Icons.devices_outlined;
      case ActivityEventType.signIn:
      case ActivityEventType.signOut:
        return Icons.lock_outline;
    }
  }

  Color _getEventColor(ActivityEventType type, bool isDark) {
    switch (type) {
      case ActivityEventType.documentDeleted:
      case ActivityEventType.deviceRevoked:
      case ActivityEventType.familyMemberRemoved:
      case ActivityEventType.shareRevoked:
        return isDark ? AppColors.darkError : AppColors.lightError;
      case ActivityEventType.shareGranted:
      case ActivityEventType.documentExported:
      case ActivityEventType.familyCreated:
      case ActivityEventType.familyInvitationSent:
      case ActivityEventType.familyMemberJoined:
      case ActivityEventType.familyRoleUpdated:
        return isDark ? AppColors.darkSecondary : AppColors.lightSecondary;
      default:
        return isDark
            ? AppColors.darkTextPrimary
            : AppColors.lightTextPrimary;
    }
  }
}

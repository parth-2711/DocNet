import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../domain/entities/device_record.dart';
import 'controllers/device_controller.dart';

/// Device Management Screen matching PRD.md Section 6.11 (DEVICE-001 through DEVICE-007).
class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  void _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    DeviceRecord device,
  ) {
    final controller = TextEditingController(text: device.deviceLabel);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Rename Device'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Device Label'),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                ref
                    .read(deviceControllerProvider.notifier)
                    .renameDevice(device.deviceId, newName);
              }
              Navigator.pop(dialogCtx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showRevokeDialog(
    BuildContext context,
    WidgetRef ref,
    DeviceRecord device,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Revoke Device Access?'),
        content: Text(
          'Are you sure you want to revoke "${device.deviceLabel}"? '
          'This device will immediately lose access to sync and key unwrapping.\n\n'
          'Note: Revocation cannot remotely erase files previously exported outside the app.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightError,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              ref
                  .read(deviceControllerProvider.notifier)
                  .revokeDevice(device.deviceId);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Revoke Device'),
          ),
        ],
      ),
    );
  }

  void _showRevokeAllDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Revoke All Other Devices?'),
        content: const Text(
          'All other sessions and devices except this current device will be revoked.\n\n'
          'Revocation cannot remotely erase files previously exported outside the app.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.lightError,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              ref
                  .read(deviceControllerProvider.notifier)
                  .revokeAllOtherDevices();
              Navigator.pop(dialogCtx);
            },
            child: const Text('Revoke Others'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final state = ref.watch(deviceControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Device Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 22),
            tooltip: 'Refresh',
            onPressed: () {
              ref.read(deviceControllerProvider.notifier).loadDevices();
            },
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.standard),
              children: [
                VaultSurface(
                  backgroundColor:
                      (isDark ? AppColors.darkWarning : AppColors.lightWarning)
                          .withAlpha(16),
                  borderColor:
                      (isDark ? AppColors.darkWarning : AppColors.lightWarning)
                          .withAlpha(65),
                  padding: const EdgeInsets.all(AppSpacing.standard),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: isDark
                            ? AppColors.darkWarning
                            : AppColors.lightWarning,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Revoking device authorization prevents future key unwrapping and sync. '
                          'However, revocation cannot remotely erase unencrypted files previously exported outside DocNet.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.section),

                VaultSectionLabel('AUTHORIZED DEVICES (${state.devices.length})'),

                if (state.devices.isNotEmpty)
                  VaultSurface(
                    child: Column(
                      children: [
                        for (int i = 0; i < state.devices.length; i++) ...[
                          if (i > 0) const VaultHairlineDivider(indent: 64),
                          _buildDeviceRow(
                            context,
                            ref,
                            state.devices[i],
                            state.devices[i].deviceId == state.currentDeviceId,
                            isDark,
                          ),
                        ],
                      ],
                    ),
                  ),

                const SizedBox(height: AppSpacing.large),

                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark
                        ? AppColors.darkError
                        : AppColors.lightError,
                    side: BorderSide(
                      color:
                          (isDark ? AppColors.darkError : AppColors.lightError)
                              .withAlpha(120),
                    ),
                  ),
                  icon: const Icon(Icons.phonelink_erase_outlined, size: 19),
                  label: const Text('Revoke All Other Devices'),
                  onPressed: () => _showRevokeAllDialog(context, ref),
                ),
              ],
            ),
    );
  }

  Widget _buildDeviceRow(
    BuildContext context,
    WidgetRef ref,
    DeviceRecord device,
    bool isCurrent,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final isRevoked = device.status == 'revoked';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isRevoked
              ? (isDark ? AppColors.darkError : AppColors.lightError)
                    .withAlpha(24)
              : (isDark
                    ? AppColors.darkSurfaceVariant
                    : AppColors.lightSurfaceVariant),
          borderRadius: AppRadius.smallBorderRadius,
        ),
        child: Icon(
          device.platform.toLowerCase().contains('windows')
              ? Icons.laptop_outlined
              : Icons.smartphone_outlined,
          size: 20,
          color: isRevoked
              ? (isDark ? AppColors.darkError : AppColors.lightError)
              : theme.colorScheme.onSurface,
        ),
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              device.deviceLabel,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                decoration: isRevoked ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          if (isCurrent) ...[
            const SizedBox(width: 8),
            VaultPillBadge(
              label: 'This Device',
              color: theme.colorScheme.secondary,
            ),
          ],
          if (isRevoked) ...[
            const SizedBox(width: 8),
            VaultPillBadge(
              label: 'Revoked',
              color: isDark ? AppColors.darkError : AppColors.lightError,
            ),
          ],
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(
          '${device.platform} • v${device.appVersion} • Enrolled ${DateFormat('MMM d, y').format(device.enrolledAt.toLocal())}',
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
        ),
      ),
      trailing: isRevoked
          ? null
          : PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded, size: 20),
              onSelected: (val) {
                if (val == 'rename') {
                  _showRenameDialog(context, ref, device);
                } else if (val == 'revoke') {
                  _showRevokeDialog(context, ref, device);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'rename', child: Text('Rename')),
                if (!isCurrent)
                  const PopupMenuItem(
                    value: 'revoke',
                    child: Text(
                      'Revoke Access',
                      style: TextStyle(color: AppColors.lightError),
                    ),
                  ),
              ],
            ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/vault_ui.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/app_lock_controller.dart';

/// Full-screen biometric lock screen with quiet, high-trust architectural styling.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen> {
  @override
  void initState() {
    super.initState();
    final isTest = Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    if (!isTest) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(appLockProvider.notifier).authenticate();
        }
      });
    }
  }

  void _showSignOutConfirmDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Sign Out of DocNet?'),
        content: const Text(
          'Signing out will clear the current active session. You will need your account password to sign back in.',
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
              Navigator.pop(dialogCtx);
              ref.read(authControllerProvider.notifier).signOut();
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final lockState = ref.watch(appLockProvider);
    final authState = ref.watch(authControllerProvider);
    final profile = authState.userProfile;
    final displayName = profile?.effectiveDisplayName ?? 'User';

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.large,
                vertical: AppSpacing.standard,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: VaultSurface(
                  padding: const EdgeInsets.all(AppSpacing.large),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceVariant
                                : AppColors.lightSurfaceVariant,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.darkOutline
                                  : AppColors.lightOutline,
                            ),
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 28,
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.lightPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.section),

                      Text(
                        'DocNet Locked',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),

                      Text(
                        'Welcome back, $displayName. Authenticate with biometrics or device PIN to unlock.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.large),

                      if (lockState.errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (isDark
                                        ? AppColors.darkError
                                        : AppColors.lightError)
                                    .withAlpha(20),
                            borderRadius: AppRadius.smallBorderRadius,
                            border: Border.all(
                              color:
                                  (isDark
                                          ? AppColors.darkError
                                          : AppColors.lightError)
                                      .withAlpha(65),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                color: isDark
                                    ? AppColors.darkError
                                    : AppColors.lightError,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  lockState.errorMessage!,
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.darkError
                                        : AppColors.lightError,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.standard),
                      ],

                      ElevatedButton.icon(
                        key: const ValueKey('app_lock_unlock_btn'),
                        icon: lockState.isAuthenticating
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: isDark
                                      ? AppColors.darkBackground
                                      : Colors.white,
                                ),
                              )
                            : const Icon(Icons.fingerprint_rounded, size: 22),
                        label: Text(
                          lockState.isAuthenticating
                              ? 'Authenticating...'
                              : 'Unlock Vault',
                        ),
                        onPressed: lockState.isAuthenticating
                            ? null
                            : () {
                                ref
                                    .read(appLockProvider.notifier)
                                    .authenticate();
                              },
                      ),
                      const SizedBox(height: AppSpacing.small),

                      TextButton(
                        onPressed: _showSignOutConfirmDialog,
                        child: Text(
                          'Switch Account or Sign Out',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

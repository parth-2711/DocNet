import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/vault_ui.dart';
import '../../activity/domain/entities/activity_event.dart';
import '../../activity/presentation/controllers/activity_controller.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../domain/services/recovery_key_service.dart';

/// Key and Recovery Onboarding Screen matching PRD.md KEY-001, KEY-002, KEY-003.
class RecoverySetupScreen extends ConsumerStatefulWidget {
  const RecoverySetupScreen({super.key});

  @override
  ConsumerState<RecoverySetupScreen> createState() =>
      _RecoverySetupScreenState();
}

class _RecoverySetupScreenState extends ConsumerState<RecoverySetupScreen> {
  final RecoveryKeyService _recoveryService = RecoveryKeyService();
  String? _generatedPhrase;
  bool _confirmedSaved = false;

  @override
  void initState() {
    super.initState();
    _generatedPhrase = _recoveryService.generateRecoveryPhrase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final words = _generatedPhrase?.split(' ') ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text('Setup Vault Recovery')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.standard),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                VaultSurface(
                  backgroundColor:
                      (isDark ? AppColors.darkWarning : AppColors.lightWarning)
                          .withAlpha(18),
                  borderColor:
                      (isDark ? AppColors.darkWarning : AppColors.lightWarning)
                          .withAlpha(70),
                  padding: const EdgeInsets.all(AppSpacing.standard),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: isDark
                            ? AppColors.darkWarning
                            : AppColors.lightWarning,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'DocNet uses zero-knowledge encryption. If you lose all your devices and your recovery secret, encrypted documents cannot be restored by support.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isDark
                                ? AppColors.darkWarning
                                : AppColors.lightWarning,
                            fontWeight: FontWeight.w500,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.large),

                Text(
                  'Your Master Recovery Phrase',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'Write down these 12 words in exact order and store them safely offline.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.standard),

                VaultSurface(
                  padding: const EdgeInsets.all(AppSpacing.standard),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          childAspectRatio: 2.5,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: words.length,
                    itemBuilder: (context, index) {
                      return Container(
                        alignment: Alignment.centerLeft,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceVariant
                              : AppColors.lightSurfaceVariant,
                          borderRadius: AppRadius.smallBorderRadius,
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkOutline
                                : AppColors.lightOutline,
                          ),
                        ),
                        child: Text(
                          '${index + 1}. ${words[index]}',
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.standard),

                VaultSurface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  child: CheckboxListTile(
                    value: _confirmedSaved,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'I have recorded my 12-word recovery phrase safely.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {
                        _confirmedSaved = val ?? false;
                      });
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.large),

                ElevatedButton.icon(
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
                  label: const Text('Complete Vault Setup'),
                  onPressed: _confirmedSaved
                      ? () async {
                          final auth = ref.read(authControllerProvider);
                          final uid = auth.userProfile?.uid ?? 'local-user';
                          await ref
                              .read(activityRepositoryProvider)
                              .logEvent(
                                ActivityEvent(
                                  activityId: const Uuid().v4(),
                                  actorUid: uid,
                                  eventType:
                                      ActivityEventType.recoveryPhraseVerified,
                                  summary:
                                      '12-word recovery phrase confirmed and stored',
                                  timestamp: DateTime.now().toUtc(),
                                ),
                              );
                          await ref
                              .read(authControllerProvider.notifier)
                              .completeOnboarding();
                        }
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

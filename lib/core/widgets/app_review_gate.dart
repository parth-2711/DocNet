import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/in_app_review_service.dart';
import '../theme/app_colors.dart';

/// Prompts the user for an app review at most once per day until they submit
/// a review (or mark "Already Reviewed"), after which it never asks again.
class AppReviewGate extends ConsumerStatefulWidget {
  final Widget child;
  final bool autoPromptInTests;

  const AppReviewGate({
    super.key,
    required this.child,
    this.autoPromptInTests = false,
  });

  @override
  ConsumerState<AppReviewGate> createState() => _AppReviewGateState();
}

class _AppReviewGateState extends ConsumerState<AppReviewGate> {
  bool _dialogShownThisSession = false;

  static bool get _isTestEnvironment =>
      Platform.environment.containsKey('FLUTTER_TEST') ||
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool get _shouldAutoPrompt =>
      !_isTestEnvironment || widget.autoPromptInTests;

  @override
  void initState() {
    super.initState();
    if (_shouldAutoPrompt) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(appReviewControllerProvider.notifier)
            .evaluatePromptEligibility();
      });
    }
  }

  Future<void> _showReviewDialog() async {
    if (_dialogShownThisSession || !mounted) return;
    _dialogShownThisSession = true;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final notifier = ref.read(appReviewControllerProvider.notifier);

    final action = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withAlpha(28),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.star_rounded,
                color: Color(0xFFD97706),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Enjoying DocNet?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        content: Text(
          'Your feedback helps us keep DocNet fast, private, and reliable. Would you like to leave a quick review?',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'already'),
            child: const Text('Already Reviewed'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, 'later'),
            child: const Text('Maybe Later'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogCtx, 'rate'),
            icon: const Icon(Icons.rate_review_outlined, size: 17),
            label: const Text('Rate Now'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    switch (action) {
      case 'rate':
        await notifier.submitReview();
        break;
      case 'already':
        await notifier.markAlreadyReviewed();
        break;
      case 'later':
      default:
        await notifier.markPromptDismissed();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_shouldAutoPrompt) {
      ref.listen<AppReviewState>(appReviewControllerProvider, (prev, next) {
        if (next.shouldShowPrompt && !_dialogShownThisSession) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _showReviewDialog();
          });
        }
      });
    }

    return widget.child;
  }
}

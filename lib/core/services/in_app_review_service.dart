import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';

import '../logging/app_logger.dart';
import '../storage/local_vault_storage_service.dart';

/// Abstraction over platform In-App Review APIs for clean testing and desktop safety.
abstract class AppReviewClient {
  Future<bool> isAvailable();
  Future<void> requestReview();
  Future<void> openStoreListing();
}

class StoreAppReviewClient implements AppReviewClient {
  const StoreAppReviewClient();

  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();

  @override
  Future<void> requestReview() => InAppReview.instance.requestReview();

  @override
  Future<void> openStoreListing() => InAppReview.instance.openStoreListing();
}

class AppReviewState {
  final bool hasReviewed;
  final DateTime? lastPromptedAt;
  final bool shouldShowPrompt;
  final bool isLoaded;

  const AppReviewState({
    this.hasReviewed = false,
    this.lastPromptedAt,
    this.shouldShowPrompt = false,
    this.isLoaded = false,
  });

  AppReviewState copyWith({
    bool? hasReviewed,
    DateTime? lastPromptedAt,
    bool? shouldShowPrompt,
    bool? isLoaded,
  }) {
    return AppReviewState(
      hasReviewed: hasReviewed ?? this.hasReviewed,
      lastPromptedAt: lastPromptedAt ?? this.lastPromptedAt,
      shouldShowPrompt: shouldShowPrompt ?? this.shouldShowPrompt,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

/// Manages in-app review prompt eligibility:
/// - If the user has already given a review, never prompts again.
/// - Otherwise, prompts at most once per day (every 24 hours).
class AppReviewController extends StateNotifier<AppReviewState> {
  static const String storageKey = 'app_review_prefs';
  static const Duration promptCooldown = Duration(hours: 24);

  final AppReviewClient _client;
  final LocalVaultStorageService _storageService;
  final DateTime Function() _now;
  final bool? _isSupportedOverride;

  AppReviewController({
    required this._client,
    required this._storageService,
    DateTime Function()? now,
    this._isSupportedOverride,
  }) : _now = now ?? (() => DateTime.now().toUtc()),
       super(const AppReviewState());

  bool get isSupportedPlatform =>
      _isSupportedOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  Future<void> _savePrefs({
    required bool hasReviewed,
    DateTime? lastPromptedAt,
  }) async {
    try {
      await _storageService.saveJson(storageKey, {
        'hasReviewed': hasReviewed,
        'lastPromptedAt': lastPromptedAt?.toIso8601String(),
      });
    } catch (e) {
      AppLogger.debug('InAppReview', 'Failed to persist review prefs: $e');
    }
  }

  /// Loads persisted review preferences and determines whether to show the
  /// review prompt right now (never if reviewed; at most once per 24 hours).
  Future<void> evaluatePromptEligibility() async {
    bool hasReviewed = false;
    DateTime? lastPromptedAt;

    try {
      final raw = await _storageService.readJson(storageKey);
      if (raw is Map<String, dynamic>) {
        hasReviewed = raw['hasReviewed'] as bool? ?? false;
        final rawDate = raw['lastPromptedAt'] as String?;
        if (rawDate != null && rawDate.isNotEmpty) {
          lastPromptedAt = DateTime.tryParse(rawDate)?.toUtc();
        }
      }
    } catch (e) {
      AppLogger.debug('InAppReview', 'Failed to read review prefs: $e');
    }

    final current = _now().toUtc();
    final eligible = !hasReviewed &&
        (lastPromptedAt == null ||
            current.difference(lastPromptedAt) >= promptCooldown);

    state = AppReviewState(
      hasReviewed: hasReviewed,
      lastPromptedAt: lastPromptedAt,
      shouldShowPrompt: eligible,
      isLoaded: true,
    );
  }

  /// Records that the user dismissed or postponed the review prompt so they
  /// will not be asked again for at least 24 hours.
  Future<void> markPromptDismissed() async {
    final now = _now().toUtc();
    state = state.copyWith(
      lastPromptedAt: now,
      shouldShowPrompt: false,
      isLoaded: true,
    );
    await _savePrefs(hasReviewed: state.hasReviewed, lastPromptedAt: now);
  }

  /// Marks the user as having reviewed the app (so we never ask again) and
  /// launches the native in-app review sheet (or store listing fallback).
  Future<void> submitReview() async {
    final now = _now().toUtc();
    state = AppReviewState(
      hasReviewed: true,
      lastPromptedAt: now,
      shouldShowPrompt: false,
      isLoaded: true,
    );
    await _savePrefs(hasReviewed: true, lastPromptedAt: now);

    if (!isSupportedPlatform) return;

    try {
      final available = await _client.isAvailable();
      if (available) {
        await _client.requestReview();
      } else {
        await _client.openStoreListing();
      }
    } on MissingPluginException {
      // Expected in tests or unsupported environments.
    } on PlatformException catch (e) {
      AppLogger.warn(
        'InAppReview',
        'In-app review failed (${e.code}): ${e.message}',
      );
    } catch (e) {
      AppLogger.debug('InAppReview', 'Unexpected in-app review error: $e');
    }
  }

  /// Marks that the user already submitted a review so they are never prompted again.
  Future<void> markAlreadyReviewed() async {
    final now = _now().toUtc();
    state = AppReviewState(
      hasReviewed: true,
      lastPromptedAt: now,
      shouldShowPrompt: false,
      isLoaded: true,
    );
    await _savePrefs(hasReviewed: true, lastPromptedAt: now);
  }
}

final appReviewClientProvider = Provider<AppReviewClient>(
  (ref) => const StoreAppReviewClient(),
);

final appReviewControllerProvider =
    StateNotifierProvider<AppReviewController, AppReviewState>((ref) {
      return AppReviewController(
        client: ref.watch(appReviewClientProvider),
        storageService: ref.watch(localVaultStorageServiceProvider),
      );
    });

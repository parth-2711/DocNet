import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:docnet/core/services/in_app_review_service.dart';
import 'package:docnet/core/storage/local_vault_storage_service.dart';
import 'package:docnet/core/widgets/app_review_gate.dart';

class _FakeAppReviewClient implements AppReviewClient {
  bool available;
  int requestReviewCalls = 0;
  int openStoreListingCalls = 0;

  _FakeAppReviewClient({this.available = true});

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> requestReview() async {
    requestReviewCalls++;
  }

  @override
  Future<void> openStoreListing() async {
    openStoreListingCalls++;
  }
}

class _FakeStorageService extends LocalVaultStorageService {
  final Map<String, dynamic> store = {};

  @override
  Future<dynamic> readJson(String name) async => store[name];

  @override
  Future<void> saveJson(String name, dynamic data) async {
    store[name] = data;
  }
}

void main() {
  group('AppReviewController Tests', () {
    test(
      'Prompts at most once per day when not reviewed, and never after review',
      () async {
        var fakeNow = DateTime.utc(2026, 11, 30, 10, 0);
        final client = _FakeAppReviewClient(available: true);
        final storage = _FakeStorageService();

        final controller = AppReviewController(
          client: client,
          storageService: storage,
          now: () => fakeNow,
          isSupportedOverride: true,
        );

        // 1. First time: eligible
        await controller.evaluatePromptEligibility();
        expect(controller.state.shouldShowPrompt, isTrue);
        expect(controller.state.hasReviewed, isFalse);

        // 2. Dismissed ("Maybe Later") -> not eligible within 24h
        await controller.markPromptDismissed();
        expect(controller.state.shouldShowPrompt, isFalse);

        fakeNow = fakeNow.add(const Duration(hours: 12));
        await controller.evaluatePromptEligibility();
        expect(controller.state.shouldShowPrompt, isFalse);

        // 3. After 24h -> eligible again (once a day)
        fakeNow = fakeNow.add(const Duration(hours: 12));
        await controller.evaluatePromptEligibility();
        expect(controller.state.shouldShowPrompt, isTrue);

        // 4. User submits review -> calls native API and never prompts again
        await controller.submitReview();
        expect(client.requestReviewCalls, 1);
        expect(controller.state.hasReviewed, isTrue);
        expect(controller.state.shouldShowPrompt, isFalse);

        fakeNow = fakeNow.add(const Duration(days: 30));
        await controller.evaluatePromptEligibility();
        expect(controller.state.shouldShowPrompt, isFalse);
      },
    );

    test('markAlreadyReviewed permanently suppresses future prompts', () async {
      var fakeNow = DateTime.utc(2026, 11, 30, 10, 0);
      final client = _FakeAppReviewClient();
      final storage = _FakeStorageService();

      final controller = AppReviewController(
        client: client,
        storageService: storage,
        now: () => fakeNow,
        isSupportedOverride: true,
      );

      await controller.evaluatePromptEligibility();
      expect(controller.state.shouldShowPrompt, isTrue);

      await controller.markAlreadyReviewed();
      expect(controller.state.hasReviewed, isTrue);
      expect(controller.state.shouldShowPrompt, isFalse);

      fakeNow = fakeNow.add(const Duration(days: 10));
      await controller.evaluatePromptEligibility();
      expect(controller.state.shouldShowPrompt, isFalse);
      expect(client.requestReviewCalls, 0);
    });
  });

  group('AppReviewGate Widget Tests', () {
    testWidgets('Shows review dialog when eligible and handles Rate Now', (
      tester,
    ) async {
      final client = _FakeAppReviewClient(available: true);
      final storage = _FakeStorageService();
      final controller = AppReviewController(
        client: client,
        storageService: storage,
        isSupportedOverride: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appReviewControllerProvider.overrideWith((ref) => controller),
          ],
          child: const MaterialApp(
            home: AppReviewGate(
              autoPromptInTests: true,
              child: Scaffold(body: Text('Home Content')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Enjoying DocNet?'), findsOneWidget);
      expect(find.text('Rate Now'), findsOneWidget);
      expect(find.text('Maybe Later'), findsOneWidget);

      await tester.tap(find.text('Rate Now'));
      await tester.pumpAndSettle();

      expect(client.requestReviewCalls, 1);
      expect(controller.state.hasReviewed, isTrue);
      expect(find.text('Enjoying DocNet?'), findsNothing);
    });
  });
}

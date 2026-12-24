import "package:flutter/foundation.dart";
import "package:parable_bloom/features/appearance/application/appearance_providers.dart";
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:parable_bloom/core/providers/settings_providers.dart';
import 'package:parable_bloom/core/routes/app_router.dart';
import 'package:parable_bloom/features/game/application/providers/camera_providers.dart';
import 'package:parable_bloom/features/game/application/providers/gameplay_state_providers.dart';
import 'package:parable_bloom/features/game/presentation/screens/game_screen.dart';
import 'package:parable_bloom/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture store listing screenshots', (tester) async {
    final originalOnError = FlutterError.onError;
    try {
      await _captureStoreListingScreenshots(
        tester,
        themeMode: AppThemeMode.light,
        suffix: 'light',
      );
      // Stay in this test. A second testWidgets does not see the running app,
      // so the dark pass only returns home and switches theme.
      await _captureStoreListingScreenshots(
        tester,
        themeMode: AppThemeMode.dark,
        suffix: 'dark',
        launchApp: false,
      );
      for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
        await _captureStoreListingScreenshots(
          tester,
          themeMode: mode,
          suffix: "christmas_${mode.name}",
          launchApp: false,
          christmas: true,
        );
      }
    } finally {
      FlutterError.onError = originalOnError;
    }
  });
}

/// Captures the full Play Store screenshot set for one theme.
///
/// Scenes (in order):
///   01_home         — Garden home with "Play Level" CTA
///   02_gameplay     — Mid-puzzle board with vines (~1/3 cleared)
///   03_win          — Level Complete celebration overlay
///   04_journal      — Scripture journal with unlocked entries
///   05_settings     — Settings screen showing the Theme toggle
///   06_tutorial     — Tutorial walkthrough screen
///
/// Christmas passes capture only the seasonal home and Evergreen board.
Future<void> _captureStoreListingScreenshots(
  WidgetTester tester, {
  required AppThemeMode themeMode,
  required String suffix,
  bool christmas = false,
  bool launchApp = true,
}) async {
  if (launchApp) {
    await app.main();
    // Use bounded pumping instead of pumpAndSettle because Flame keeps ticking.
    await _pumpFor(tester, const Duration(seconds: 6));
  }

  final playButton = find.textContaining('Play Level');
  expect(playButton, findsOneWidget);

  final rootContainer = ProviderScope.containerOf(tester.element(playButton));
  if (christmas) {
    await rootContainer
        .read(appearanceSelectionProvider.notifier)
        .setSelection("christmas");
  } else if (themeMode == AppThemeMode.dark) {
    await rootContainer
        .read(vineSkinByPackProvider.notifier)
        .setSkin("garden", "ethereal");
  }
  await rootContainer.read(themeModeProvider.notifier).setThemeMode(themeMode);
  await _pumpFor(tester, const Duration(seconds: 1));

  expect(rootContainer.read(resolvedAppearancePackProvider).id,
      christmas ? "christmas" : "garden");

  // ── Scene 1: Home ──
  await _takeScreenshot(tester, '01_home_$suffix');

  // ── Scene 2: Gameplay ──
  // Direct routes avoid stale tooltip pointer handlers across scene changes.
  appRouter.go("/game");
  await tester.pump();
  await _waitForLevelLoaded(tester);

  // Clear ~1/3 of vines so the board reads as mid-puzzle gameplay rather than
  // a fresh or finished level. Leaves at least one vine active so the
  // level-complete overlay is not triggered.
  await _seedMidGameplayVines(tester);

  await _prepareZoomedOutGameplayShot(tester);
  await _takeScreenshot(tester, '02_gameplay_$suffix');

  if (christmas) {
    await _navigateToHome(tester);
    return;
  }

  // ── Scene 3: Win ──
  final gameScreen = find.byType(GameScreen);
  expect(gameScreen, findsOneWidget);

  final gameContainer = ProviderScope.containerOf(tester.element(gameScreen));
  _clearAllVines(gameContainer);
  gameContainer.read(levelCompleteProvider.notifier).setComplete(true);

  // Live frames can cost more than 100 ms. Poll for the card so a slow
  // emulator cannot run through the whole read hold before the capture.
  final clock = Stopwatch()..start();
  while (find.text("Level Complete").evaluate().isEmpty &&
      clock.elapsed < const Duration(seconds: 20)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 600));
  expect(find.text('Level Complete'), findsOneWidget);
  expect(find.byIcon(Icons.celebration), findsNothing);
  await _takeScreenshot(tester, '03_win_$suffix');

  // Allow the win sequence to finish before opening the journal.
  await _pumpFor(tester, const Duration(seconds: 5));

  // ── Scene 4: Journal ──
  await _navigateToHome(tester);
  final journalButton = find.text('Journal');
  expect(journalButton, findsOneWidget);

  appRouter.go("/journal");
  await tester.pump();
  await _pumpFor(tester, const Duration(seconds: 3));

  expect(find.text('The Sower and the Seed'), findsOneWidget);
  await _takeScreenshot(tester, '04_journal_$suffix');

  // ── Scene 5: Settings ──
  await _navigateToHome(tester);
  await _pumpFor(tester, const Duration(seconds: 2));

  final settingsButton = find.text('Settings');
  expect(settingsButton, findsOneWidget);
  appRouter.go("/settings");
  await tester.pump();
  await _pumpFor(tester, const Duration(seconds: 2));

  await _takeScreenshot(tester, '05_settings_$suffix');

  // ── Scene 6: Tutorial ──
  await _navigateToHome(tester);
  await _pumpFor(tester, const Duration(seconds: 2));

  // Home button reads "Play Level" (tutorial already completed in seed data),
  // so navigate directly to the tutorial route.
  appRouter.go('/tutorial');
  await tester.pump();
  await _pumpFor(tester, const Duration(seconds: 3));

  await _takeScreenshot(tester, '06_tutorial_$suffix');
  await _navigateToHome(tester);
}

Future<void> _takeScreenshot(WidgetTester tester, String name) async {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    await IntegrationTestWidgetsFlutterBinding.instance.takeScreenshot(name);
    return;
  }
  // The Android fastlane lane watches logcat for this marker and saves
  // `adb exec-out screencap`. binding.takeScreenshot() hangs on the API 37
  // emulator after the surface is converted to an image.
  //
  // Hold until that capture finishes so the next scene is not grabbed
  // by a screencap that is still catching up.
  debugPrintSynchronously("SCREENSHOT_READY $name");
  await _pumpFor(tester, const Duration(seconds: 3));
}

Future<void> _pumpFor(WidgetTester tester, Duration duration) async {
  final clock = Stopwatch()..start();
  do {
    await tester.pump(const Duration(milliseconds: 100));
  } while (clock.elapsed < duration);
}

void _clearAllVines(ProviderContainer container) {
  final vineIds =
      container.read(vineStatesProvider).keys.toList(growable: false);
  final notifier = container.read(vineStatesProvider.notifier);
  for (final vineId in vineIds) {
    notifier.clearVine(vineId);
  }
}

/// Waits until the game screen has a level loaded with vine states.
///
/// The level loads asynchronously (module registry → mappings → level data),
/// so we poll rather than using a fixed delay.
Future<void> _waitForLevelLoaded(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    final gameScreens = find.byType(GameScreen).evaluate();
    if (gameScreens.isEmpty) continue;
    final container = ProviderScope.containerOf(gameScreens.first);
    final levelData = container.read(currentLevelProvider);
    final vineStates = container.read(vineStatesProvider);
    if (levelData != null && vineStates.isNotEmpty) {
      return;
    }
  }
  throw Exception('Level did not load within timeout for screenshot');
}

/// Clears roughly one third of the active vines so the board reads as
/// "mid-puzzle gameplay" rather than a fresh or finished level.
Future<void> _seedMidGameplayVines(WidgetTester tester) async {
  final gameScreens = find.byType(GameScreen).evaluate();
  if (gameScreens.isEmpty) return;
  final container = ProviderScope.containerOf(gameScreens.first);
  final vineStates = container.read(vineStatesProvider);
  final vineIds = vineStates.keys.toList(growable: false);
  if (vineIds.isEmpty) return;

  final notifier = container.read(vineStatesProvider.notifier);
  final toClear = (vineIds.length / 3).ceil().clamp(1, vineIds.length - 1);
  for (var i = 0; i < toClear; i++) {
    notifier.clearVine(vineIds[i]);
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _navigateToHome(WidgetTester tester) async {
  // Detach before Flame removes the game during widget tree finalization.
  final container = ProviderScope.containerOf(
    tester.element(find.byType(Navigator).first),
    listen: false,
  );
  container.read(gameInstanceProvider.notifier).setGame(null);
  appRouter.go("/");
  await tester.pump();
  await _pumpFor(tester, const Duration(seconds: 1));
}

Future<void> _prepareZoomedOutGameplayShot(WidgetTester tester) async {
  final gameScreen = find.byType(GameScreen);
  expect(gameScreen, findsOneWidget);

  final container = ProviderScope.containerOf(tester.element(gameScreen));

  // The level opens already framed on the whole board. Wait only if a
  // leftover camera move is still running.
  for (var i = 0; i < 20; i++) {
    final cameraState = container.read(cameraStateProvider);
    if (!cameraState.isAnimating) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 100));
  }

  final cameraNotifier = container.read(cameraStateProvider.notifier);
  cameraNotifier.resetToCenter();
  await tester.pump(const Duration(milliseconds: 300));
}

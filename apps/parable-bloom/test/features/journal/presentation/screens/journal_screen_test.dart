import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import "package:parable_bloom/core/constants/animation_timing.dart";
import "package:parable_bloom/features/journal/presentation/widgets/journal_entry_sheet.dart";
import 'package:parable_bloom/core/providers/service_providers.dart';
import 'package:parable_bloom/core/services/analytics_service.dart';
import 'package:parable_bloom/core/services/scripture_service.dart';
import 'package:parable_bloom/features/game/application/providers/progress_providers.dart';
import 'package:parable_bloom/features/game/domain/entities/game_progress.dart';
import 'package:parable_bloom/features/journal/application/providers/journal_providers.dart';
import 'package:parable_bloom/features/journal/domain/entities/journal_theme.dart';
import 'package:parable_bloom/features/journal/presentation/screens/journal_screen.dart';

class _FakeAnalyticsService extends AnalyticsService {
  @override
  Future<void> logScreenView(String screenName) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScriptureService extends ScriptureService {
  @override
  Future<Map<String, String>> loadScripture(String reference,
      {String? translationId, String? preferredTranslationId}) async {
    return {
      'text': 'Now faith is the substance of things hoped for.',
      'reference': reference,
      'translation': 'KJV',
      'didFallback': 'false',
      'fromCache': 'false',
      'requiresDownload': 'false',
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<JournalTheme> testThemes = [
    const JournalTheme(
      id: 'faith',
      name: 'Seeds of Faith',
      description: 'Reflecting upon trust and faith.',
      icon: 'spa',
      passages: [
        JournalPassage(
          id: 'faith_1',
          themeId: 'faith',
          title: 'Faith in Action',
          reference: 'Hebrews 11:1',
          type: 'starter',
          triggerLevel: 'lvl_m01_01',
          reflectionPrompts: ['What does faith mean to you?'],
          defaultContent: 'Understanding faith and trust in God.',
        ),
      ],
    ),
  ];

  Widget createJournalScreen({
    required GameProgress progress,
    String? entry,
    bool reduceMotion = false,
    List<JournalTheme>? themes,
  }) {
    return ProviderScope(
      overrides: [
        analyticsServiceProvider.overrideWithValue(_FakeAnalyticsService()),
        scriptureServiceProvider.overrideWithValue(_FakeScriptureService()),
        gameProgressProvider
            .overrideWith(() => _FakeProgressNotifier(progress)),
        journalThemesProvider
            .overrideWithValue(AsyncValue.data(themes ?? testThemes)),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
              disableAnimations: reduceMotion, size: const Size(800, 600)),
          child: JournalScreen(initialPassageId: entry),
        ),
      ),
    );
  }

  group('JournalScreen Widget Tests', () {
    testWidgets("View in Journal arrives, scrolls, then pauses at the passage",
        (tester) async {
      final passages = List.generate(
          12,
          (i) => JournalPassage(
                id: "p$i",
                themeId: "faith",
                title: "Entry $i",
                reference: "Luke 8:${i + 1}",
                type: "parable",
                triggerLevel: "lvl_m01_01",
                reflectionPrompts: const [],
              ));
      await tester.pumpWidget(createJournalScreen(
        progress: GameProgress.initial().copyWith(
          unlockedScriptureIds: passages.map((p) => p.id).toSet(),
        ),
        entry: "Luke 8:10",
        themes: [
          JournalTheme(
              id: "faith",
              name: "Faith",
              description: "",
              icon: "spa",
              passages: passages)
        ],
      ));
      final scroll =
          tester.state<ScrollableState>(find.byType(Scrollable).first).position;
      expect(scroll.pixels, 0);
      await tester.pump(AnimationTiming.journalArrival);
      await tester.pump(AnimationTiming.journalScroll ~/ 2);
      final halfway = scroll.pixels;
      expect(halfway, greaterThan(0));
      await tester.pump(AnimationTiming.journalScroll ~/ 2);
      // Let the scroll activity finish on the next display frame.
      await tester.pump(const Duration(milliseconds: 16));
      expect(scroll.pixels, greaterThan(halfway));
      await tester.pump(AnimationTiming.journalSettle ~/ 2);
      expect(find.byType(JournalEntrySheet), findsNothing);
      await tester.pump(AnimationTiming.journalSettle ~/ 2);
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntrySheet), findsOneWidget);
      expect(find.text("Entry 9"), findsWidgets);
    });

    testWidgets("Tapping a passage cancels the pending automatic sheet",
        (tester) async {
      await tester.pumpWidget(createJournalScreen(
        progress:
            GameProgress.initial().copyWith(unlockedScriptureIds: {"faith_1"}),
        entry: "faith_1",
      ));
      await tester.tap(find.text("Faith in Action"));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(
          find.byType(JournalEntrySheet, skipOffstage: false), findsOneWidget);
      Navigator.of(tester.element(find.byType(JournalEntrySheet))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(JournalEntrySheet), findsNothing);
    });

    testWidgets("Reduced motion skips the guided delays", (tester) async {
      await tester.pumpWidget(createJournalScreen(
        progress:
            GameProgress.initial().copyWith(unlockedScriptureIds: {"faith_1"}),
        entry: "faith_1",
        reduceMotion: true,
      ));
      await tester.pump();
      await tester.pump();
      expect(find.byType(JournalEntrySheet), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets("Leaving during arrival cancels the reading sheet",
        (tester) async {
      await tester.pumpWidget(createJournalScreen(
        progress:
            GameProgress.initial().copyWith(unlockedScriptureIds: {"faith_1"}),
        entry: "faith_1",
      ));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(AnimationTiming.journalArrival);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Renders scrapbook with chapter divider', (tester) async {
      final progress = GameProgress.initial();

      await tester.pumpWidget(createJournalScreen(progress: progress));
      await tester.pumpAndSettle();

      expect(find.text('Journal'), findsOneWidget);
      expect(find.text('Seeds of Faith'), findsOneWidget);
      expect(find.textContaining('0 / 1 Collected'), findsWidgets);
    });

    testWidgets('Locked envelope hides title and reference', (tester) async {
      final progress = GameProgress.initial();

      await tester.pumpWidget(createJournalScreen(progress: progress));
      await tester.pumpAndSettle();

      expect(find.text('Locked Scripture'), findsOneWidget);
      expect(
        find.text('Unlocks at Level 1 (Module 1)'),
        findsOneWidget,
      );
      // Fully sealed: no title or reference tease anywhere.
      expect(find.text('Faith in Action'), findsNothing);
      expect(find.textContaining('Hebrews 11:1'), findsNothing);
    });

    testWidgets(
        'Finished tutorial opens a legacy starter without its passage id',
        (tester) async {
      const legacyThemes = [
        JournalTheme(
          id: 'growth',
          name: 'Spiritual Growth',
          description: '',
          icon: 'spa',
          passages: [
            JournalPassage(
              id: 'growth_seed_word',
              themeId: 'growth',
              title: 'The Seed is the Word',
              reference: 'Luke 8:11',
              type: 'starter',
              triggerLevel: 'lesson_10',
              reflectionPrompts: ['What soil is your heart?'],
            ),
          ],
        ),
      ];
      final progress = GameProgress.initial().copyWith(
        completedLessons: {'lesson_5'},
        lessonCompleted: true,
        tutorialCompleted: true,
        unlockedScriptureIds: {'seed_starter'},
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyticsServiceProvider.overrideWithValue(_FakeAnalyticsService()),
            scriptureServiceProvider.overrideWithValue(_FakeScriptureService()),
            gameProgressProvider
                .overrideWith(() => _FakeProgressNotifier(progress)),
            journalThemesProvider
                .overrideWithValue(const AsyncValue.data(legacyThemes)),
          ],
          child: const MaterialApp(home: JournalScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Seed is the Word'), findsOneWidget);
      expect(find.text('Locked Scripture'), findsNothing);
    });

    testWidgets('Unlocked entry card opens reading sheet', (tester) async {
      final progress = GameProgress.initial().copyWith(
        unlockedScriptureIds: {'faith_1'},
      );

      await tester.pumpWidget(createJournalScreen(progress: progress));
      await tester.pumpAndSettle();

      // Entry card visible inline in the scroll view.
      expect(find.text('Faith in Action'), findsOneWidget);
      expect(find.textContaining('1 / 1 Collected'), findsWidgets);

      await tester.tap(find.text('Faith in Action'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          'Now faith is the substance',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('What does faith mean to you?'), findsOneWidget);
    });
  });
}

class _FakeProgressNotifier extends Notifier<GameProgress>
    implements GameProgressNotifier {
  final GameProgress _initial;
  _FakeProgressNotifier(this._initial);
  @override
  GameProgress build() => _initial;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

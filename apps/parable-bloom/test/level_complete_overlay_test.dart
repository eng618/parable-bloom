import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:parable_bloom/core/app_theme.dart";
import "package:parable_bloom/features/appearance/data/appearance_catalog.dart";
import "package:parable_bloom/features/appearance/domain/appearance_slot.dart";
import "package:parable_bloom/features/appearance/presentation/widgets/themed_asset.dart";
import "package:parable_bloom/features/game/presentation/widgets/level_complete_overlay.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppearanceCatalog catalog;
  setUpAll(() async {
    catalog = await AppearanceCatalog.load(rootBundle);
  });

  for (final size in const [Size(320, 640), Size(900, 600), Size(640, 280)]) {
    testWidgets("completion ornaments and actions fit $size", (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pack = size.width > 700 ? catalog.seasons.single : catalog.garden;
      final brightness = size.width > 700 ? Brightness.dark : Brightness.light;
      var continued = false;
      var home = false;
      await tester.pumpWidget(
        AppearanceScope(
          pack: pack,
          child: MaterialApp(
            theme: AppTheme.forPack(pack, brightness),
            home: Scaffold(
              body: LevelCompleteOverlay(
                message: "Rejoice in the Lord!",
                onContinue: () => continued = true,
                onHome: () => home = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final divider =
          find.image(AssetImage(pack.asset(AppearanceSlot.ornamentDivider)));
      expect(tester.getSize(divider).width, lessThanOrEqualTo(112));
      expect(tester.getSize(divider).height, lessThanOrEqualTo(28));
      expect(tester.getCenter(divider).dx, size.width / 2);
      expect(find.byType(Divider), findsNothing);

      for (final button in [
        find.bySubtype<ElevatedButton>(),
        find.bySubtype<TextButton>()
      ]) {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
        await tester.tap(button);
      }
      expect(continued, isTrue);
      expect(home, isTrue);
    });
  }
}

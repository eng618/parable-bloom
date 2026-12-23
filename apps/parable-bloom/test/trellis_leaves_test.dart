import "dart:convert";
import "package:parable_bloom/features/appearance/data/appearance_catalog.dart";
import "dart:io";
import "package:parable_bloom/features/game/presentation/widgets/vine_component.dart";
import "package:parable_bloom/features/game/domain/entities/level_data.dart";
import "dart:typed_data";
import "package:parable_bloom/features/appearance/domain/appearance_pack.dart";
import "dart:ui";

import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:parable_bloom/features/appearance/domain/vine_skin.dart";
import "package:parable_bloom/features/game/presentation/widgets/vine/trellis_leaves.dart";
import "package:parable_bloom/features/game/presentation/widgets/vine/vine_metrics.dart";
import "package:parable_bloom/features/game/presentation/widgets/vine/vine_ornament_path.dart";
import "package:parable_bloom/features/game/presentation/widgets/vine/vine_rail_draw.dart";
import "package:parable_bloom/features/game/presentation/widgets/vine/vine_rail_renderer.dart";
import "package:parable_bloom/features/game/presentation/widgets/vine/vine_track.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final track = VineTrack.build(
    orderedPath: [
      for (var x = 12; x >= 0; x--) {"x": x, "y": 0}
    ],
    headDirection: "right",
    gridWidth: 13,
    gridHeight: 1,
    extensionArc: 420,
  );
  final scratch = Float32List(VineTrack.positionW);
  late Image image;
  late GardenArt art;
  late List<VineSkin> skins;
  Future<Image> load(String path) async {
    final bytes = await rootBundle.load(path);
    final codec = await instantiateImageCodec(Uint8List.sublistView(bytes));
    final result = (await codec.getNextFrame()).image;
    codec.dispose();
    addTearDown(result.dispose);
    return result;
  }

  setUpAll(() async {
    skins = AppearancePack.garden.vineSkins
        .where((skin) => skin.finish != null)
        .toList();
    final catalog = await AppearanceCatalog.load(rootBundle);
    skins.add(catalog.seasons
        .singleWhere((pack) => pack.id == "christmas")
        .skinOrDefault("trellis"));
    expect(skins.map((skin) => skin.finish), GardenFinish.values);
    final wood = await load(TrellisLeaves.woodAsset);
    expect(wood.width, 256);
    expect(wood.height, 96 * skins.length);
    image = await load(TrellisLeaves.asset);
    art = GardenArt(
        wood: wood,
        heads: await load(TrellisLeaves.headsAsset),
        foliage: await load(TrellisLeaves.foliageAsset),
        leaves: image);
    expect(art.heads.width, 192 * skins.length);
    expect(art.foliage.height, 96 * (skins.length - 1));
  });

  test("both Trellis tiles render inside their lanes and clear the arrow",
      () async {
    expect(image.width, 2 * TrellisLeaves.tile);
    expect(image.height, TrellisLeaves.tile);
    final batch = TrellisLeaves();
    for (final stride in [4, 2, 3]) {
      final paths = VineOrnamentPath.build(
          track: track,
          headArc: 0,
          windowLength: track.windowLength,
          stride: stride,
          foliage: VineFoliage.leaves,
          scratch: scratch,
          leafBatch: batch);
      expect(paths.fill.getBounds().isEmpty, isTrue);
      final recorder = PictureRecorder();
      batch.draw(Canvas(recorder), image, 1);
      final picture = recorder.endRecording();
      final frame = await picture.toImage(560, 52);
      final data = (await frame.toByteData())!;
      final stamps = <int>{};
      for (var y = 0; y < 52; y++) {
        for (var x = 0; x < 560; x++) {
          if (data.getUint8((560 * y + x) * 4 + 3) < 32) continue;
          expect((y + 0.5 - 26).abs(),
              lessThanOrEqualTo(VineMetrics.ornamentReach));
          expect(x, lessThan(530 - VineMetrics.arrowClearArc + 6));
          stamps.add(((530 - x) / 42).round());
        }
      }
      expect(stamps, {for (var i = stride; i < 12; i += stride) i});
      frame.dispose();
      picture.dispose();
    }
  });

  test("Blossom mixes flowers and buds even with even spacing", () {
    for (final stride in [2, 4]) {
      final paths = VineOrnamentPath.build(
          track: track,
          headArc: 0,
          windowLength: track.windowLength,
          stride: stride,
          foliage: VineFoliage.blossom,
          scratch: scratch);
      // Each flower has five petal contours, each bud one leaf.
      expect(paths.fill.computeMetrics().length, stride == 4 ? 6 : 17);
    }
  });

  final bend = VineTrack.build(orderedPath: [
    for (var x = 8; x >= 4; x--) {"x": x, "y": 0},
    {"x": 4, "y": 1},
    for (var x = 4; x >= 0; x--) {"x": x, "y": 2},
  ], headDirection: "right", gridWidth: 9, gridHeight: 3, extensionArc: 400);
  final geometry = VineRailGeometry();
  VineRailDraw prepare(VineSkin skin,
          {double head = 0, bool moving = false, bool painted = true}) =>
      geometry.prepare(
          track: bend,
          headArc: head,
          moving: moving,
          finish: painted ? skin.finish : null,
          foliage: skin.foliage,
          stride: 2,
          uvPhase: 4);

  void draw(Canvas canvas, VineSkin skin, VineRailDraw rail,
      {bool withered = false}) {
    final paints = VineOrnamentPaints.forKind(skin.foliage);
    VineRailRenderer.draw(
        canvas: canvas,
        rail: rail,
        art: art,
        withered: withered,
        coreColor: skin.core!,
        arrowColor: skin.arrow!,
        railColor: skin.rail,
        windColor: skin.vine,
        ornamentColor: paints.fill,
        ornamentDetailColor: paints.detail);
  }

  test("all Garden finishes draw distinct rails and reuse idle geometry",
      () async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder)..scale(3);
    final colors = <int>{};
    for (final skin in skins) {
      final rail = prepare(skin);
      expect(rail, same(prepare(skin)));
      expect(rail.strip, isNotNull);
      draw(canvas, skin, rail);
      canvas.translate(0, 136);
      final fallback = prepare(skin, painted: false);
      expect(fallback.strip, isNull);
      expect(fallback.leafBatch, isNull);
      expect(fallback.ornamentFill!.getBounds().isEmpty, isFalse);
    }
    final picture = recorder.endRecording();
    final frame = await picture.toImage(1170, 408 * skins.length);
    final pixels = (await frame.toByteData())!;
    for (var i = 0; i < skins.length; i++) {
      final y = 3 * (26 + 136 * i);
      final offset = (1170 * y + 3 * 62) * 4;
      expect(pixels.getUint8(offset + 3), 255);
      colors.add(pixels.getUint32(offset));
      expect(pixels.getUint8((1170 * (y + 252) + 3 * 378) * 4 + 3),
          greaterThan(0));
    }
    expect(colors, hasLength(skins.length));
    if (Platform.environment["EXPORT_VINE_PREVIEW"] == "true") {
      final bytes = (await frame.toByteData(format: ImageByteFormat.png))!;
      await File("/tmp/parable-vines.png")
          .writeAsBytes(Uint8List.sublistView(bytes));
    }
    frame.dispose();
    picture.dispose();
  });

  test(
      "withered vines retain the illustrated rail and never tint the next draw",
      () async {
    const width = 390;
    const height = 136;
    // Render at identical coordinates to avoid subpixel rounding differences
    // when comparing two healthy draws on opposite sides of a dry draw.
    for (final skin in skins) {
      final rail = prepare(skin);
      final frames = <ByteData>[];
      for (final dry in [false, true, false]) {
        final recorder = PictureRecorder();
        draw(Canvas(recorder), skin, rail, withered: dry);
        final picture = recorder.endRecording();
        final frame = await picture.toImage(width, height);
        frames.add((await frame.toByteData())!);
        frame.dispose();
        picture.dispose();
      }
      expect(prepare(skin), same(rail));
      int pixel(int index, int x, int y) =>
          frames[index].getUint32((y * width + x) * 4);
      // Sample the shaft, first foliage stamp and the engraved arrow face.
      for (final (left, right, top, bottom) in [
        (38, 88, 20, 32),
        (268, 289, 100, 120),
        (356, 370, 104, 116)
      ]) {
        final dryColors = <int>{};
        var changed = 0;
        for (var x = left; x < right; x++) {
          for (var y = top; y < bottom; y++) {
            final healthy = pixel(0, x, y);
            final dry = pixel(1, x, y);
            expect(pixel(2, x, y), healthy);
            expect(dry & 255, healthy & 255);
            if (dry != healthy) changed++;
            if ((dry & 255) == 255) dryColors.add(dry);
          }
        }
        expect(changed, greaterThan(30), reason: skin.label);
        expect(dryColors.length, greaterThan(6), reason: skin.label);
      }
    }
  });

  if (Platform.environment["EXPORT_VINE_PREVIEW"] == "true") {
    for (final attempted in [false, true]) {
      for (final light in ["day", "night"]) {
        final scene = attempted ? "withered" : "season";
        test("export a $scene comparison in $light lighting", () async {
          final background = await load("assets/art/bg_${light}_new.png");
          final level = LevelData.fromJson(jsonDecode(
              await rootBundle.loadString("assets/levels/level_1.json")));
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder)..scale(1.5);
          final preview = skins.where((skin) =>
              skin.finish == GardenFinish.pearl ||
              skin.finish == GardenFinish.cedar);
          for (final skin in preview) {
            canvas.drawImageRect(
                background,
                Rect.fromLTWH(0, 0, background.width.toDouble(),
                    background.height.toDouble()),
                const Rect.fromLTWH(0, 0, 416, 624),
                Paint()..filterQuality = FilterQuality.low);
            canvas.save();
            canvas.translate(14, 55);
            for (final vine in level.vines) {
              final rail = geometry.prepare(
                  track: VineTrack.build(
                      orderedPath: vine.orderedPath,
                      headDirection: vine.headDirection,
                      gridWidth: level.gridWidth,
                      gridHeight: level.gridHeight,
                      extensionArc: 0),
                  headArc: 0,
                  moving: false,
                  finish: skin.finish,
                  foliage: skin.foliage,
                  stride: VineMetrics.foliageStride(
                      isAnimating: false, vineCount: level.vines.length),
                  uvPhase: VineComponent(vineData: vine, cellSize: 52).uvPhase);
              draw(canvas, skin, rail,
                  withered: attempted && vine.id == "vine_12");
            }
            canvas.restore();
            canvas.translate(416, 0);
          }
          final picture = recorder.endRecording();
          final frame = await picture.toImage(624 * preview.length, 936);
          final bytes = (await frame.toByteData(format: ImageByteFormat.png))!;
          await File("/tmp/parable-$scene-$light.png")
              .writeAsBytes(Uint8List.sublistView(bytes));
          frame.dispose();
          picture.dispose();
        });
      }
    }
  }
  test("compare moving Garden geometry and canvas recording", () {
    for (final skin in skins) {
      for (final painted in [false, true]) {
        final times = <int>[];
        final timer = Stopwatch();
        for (var i = -50; i < 300; i++) {
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder);
          timer.reset();
          timer.start();
          draw(
              canvas,
              skin,
              prepare(skin,
                  head: i.abs().toDouble(), moving: true, painted: painted));
          timer.stop();
          recorder.endRecording().dispose();
          if (i >= 0) times.add(timer.elapsedMicroseconds);
        }
        times.sort();
        // ignore: avoid_print
        print(
            "${skin.label} ${painted ? 'painted' : 'vector'} CPU recording median ${times[150]} us, p95 ${times[284]} us");
      }
    }
  });
}

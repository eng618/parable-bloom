import "dart:math" as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import "package:parable_bloom/features/appearance/domain/vine_skin.dart";

import 'package:parable_bloom/features/game/presentation/widgets/vine/vine_metrics.dart';
import 'package:parable_bloom/features/game/presentation/widgets/vine/vine_rail_draw.dart';
import 'package:parable_bloom/features/game/presentation/widgets/vine/vine_tube_path.dart';
import 'package:parable_bloom/features/game/presentation/widgets/vine/vine_track.dart';

/// Shared layer resources. The game image cache owns the four source images.
class GardenArt {
  GardenArt(
      {required ui.Image wood,
      required this.heads,
      required this.foliage,
      required this.leaves})
      : grain = Paint()
          ..shader = ui.ImageShader(
              wood,
              TileMode.mirror,
              TileMode.clamp,
              Float64List.fromList(
                  [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
              filterQuality: FilterQuality.low);

  final Paint grain;

  // Remap luminance to faded bark and burnished copper. Preserve alpha on
  // the mesh feather, transparent sprite edges and engraved arrow details.
  late final Paint dryGrain = Paint()
    ..shader = grain.shader
    ..colorFilter = const ColorFilter.matrix([
      0.17,
      0.55,
      0.06,
      0,
      32,
      0.15,
      0.48,
      0.05,
      0,
      24,
      0.13,
      0.41,
      0.04,
      0,
      21,
      0,
      0,
      0,
      1,
      0,
    ]);
  final _dryHead = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.matrix([
      0.19,
      0.59,
      0.06,
      0,
      7,
      0.12,
      0.37,
      0.04,
      0,
      3,
      0.06,
      0.19,
      0.02,
      0,
      2,
      0,
      0,
      0,
      1,
      0,
    ]);
  final dryLeaves = Paint()
    ..filterQuality = FilterQuality.low
    ..colorFilter = const ColorFilter.matrix([
      0.24,
      0.74,
      0.08,
      0,
      46,
      0.17,
      0.55,
      0.06,
      0,
      25,
      0.09,
      0.31,
      0.03,
      0,
      10,
      0,
      0,
      0,
      1,
      0,
    ]);
  final ui.Image heads;
  final ui.Image foliage;
  final ui.Image leaves;

  /// Crop transparent padding while preserving each collar and tip.
  static const _heads = [
    Rect.fromLTRB(38, 18, 167, 166),
    Rect.fromLTRB(232, 18, 354, 166),
    Rect.fromLTRB(418, 18, 548, 166),
    Rect.fromLTRB(602, 15, 750, 177),
    Rect.fromLTRB(798, 14, 939, 177),
  ];
  final _paint = Paint()..filterQuality = FilterQuality.low;

  /// Match the original triangle's tip, base and width in every direction.
  void drawHead(Canvas canvas, GardenFinish finish, Offset head,
      String direction, double alpha,
      {required bool withered}) {
    const length = VineMetrics.tubeWidth * VineMetrics.arrowLengthScale;
    const half = VineMetrics.tubeWidth * VineMetrics.arrowHalfWidthScale;
    final collar = finish == GardenFinish.watercolor ? 0.0 : 2.0;
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(switch (direction) {
      "left" => math.pi,
      "up" => -math.pi / 2,
      "down" => math.pi / 2,
      _ => 0.0,
    });
    final paint = withered ? _dryHead : _paint;
    paint.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
    canvas.drawImageRect(
        heads,
        _heads[finish.index],
        Rect.fromLTRB(
            -length * 0.3 - collar, -half - 1, length * 0.7 + 1, half + 1),
        paint);
    canvas.restore();
  }
}

/// The stroked silhouette provides round caps and an anti-aliased edge.
/// A single mesh and foliage batch add detail independent of vine length.
class VineRailRenderer {
  /// Shared mutable sample read-out ([VineTrack.sampleAt] contract).
  static final Float32List _sample = Float32List(VineTrack.positionW);

  static void draw({
    required Canvas canvas,
    required VineRailDraw rail,
    GardenArt? art,
    bool withered = false,
    required Color coreColor,
    required Color arrowColor,
    Color? railColor,
    Color? windColor,
    Color ornamentColor = const Color(0x00000000),
    Color ornamentDetailColor = const Color(0x00000000),
  }) {
    final finish = rail.finish;
    if (withered) {
      const brown = VineMetrics.witheredColor;
      coreColor = brown;
      arrowColor = brown;
      if (railColor != null) railColor = const Color(0xFF44302B);
      if (windColor != null) windColor = const Color(0xFFD1A46D);
      ornamentColor = const Color(0xFFB87E40);
      ornamentDetailColor = const Color(0xFF543321);
    }
    final track = rail.track;
    final headArc = rail.headArc;
    final windowLength = track.windowLength;
    final alpha = track.fadeAlphaAt(headArc);
    final path = rail.simplePath ?? track.windowPath(headArc, windowLength);

    if (railColor != null) {
      _stroke(
        canvas,
        path,
        railColor.withValues(alpha: railColor.a * alpha),
        VineMetrics.railWidth,
      );
      _stroke(
        canvas,
        path,
        coreColor.withValues(alpha: coreColor.a * alpha),
        VineMetrics.coreWidth,
      );
    } else {
      _stroke(
        canvas,
        path,
        coreColor.withValues(alpha: coreColor.a * alpha),
        VineMetrics.tubeWidth,
      );
    }

    if (art != null && finish != null && rail.strip != null) {
      canvas.drawVertices(
          rail.strip!, BlendMode.modulate, withered ? art.dryGrain : art.grain);
    }
    final wind = rail.windPath;
    if (windColor != null && wind != null) {
      if (finish != null) {
        _stroke(
            canvas,
            wind,
            (withered
                    ? const Color(0xFF493022)
                    : finish == GardenFinish.pearl
                        ? const Color(0xFF103D53)
                        : const Color(0xFF283414))
                .withValues(alpha: alpha),
            2.9);
      }
      _stroke(
        canvas,
        wind,
        windColor.withValues(alpha: windColor.a * alpha),
        finish == null ? VineMetrics.vineWidth : 1.8,
      );
    }

    if (art != null && finish != null) {
      final sprites = finish == GardenFinish.walnut ? art.leaves : art.foliage;
      rail.leafBatch?.draw(canvas, sprites, alpha,
          spritePaint: withered ? art.dryLeaves : null);
    }
    _fill(canvas, rail.ornamentFill, ornamentColor, alpha);
    _fill(canvas, rail.ornamentDetail, ornamentDetailColor, alpha);

    track.sampleAt(headArc, _sample);
    if (art != null && finish != null) {
      art.drawHead(canvas, finish, Offset(_sample[0], _sample[1]),
          track.headDirection, alpha,
          withered: withered);
      return;
    }
    _drawArrow(
      canvas: canvas,
      head: Offset(_sample[0], _sample[1]),
      direction: track.headDirection,
      fill: arrowColor.withValues(alpha: arrowColor.a * alpha),
    );
  }

  static void _stroke(Canvas canvas, Path path, Color color, double width) {
    _bodyPaint
      ..shader = null
      ..strokeWidth = width
      ..color = color;
    canvas.drawPath(path, _bodyPaint);
  }

  static void _fill(Canvas canvas, Path? path, Color color, double alpha) {
    if (path == null || color.a == 0 || path.getBounds().isEmpty) return;
    _fillPaint
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: color.a * alpha);
    canvas.drawPath(path, _fillPaint);
  }

  /// Dark rim, then the fill. The rim keeps the tip readable on the rail,
  /// the ornaments, and the day or night board. The triangle is sized from
  /// the flat stroke, not the rail.
  static void _drawArrow({
    required Canvas canvas,
    required Offset head,
    required String direction,
    required Color fill,
  }) {
    final path = VineTubePath.buildArrowHead(
      head,
      direction,
      VineMetrics.tubeWidth,
    );
    _arrowOutline
      ..shader = null
      ..strokeWidth = VineMetrics.tubeWidth * 0.18
      ..color = const Color(0xFF24180F).withValues(alpha: fill.a);
    canvas.drawPath(path, _arrowOutline);
    _headPaint
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = fill;
    canvas.drawPath(path, _headPaint);
  }

  static final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _headPaint = Paint()..style = PaintingStyle.fill;

  static final Paint _arrowOutline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  static final Paint _bodyPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

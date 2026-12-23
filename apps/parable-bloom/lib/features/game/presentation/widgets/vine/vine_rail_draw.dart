import "dart:typed_data";
import "dart:ui" as ui;

import "package:parable_bloom/features/appearance/domain/vine_skin.dart";
import "trellis_leaves.dart";
import "vine_metrics.dart";
import "vine_ornament_path.dart";
import "vine_strip_mesh.dart";
import "vine_track.dart";

/// One frame of rail geometry, shared until the next update.
final class VineRailDraw {
  const VineRailDraw({
    required this.track,
    required this.headArc,
    required this.strip,
    this.finish,
    this.simplePath,
    this.windPath,
    this.leafBatch,
    this.ornamentFill,
    this.ornamentDetail,
  });

  final VineTrack track;
  final double headArc;
  final ui.Vertices? strip;
  final GardenFinish? finish;

  /// Centerline path for the window `[headArc - windowLength, headArc]`.
  final ui.Path? simplePath;

  /// Winding vine around the shaft. Null on the flat skin.
  final ui.Path? windPath;
  final TrellisLeaves? leafBatch;

  /// Skin stamps (leaves, petals, mist, needles) for the same window.
  final ui.Path? ornamentFill;
  final ui.Path? ornamentDetail;
}

/// Keeps one set of mutable slide buffers and one idle payload per vine.
class VineRailGeometry {
  final _scratch = Float32List(VineTrack.positionW);
  late final _leaves = TrellisLeaves();
  WindowBuffers? _buffers;
  VineTrack? _track;
  VineRailDraw? _idle;
  int? _stride;
  VineFoliage? _foliage;
  double? _phase;

  /// Discard the idle snapshot when the game rebuilds a track.
  void invalidate() => _idle = null;

  /// Colors are applied at draw time. Only geometry changes rebuild the cache.
  VineRailDraw prepare({
    required VineTrack track,
    required double headArc,
    required bool moving,
    required GardenFinish? finish,
    required VineFoliage foliage,
    required int stride,
    required double uvPhase,
  }) {
    if (!identical(_track, track)) {
      _buffers = null;
      _track = track;
      invalidate();
    }
    final cached = _idle;
    if (!moving &&
        cached != null &&
        cached.finish == finish &&
        cached.headArc == headArc &&
        _stride == stride &&
        _phase == uvPhase &&
        _foliage == foliage) {
      return cached;
    }

    ui.Vertices? strip;
    if (finish != null) {
      final buffers = _buffers ??= VineStripMesh.allocate(track);
      final count = VineStripMesh.writeWindow(
        track: track,
        headArc: headArc,
        windowLength: track.windowLength,
        buffers: buffers,
        tint: const ui.Color(0xFFFFFFFF),
        halfWidth: VineMetrics.railWidth / 2 - VineMetrics.tubeFeather,
        uvPhase: uvPhase,
        texWidth: 256,
        texHeight: 96 * GardenFinish.values.length,
        gardenRow: finish.index,
      );
      strip = VineStripMesh.verticesFor(buffers, count);
    }
    final leaves = finish == null ? null : _leaves;
    final ornaments = foliage == VineFoliage.none
        ? null
        : VineOrnamentPath.build(
            track: track,
            headArc: headArc,
            windowLength: track.windowLength,
            stride: stride,
            foliage: foliage,
            scratch: _scratch,
            leafBatch: leaves,
            spriteRow: switch (finish) {
              GardenFinish.woodland => 1,
              GardenFinish.pearl => 2,
              GardenFinish.cedar => 3,
              _ => 0,
            },
            // Keep moonflowers sparse on crowded boards.
            accentEvery:
                finish == GardenFinish.pearl ? (stride >= 4 ? 7 : 4) : 2,
            accentPhase: finish == GardenFinish.pearl ? uvPhase.toInt() : 0);
    final result = VineRailDraw(
        track: track,
        headArc: headArc,
        strip: strip,
        finish: finish,
        leafBatch: leaves,
        simplePath: track.windowPath(headArc, track.windowLength),
        windPath: ornaments?.wind,
        ornamentFill: ornaments?.fill,
        ornamentDetail: ornaments?.detail);
    _idle = moving ? null : result;
    _stride = stride;
    _phase = uvPhase;
    _foliage = foliage;
    return result;
  }
}

import "dart:typed_data";
import "dart:ui";

/// Per-vine sprite buffers. The game owns the shared two-tile image.
class TrellisLeaves {
  static const asset = "assets/art/ornaments/trellis_leaves.png";
  static const foliageAsset = "assets/art/ornaments/garden_foliage.png";
  static const headsAsset = "assets/art/ornaments/garden_heads.png";
  static const woodAsset = "assets/art/ornaments/garden_wood.png";
  static const tile = 96.0;
  static const _scale = 16.0 / tile;
  int _row = 0;
  int _accentEvery = 2;
  int _accentPhase = 0;
  static final _paint = Paint()..filterQuality = FilterQuality.low;

  Float32List _transforms = Float32List(0);
  Float32List _sources = Float32List(0);

  /// The same window length and spacing reuse both arrays throughout a slide.
  void resize(int count,
      {int row = 0, int accentEvery = 2, int accentPhase = 0}) {
    if (_transforms.length == count * 4 &&
        row == _row &&
        accentEvery == _accentEvery &&
        accentPhase == _accentPhase) {
      return;
    }
    _accentEvery = accentEvery;
    _accentPhase = accentPhase;
    _row = row;
    _transforms = Float32List(count * 4);
    _sources = Float32List(count * 4);
    for (var i = 0; i < count; i++) {
      final x = (i + accentPhase) % accentEvery == 1 ? tile : 0.0;
      _sources[4 * i] = x;
      _sources[4 * i + 2] = x + tile;
      _sources[4 * i + 1] = row * tile;
      _sources[4 * i + 3] = (row + 1) * tile;
    }
  }

  /// Center the tile on the winding stem and align it to the track tangent.
  void place(int index, Offset center, double nx, double ny) {
    final c = ny * _scale;
    final s = -nx * _scale;
    final offset = 4 * index;
    _transforms[offset] = c;
    _transforms[offset + 1] = s;
    _transforms[offset + 2] = center.dx - (c - s) * tile / 2;
    _transforms[offset + 3] = center.dy - (s + c) * tile / 2;
  }

  /// Submit all leaves together, matching the rail's exit opacity.
  void draw(Canvas canvas, Image image, double alpha, {Paint? spritePaint}) {
    if (_transforms.isEmpty) return;
    final paint = spritePaint ?? _paint;
    paint.color = const Color(0xFFFFFFFF).withValues(alpha: alpha);
    canvas.drawRawAtlas(image, _transforms, _sources, null, null, null, paint);
  }
}

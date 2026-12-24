# Vine Rendering — the "Vine Rail" pipeline

Reference for how binds (vines) are rendered and animated. The rail renderer
replaces the legacy per-frame Path painter; both remain reachable through the
`vineRenderModeProvider` flag (`rail` | `legacy`) for A/B regression.

Updated 2026-12-24 for celebration timing.

## Why a redesign

The legacy renderer rebuilt mutable snake geometry every frame (O(N) bezier
corner path, O(N) stroke tessellation, ~2N foliage draws per animating vine,
`MaskFilter.blur` gated to the most expensive frames, unclipped off-screen
slides). Root causes of visible segmentation/jank:

1. Per-cell-step ease-out → sawtooth velocity pulse on long binds.
2. Corner rounding recomputed from lerped points → corners pop.
3. Per-frame allocations scaling with vine length.
4. Unclipped, uncullable off-screen travel.

Key insight: a clearing vine is a **rigid shape sliding along a fixed track** —
the tube geometry never changes during a clear, so per-cell interpolation is
unnecessary.

## Architecture

```
lib/features/game/presentation/widgets/
  vine_component.dart          logic owner; owns rail track + controller,
                               per-frame payload assembly, bloom trigger
  vine/vine_track.dart         invariant "rail": baked polyline + corner arcs,
                               uniform samples (pos/normal/fade alpha)
  vine/vine_strip_mesh.dart    sliding-window vertex strip writer (reused buffers);
                               continuous wood grain along the vine
  vine/vine_slide_controller.dart  scalar phase machine (replaces VineAnimator)
  vine/trellis_leaves.dart     reusable transforms for the illustrated leaf atlas
  vine/vine_rail_draw.dart     idle geometry cache and frame payload
  vine/vine_rail_renderer.dart native pass (AA stroked rail + core,
                               wood mesh, stem, ornaments and arrow)
  vine/vine_ornament_path.dart leaf, blossom, mist, and needle stamps
  vine/vine_path_painter.dart  legacy painter (legacy mode only; still samples
                               the full-scene JPEG textures)
  vine/vine_animator.dart      legacy step animator (legacy mode only)
  vine/vine_tube_path.dart     legacy corner/arrow geometry (arrow still used)
  vine/vine_metrics.dart       shared visual constants
```

### VineTrack (built once per run)

- Input: head-first `ordered_path`, `headDirection`, grid size, extension arc.
- Centerline = tail→head cell centers (`visualY = (gridHeight-1) - y`,
  origin `(0,0)` lower-left) plus a straight head extension past the board
  edge reserved for the exit slide.
- Corner arcs (quadratic, `VineMetrics.cornerRadius` = 12px, radius clamped
  to lane half-lengths — the same rounding as the legacy `VineTubePath`) are
  baked into a fine polyline and resampled at fixed 8px spacing. Position,
  unit normal, and fade alpha are static per sample.
- Arc `0` sits at the head cell center; negative arcs run back to the tail;
  positive arcs are off-board extension. `windowLength` = baked tail→head
  arc: a moving vine is exactly a window of this length.
- `exitArc` (board edge) and `exitTriggerArc` (one full cell beyond the
  edge — the bloom trigger) are derived from board geometry. Neither starts
  a fade. The vine stays opaque and keeps sliding until its tail leaves the
  viewport.

### Sliding window and vertex strip

- `VineSlideController` advances ONE scalar `headArc` per run; the body is
  always the window `[headArc - windowLength, headArc]`. Slot geometry is
  invariant, so no per-cell interpolation happens anywhere.
- `VineStripMesh.writeWindow` copies the visible window's rows into reusable
  typed-data buffers (`O(window)` float writes) and `Vertices.raw` is drawn
  with one `canvas.drawVertices` per vine — draw calls are independent of
  vine length.
- Cross-tube rows carry 6 columns with a baked alpha feather on both edges
  (`VineMetrics.tubeFeather` = 2px): CanvasKit has no per-edge AA for vertex
  strips, and the feather replaces the legacy blur glow entirely.
- Topology: rows form an **indexed triangle grid** (`VertexMode.triangles`
  plus a two-triangles-per-quad index list), not a chained triangle strip —
  a strip chain across a 6-column row is almost all degenerate triangles
  and renders as hollow dashes. The index buffer grows only when a window needs more rows.
- Per-vertex colors encode tint. A clearing vine does not fade: it is drawn
  until the tail has left the viewport, then the component is removed.
  Idle vines are still culled to the board rect.
- The silhouette is a stroke. Flat is `VineMetrics.tubeWidth` (13px). A
  cored skin adds `VineMetrics.railWidth` (15px) under `VineMetrics.coreWidth`
  (7px). The old photo wrap is not what the board draws.

### Garden and Christmas artwork

The renderer supports walnut (`trellis`), watercolor willow (`blossom`),
chestnut bark (`woodland`), moonstone (`ethereal`) and cedar (Christmas `trellis`). The corresponding `GardenFinish` values select the
following rows or columns in `assets/art/ornaments/`.

| Asset | Layout | Order |
| --- | --- | --- |
| `garden_wood.png` | 256 × 480, five horizontal rows | Walnut, willow, bark, moonstone, cedar |
| `garden_heads.png` | 960 × 192, five cropped sprites | Gold leaf, sage sprig, birch, teal star, cranberry star |
| `trellis_leaves.png` | Two 96 px tiles | Light and dark leaves |
| `garden_foliage.png` | Four rows of two 96 px tiles | Blossom and buds, ivy and fern, silver leaves and moonflowers, pine and holly |

`GardenArt` shares a mirrored image shader across the layer. A 15-unit
stroke gives the shaft round ends and a smooth silhouette. Three tapered mesh rows round off the tail. The grain follows the centerline. Horizontal texture coordinates follow distance from
the moving head, plus a stable per-vine offset. The shader mirrors every
64 world units. Vertical coordinates stay inside one material row.
The winding stem uses quadratic curves and the same head-relative phase as
the foliage. Each arrow rotates around the head using the original triangle
dimensions. Decorative pixels have no effect on hit testing or the solver.

When art fails to load, the layer falls back to colored strokes, vector stamps
and the outlined arrow.
Flat keeps its stroke design. Christmas Evergreen alternates pine sprigs and holly. Ethereal uses a teal winding stem with fewer moonflowers on crowded boards. See
[Appearance packs](appearance-packs.md) for season selection.

`VineRailGeometry` caches an idle payload by track, head position, finish,
foliage, spacing and texture phase. Moving vines reuse mesh and sprite buffers.
The rail remains opaque until the tail leaves the viewport.

### VineSlideController (phases)

- **Grid dots**: the dot color comes from the theme (`AppTheme.gridDotLight`
  on cream, `AppTheme.gridDotDark` on night soil) and is applied once per
  frame. As a clearing tail uncovers a grid dot, that dot throbs
  (`GridDotPulse`, about 0.42s, up to twice its resting radius, then back).
  The cells are the old vine, then every cell straight ahead in the head
  direction until the ray leaves the board — the tail keeps going after it
  leaves the cells the vine used to cover. A dot throbs again when a later
  vine's tail uncovers it; a throb already playing is not restarted. The
  throb starts only after the tail center has passed the cell by the
  tube-cap margin. A blocked wiggle does not throb, and a masked-out cell
  stays undrawn. The legacy painter does not drive the throb.
- **Clear run**: cruise at `AnimationTiming.vineCruiseSecondsPerCell`.
  Retune the whole exit with `AnimationTiming.vineSpeed` in
  `animation_timing.dart` (`1` is 0.16s per cell, about 260 px/s; `2` is
  twice that). The vine that empties the board uses
  `vineLastCruiseSecondsPerCell` (0.24s at speed `1`, scaled by the same
  rate). With a live camera the cruise is constant until the tail leaves
  the viewport, including the margin around the grid. `justExitedBoard`
  still fires once at `exitTriggerArc` (the bloom). Occupancy drops when
  the clear is validated, at the start of the slide, so a longer exit does
  not keep the vine on the board. When the viewport size is unknown, the
  run still ends a short pad past the board and may compress that pad to
  `vineClearCapSeconds` (2.8s).
- **Level open**: the camera eases out onto the whole grid
  (`animateToDefaultZoom`, about 0.8s, the same frame as the end-of-level
  pull-back). The ease starts a little closer than that frame, including
  when a return visit is already sitting on it, and it does not resume a
  leftover close zoom. The reset control jumps back to that frame.
- **Win beat**: when the last vine starts to leave, the camera eases out
  and centers (`frameEntireBoard`, `levelCompleteCameraSeconds`, about
  1.2s) so the whole empty grid is visible and clear of the header. That
  vine's exit is the farther of the live viewport and that framed view, so
  the pull-back does not remove it while it is still on screen. The
  celebration starts with the camera. Eight drops launch 160 ms apart
  starting immediately. The first four land within about 1.1 seconds.
  The card waits for the vine to leave, the camera to settle and at least
  1.2 seconds of visible celebration, even on an already centered board.
  These run in parallel. After a 350 ms pause, the card fades in and the
  encouraging line stays up for `levelCompleteReadHold` (3.2s). Continue
  skips the rest of that hold and takes the same next step the timer
  would. The next board loads under the card, celebration components are
  removed, and the card fades out onto the new level. Lessons skip the
  card and wait out the effect lifetime instead.
- **Empty view**: when a slide or wiggle finishes and no vine remains in the
  grid the player can see, the camera eases to the vines still on the board
  (`frameRemainingVines`). It keeps the current zoom when that group fits,
  and zooms out only far enough to bring the group on screen. A vine already
  in view, the level-complete pull-back, and an in-progress gesture or
  camera move leave the view where it is.
- **Blocked run**: eased forward to `approachArc` (the solver's
  `getDistanceToBlocker` remains the single blocking truth), then eased back
  home; `justReachedBlocker` maps to `markVineAttempted`,
  `justReturnedHome` returns the state to `VineAnimationState.normal`.
- Final `justFinished` on a clear run waits for the bloom effect timer, then
  the flow (`VineAnimationState.cleared` → `notifyVineCleared` → remove)
  proceeds unchanged.

### Withered state (failed clear attempts)

A blocked clear attempt is a stateful swap, driven by solver truth:

- `VineComponent.slideOut` resolves the run with the solver's
  `getDistanceToBlocker` **sign preserved**: positive → clear run,
  negative → blocked run traveling `distance.abs()` cells so the head
  visibly reaches the blocker (parity with the legacy animator's
  `rawDistance.abs()`), then returns home. `justReachedBlocker` fires
  `markVineAttempted`, which flips `hasBeenAttempted` + `isWithered` in
  `VineStatesNotifier` (and decrements grace).
- The layer passes `hasBeenAttempted` to `VineRailRenderer.draw` independently
  of the finish. An untouched blocked vine retains its normal appearance.
  An attempted vine stays withered even if another move frees its path.
- The five illustrated finishes reuse the same geometry, textures and batches.
  Separate paints map the shaft to weathered bark, foliage to dried ochre and
  the arrow to copper. The filters preserve alpha. A straw-colored winding
  stem stands out against the muted grain. Healthy draws keep their own paints.
- Flat retains its solid brown stroke and outlined arrow. If artwork fails to
  load, the vector fallback uses contrasting brown and straw tones.
- `test/trellis_leaves_test.dart` draws healthy, withered and healthy copies
  of each finish to verify detail, opacity and isolation between draws.

### Foliage

`TrellisLeaves` reuses transform and source buffers for each vine. The
renderer submits one `drawRawAtlas` call per vine with visible leaves.
Moving vines sample the winding stem every two cells. Idle spacing is three
cells or four when the board has more than 20 vines. Leaf tiles, flowers and buds alternate by stamp number so even spacing preserves variety.
Flat skips all foliage.

`test/trellis_leaves_test.dart` checks sprite placement and compares CPU
preparation and drawing commands for vector and illustrated vines. For
device profiling, compare UI and raster frame times in profile mode on
levels 1, 84, 378 and 483 during slides, blocked moves and zooms.

## Constants pinned by tests

`13px` flat tube (`VineMetrics.tubeWidth`), `12px` corner radius, `42px`
lane pitch, `8px` sample spacing, `2px` feather, `63px` exit fade, `15px`
textured tube width, `63px` skin tile length (1.5 cells per vine coil),
blocked-wiggle step pacing and the clear cruise — asserted in `test/vine_track_test.dart`,
`test/vine_strip_mesh_test.dart`, `test/vine_slide_controller_test.dart`.
Strip and centerline preparation are benchmarked in `test/vine_rail_benchmark_test.dart` (a
60-cell multi-turn bind must write + rebuild its strip — and rebuild its
simple-window path — in well under 1.5ms per frame). Window-path edge cuts
and length invariants are asserted in `test/vine_track_test.dart`.

## Renderer selection

`vineRenderModeProvider` (persisted in Hive, default `rail`) flows through
`GameScreen` → `GardenGame.updateVineRenderMode` → `VineLayerComponent`.
`legacy` keeps the previous painter/animator pipeline byte-for-byte; the
legacy code is scheduled for deletion after visual sign-off (see plan
`~/.opencode/plan/vine-rail-redesign.md`).

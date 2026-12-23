# Trellis art direction

Proposed 2026-12-23 • Garden pack

The player should see the direction first, trace a continuous wooden path second, and discover painted botanical details when zooming in. These generated studies use the gameplay screenshots as references. The board is a composition study only. Preserve the actual level coordinates, camera, background and HUD in the game.

![Illuminated Garden board study](board.png)

## Why Illuminated Garden

[Illuminated Garden](illuminated-garden.png) keeps a clear ivory triangle against both sky colors. Reserve the bright metal accent for the head. Across a whole board a matching gold tail would give each vine two competing focal points. Use the simpler rounded wood tail from the board study.

[Natural Woodland](natural-woodland.png) has convincing bark, but its fern silhouettes spread into the gaps between paths. [Watercolor Trellis](watercolor-trellis.png) has delicate foliage worth revisiting for Blossom. Its pale wood loses separation against the daytime sky.

## Drawing one vine

| Part | Proposed treatment |
| --- | --- |
| Head | Keep the existing triangle footprint. Surround ivory #F6E4BD with a dark walnut rim #382016. Place one narrow antique gold collar #C18B38 at its base. At close zoom a single leaf engraving follows the direction of travel. |
| Shaft | Keep the 15-unit rail and rounded turns. Use a walnut body #774326 with a continuous amber ridge #CC9053. Run understated grain along the path. Keep the silhouette smooth through bends. |
| Stem | Use a slender olive curve #537522. Smooth the winding line through changes in direction. Let the stem meet the collar without crossing the arrow face. |
| Leaves | Keep the painted green pair of tones. Anchor leaves at their stems. Alternate singles with occasional paired tips within the existing 11-unit reach. On crowded boards remove the second leaf first. |
| Tail | Finish at the current endpoint with a rounded walnut cap and a short highlight. Leave it free of metal and pointed shapes. |
| Failed move | Keep the existing brown withered treatment and directional silhouette. Remove gold and green accents together. |
| Motion | Keep grain and foliage attached during slides and reversals. Preserve the existing clear bloom and timing. |

## Performance and review

Prototype the broad wood highlight with the cached rail first. Bake engraving and shading into a shared arrow sprite with the collar included. Reuse the leaf batch. Avoid per-leaf draws, runtime blur and live lighting. Keep Flat unchanged and preserve vector fallbacks.

Compare the existing and proposed Trellis on levels 1, 84, 378 and 483 at fit and close zoom on day and night boards. Check all four arrow directions, short vines, tight bends, blocked returns and simultaneous clears. Compare profile-mode UI and raster p95 times, missed frames and memory on the same device before adopting the artwork. Concept images belong in documentation only.

## Flutter render comparison

The [level one comparison](rendered-level-1.png) shows Illuminated Garden,
Blossom and Natural Woodland from left to right. The [detail view](rendered-details.png)
shows the same styles from top to bottom. Both use the Flutter renderer.
The comparison uses the level JSON, night plate and a fixed wood grain
offset for each vine. It omits the game controls, grid dots and camera.

On macOS, run the following from the repository root to regenerate the previews.

```sh
EXPORT_VINE_PREVIEW=true task flutter:test
```

The test writes `/tmp/parable-boards.png` and `/tmp/parable-vines.png`.
The timing comparison covers CPU geometry preparation and command recording
for one moving vine. It excludes GPU rasterization and frame presentation.

## Ethereal concept

The [day and night study](ethereal.png) and [board mockup](ethereal-board.png)
explore a cool alternative to the three wood finishes. These are concept
illustrations. The shipped asset sheets now include Ethereal under its original skin ID.

Keep the pearl triangle the brightest shape. The indigo rim separates it
from pale clouds, and a single teal star distinguishes it at close zoom.
Use a rounded blue tail, a winding teal stem and silver leaves. Reserve
small white moonflowers for occasional accents, each less than half the
width of an arrow. On dense boards, reduce flowers first.

The renderer uses a mirrored strip with baked highlights and the shared head and foliage batches. Keep light inside the shaft
so adjacent paths stay separate without a blur pass. Check both backgrounds
at fit zoom and measure frame times before shipping.

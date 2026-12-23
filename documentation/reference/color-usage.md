# Color Usage Guidelines

## Rule: All colors must be defined in const files

To maintain consistency and enable theme-aware design across the application, all color values must be defined as constants in the appropriate files.

### Garden visual refresh (2026-10-31)

Brand identity shifted from bracelet blue to a **parchment + forest / moonlit soil** palette matching the habit-loop MVP demos.

| Role               | Light                  | Dark                 |
| ------------------ | ---------------------- | -------------------- |
| Scaffold           | `#F9F3E5` garden cream | `#141914` night soil |
| Primary            | `#344D2F` forest       | `#A3B18A` moss       |
| Secondary          | `#8DA082` sage         | `#8DA082` sage       |
| On-surface         | `#2A3328` ink          | `#E8EADF` mist       |
| On-surface variant | `#5A6258` muted        | `#A8AFA6` muted mist |

Home uses reusable botanical assets under `assets/art/home/` and `assets/art/ornaments/`. Full token table: project store `docs/visual-refresh-palette.md`.

A season (appearance pack) may replace primary, secondary, and tertiary on top of this palette. Surfaces, ink, error, and the blocked-vine colors stay here. See [Appearance Packs](appearance-packs.md).

### Color Const Files

1. **`lib/core/app_theme.dart`** - Primary theme colors
   - Brand colors (primary, secondary, tertiary, dark primary seed)
   - Game-specific colors (vines, grid dots, tap effects)
   - Light/dark theme surface colors
   - Semantic colors (success, error)
   - Helper methods for brightness-based color selection
   - Contrast ratio validation for WCAG AA compliance
   - Dynamic color support for Android 12+

2. **`lib/core/vine_color_palette.dart`** - Vine color variations
   - Level-specific vine colors
   - Extended color palette for variety

3. **`AppThemeExtension`** - Theme extension for game-specific properties
   - Vine colors, grid dots, tap effects with brightness-aware values
   - Accessible via `Theme.of(context).extension<AppThemeExtension>()`

### Best Practices

- **Never** use hardcoded `Color()` values directly in widgets or components
- **Always** reference colors from `AppTheme` or `VineColorPalette`
- For theme-aware colors, use `AppTheme.get*()` helper methods
- For game-specific colors, use `Theme.of(context).extension<AppThemeExtension>()`
- When adding new colors:
  1. Define constants in `app_theme.dart` with clear documentation
  2. Add light/dark variants if theme-dependent
  3. Create a helper method if the color needs brightness-based selection
  4. If game-specific, add to `AppThemeExtension` with proper `copyWith` and `lerp`
  5. Validate contrast ratios using `AppTheme.getContrastRatio()` for WCAG AA compliance
  6. Update this documentation

### Example: Grid Dot Colors

Grid dots follow the theme. Light mode is ink at 55% so the speck stays visible on garden cream and on the light wood plate. Dark mode keeps the beige speck that already reads on night soil. Moss at the same alpha sinks into that soil, so it is not the dark-mode dot.

```dart
// 1. Define in AppTheme
static const Color gridDotLight = Color(0x8C2A3328); // 55% ink
static const Color gridDotDark = Color(0x26E2D6C4); // 15% beige

// 2. Helper for brightness-based selection
static Color getGridDotColor(Brightness brightness) {
  return brightness == Brightness.dark ? gridDotDark : gridDotLight;
}
```

`GameScreen` and the tutorial flow pass `AppThemeExtension.gridDot` into `GardenGame.updateThemeColors`. `GridComponent.update` copies that color onto the shared dot paint once per frame. `CellComponent.render` does not call `Theme.of`.

A clearing vine throbs each grid dot as its tail uncovers that cell, growing and settling. The trail is the old vine plus every cell straight ahead until the tail leaves the board. A dot that already settled throbs again when a later vine uncovers it. A throb in progress is not restarted. A blocked wiggle does not. Masked-out cells stay undrawn.

### Example: Semantic Colors

Success and error colors for game states:

```dart
// Defined in AppTheme
static const Color successColor = secondarySeed; // Green for success
static const Color errorColor = Color(0xFFD32F2F); // Red for errors

// Use in UI feedback
final successTextStyle = TextStyle(color: AppTheme.successColor);
```

### Example: Theme Extension Usage

Access game-specific colors through the extension:

```dart
final extension = Theme.of(context).extension<AppThemeExtension>()!;
final vineColor = extension.vineGreen;
final tapEffect = extension.tapEffect;
```

- ✅ Visibility in both light and dark modes
- ✅ Centralized color management
- ✅ Easy theme updates across the app
- ✅ Consistent visual design

---

## Blocked Vine Colors (Reserved)

The legacy painter uses attempted colors from `AppTheme` via `GardenGame`. The default rail renderer uses the [withered palette](vine-rendering.md#withered-state-failed-clear-attempts).

- `AppTheme.vineAttemptedLight` — reserved attempted/error color for **light** theme (soft slate)
- `AppTheme.vineAttemptedDark` — reserved attempted/error color for **dark** theme (soft cream mist)
- `AppTheme.getVineAttemptedColor(Brightness)` — helper to pick the correct variant
- `AppThemeExtension.vineAttempted` — theme extension property for attempted color

Guidelines:

- **Do not** add these colors to `VineColorPalette.colors` — they are reserved and must never be used as a regular vine color.
- **Do not** use these values for any non-error visuals (tap effects, grid dots, backgrounds, etc.).
- Blocked appearance is persistent: once a vine has been attempted and was blocked, it **remains shown with the attempted/error color for the rest of the level** (until the level resets or completes). This ensures the player can easily see which vines previously caused a failed attempt.
- Tests assert that these attempted colors are not present in the vine palette and that no level's `vine_color` resolves to them (`test/blocked_vine_color_test.dart`).
- Rendering components should consume `GardenGame.vineAttemptedColor` (updated by `GameScreen`) rather than referencing `AppTheme` directly.

Rationale:

- A distinct, reserved blocked color improves clarity when a vine is blocked so players can immediately recognize the error state regardless of the selected vine color or theme.

---

## Level Completion & Ending Animations (2026-12-23)

When a level or tutorial lesson is completed, the app displays a parchment level-complete panel (botanical frame + leaf ornaments, shared with Home) and plays a Flame animation (Pond Ripples or Ripple Fireworks):

- **Panel**: `ColorScheme.surface` card over a soft scaffold scrim; parchment grain + `assets/art/home/frame_*` vignette; a 44 px sprig above the title. `GardenLeafDivider` centers the seasonal artwork within 112 × 28 logical pixels. Each asset includes its own line.
- **Title**: Serif "Level Complete" in `ColorScheme.primary` (forest light / moss dark).
- **Encouraging HUD line**: `GardenEncouragingMessage` — full-width italic serif muted `onSurfaceVariant` (no side leaf flanks; botanical framing stays on the divider). Shown on **main-game** clears only — tutorials skip this parchment/message beat.
- **Flame FX**: Light screens tint rings with forest primary (`AppTheme.primarySeed`); dark screens use sage (`AppTheme.secondarySeed`).

---

## Illustrated vine colors (2026-12-23)

The rail renderer keeps the skin artwork after a failed clear. Shared color
filters preserve the texture shading and transparent edges. The arrow changes
from ivory to copper, the shaft loses saturation and the stem turns straw
gold. The same palette applies in both lighting modes. Flat keeps its solid
brown attempted color.

## Legacy painter color behavior

For premium themes (Classic, Cherry Blossom, Ethereal) that map custom watercolor or bioluminescent textures onto vector paths:

- **Default/Active State**: To present extremely vibrant, bright, and lush visuals, the active state modulates with pure white (`0xFFFFFFFF`), rendering the rich watercolor texture in its full original brightness in both light and dark modes (avoiding theme-aware color conversions that would otherwise darken the texture).
- **Dead/Attempted (Blocked) State**: The dead/attempted state modulates with the colored `calmColor` (e.g. moss green, sunset orange, etc.), which naturally acts as a deeper color filter, dimming and fading the texture beautifully without modifying the hue values.
- **Simple Theme Contrast**: Simple vector arrows maintain their standard theme-aware contrast compatibility (using standard high-contrast white in dark mode or black in light mode as calculated by `computeRenderColor`).

---

## Adding New Colors in the Future

When introducing new colors to the theme system, follow this structured approach:

### 1. Determine Color Type and Location

- **Brand Colors**: Add to `BRAND COLORS` section in `AppTheme` (rare, affects entire identity)
- **Semantic Colors**: Add to `SEMANTIC COLORS` section for UI states (success, warning, info)
- **Game-Specific Colors**: Add to `AppThemeExtension` for Flame/game rendering
- **Theme Variants**: Add light/dark pairs in theme color sections if needed

### 2. Implementation Steps

1. **Define Constants**: Add `static const Color` with clear documentation
2. **Add Helpers**: Create `get*Color(Brightness)` if theme-dependent
3. **Update Extension**: If game-specific, add to `AppThemeExtension` with `copyWith`/`lerp`
4. **Apply to Themes**: Include in `lightTheme`/`darkTheme` via `extensions` or `copyWith`
5. **Validate Contrast**: Use `AppTheme.getContrastRatio()` to ensure WCAG AA compliance
6. **Update Docs**: Add to this document with examples

### 3. Example: Adding a Warning Color

```dart
// In AppTheme
static const Color warningColor = Color(0xFFFFA000); // Amber for warnings

// In themes (if needed for outlines)
copyWith(outline: warningColor)

// Usage
Text('Warning', style: TextStyle(color: AppTheme.warningColor));
```

### 4. Dynamic Color Considerations

The `dynamic_color` package was removed (it was unused — the app ships
static `AppTheme.lightTheme`/`darkTheme` only). If system-wallpaper
theming is ever needed, re-add the package and gate it behind a
Riverpod provider with a static-theme fallback.

### 5. Testing Requirements

- Add contrast ratio tests for new colors
- Verify visibility in both light/dark themes
- Test with dynamic color enabled/disabled
- Update blocked vine color tests if new reserved colors added

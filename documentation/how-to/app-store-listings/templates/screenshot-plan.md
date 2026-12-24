# Store screenshots and website gallery

Updated 2026-12-23

## Rebuild from reviewed screenshots

The full-resolution JPEGs in `apps/parable-bloom-site/public/screenshots/` supply the website and both Play listings. With Pillow and the macOS system fonts installed, run these commands from the repository root. Neither requires Flutter, Gradle or an emulator.

```sh
python3 scripts/make_feature_graphic.py --bundle
python3 scripts/make_feature_graphic.py --christmas --bundle
```

The scripts write 1024 × 500 graphics to `apps/parable-bloom/assets/images/` and `play-garden.zip` and `play-christmas.zip` to `apps/parable-bloom/build/`. Each archive contains the English listing, one graphic and eight full-size JPEGs.

## Google Play selection

Both sets include daylight gameplay, home, level completion and the dark Journal. Garden adds both tutorials, dark home and dark completion. Christmas leads with Evergreen gameplay and Christmas home in both modes.

## Refresh source captures

On a separate Android development machine, use a dedicated emulator because screenshot mode seeds local progress and settings. Run `task release:android:screenshots` and review all 16 PNGs in `apps/parable-bloom/android/fastlane/screenshots/en-US/`. Check that each frame matches its name and has finished animating. Copy the reviewed PNGs into the same folder on the graphics machine. Run `python3 scripts/make_feature_graphic.py --site --device emulator_5554` to replace the JPEGs, substituting the source filename prefix. Inspect the gallery before rebuilding both bundles.

### Screenshot 1 (Search Result / Core Value) — Home

_The most important image, often the only one a user sees._

- **Visual Focus**: Home garden screen (`emulator_5554_01_home_light/dark.png`)
- **Top/Bottom Caption**: "Find peace in puzzles."
- **Notes**: Lead with light variant; logo + cross visible in header

### Screenshot 2 — Gameplay (mid-puzzle)

- **Visual Focus**: Board with vines mid-level (~1/3 cleared) (`emulator_5554_02_gameplay_light/dark.png`)
- **Top/Bottom Caption**: "Guide vines through gardens of grace."
- **Notes**: Shows Snake-like vine movement mid-puzzle; not a fresh or completed board

### Screenshot 3 — Level Complete

- **Visual Focus**: Level-complete bloom moment (`emulator_5554_03_win_light/dark.png`)
- **Top/Bottom Caption**: "Clear every vine to bloom the level."
- **Notes**: Celebration state converts best

### Screenshot 4 — Scripture Journal

- **Visual Focus**: Scripture journal (`emulator_5554_04_journal_light/dark.png`)
- **Top/Bottom Caption**: "Unlock the parables of Jesus."
- **Notes**: Key differentiator vs secular puzzlers; include in first 4 (visible without scrolling)

### Screenshot 5 — Settings (Theme toggle)

- **Visual Focus**: Settings screen, Appearance section, Theme tile (`emulator_5554_05_settings_light/dark.png`)
- **Top/Bottom Caption**: "Play your way — light or dark mode."
- **Notes**: Demonstrates light/dark mode toggle as a user-facing feature

### Screenshot 6 — Tutorial

- **Visual Focus**: Tutorial walkthrough screen (`emulator_5554_06_tutorial_light/dark.png`)
- **Top/Bottom Caption**: "A gentle walkthrough for first-time gardeners."
- **Notes**: Shows onboarding / ease of entry. Optional — drop if you need to stay under 8.

### Christmas home and gameplay

The four seasonal filenames end in `_christmas_light.png` or `_christmas_dark.png`. Check for the Christmas frame on home and pine needles, holly and gold arrowheads on the board.

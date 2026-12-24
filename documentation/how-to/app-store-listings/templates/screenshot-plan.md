# Store screenshots and website gallery

Updated 2026-12-23

## Generate graphics in GitHub Actions

After [the workflow](../../../../.github/workflows/marketing-graphics.yml) lands on the default branch, open [Actions → Marketing graphics](https://github.com/eng618/parable-bloom/actions/workflows/marketing-graphics.yml). Choose **Run workflow** and select the pushed branch containing the visuals you want. Local changes do not travel with the request.

| Capture fresh Android screens | Use when | Inputs |
| --- | --- | --- |
| Off (default) | Updating a banner, listing text or release ZIP | Reviewed JPEGs in `apps/parable-bloom-site/public/screenshots/` |
| On | Refreshing game screens after a UI, vine or seasonal change | A disposable Android emulator on the GitHub runner with seeded progress and dummy Firebase configuration |

With GitHub CLI, run **one** of these commands from the repo. Replace `develop` with the desired pushed branch. A new dispatch cancels an in-progress graphics run on the same branch.

```sh
gh workflow run marketing-graphics.yml --ref develop -f capture=false
gh workflow run marketing-graphics.yml --ref develop -f capture=true
```

Use the run link or GitHub completion notification. Once complete, download **marketing-graphics** from the run summary, or substitute the numeric run ID from the URL below.

```sh
gh run download RUN_ID -n marketing-graphics -D /tmp/parable-graphics-RUN_ID
```

The artifact expires after 14 days. Its paths start below `apps/`. Review the following files in the download directory.

- `parable-bloom-site/public/screenshots/` contains the website JPEGs.
- `parable-bloom/assets/images/` contains the standard and Christmas feature graphics.
- `parable-bloom/build/` contains `play-garden.zip` and `play-christmas.zip`. Each has English metadata, a 1024 × 500 PNG and eight 1080 × 2424 JPEGs.

Fresh runs also retain **android-captures** for seven days, including any PNGs saved before a failure. Inspect each scene against its filename. Check for system dialogs, faded transitions, the win card, the dark Journal and the Christmas details. The automated checks verify files and dimensions but cannot recognize scenes. Copy only reviewed JPEGs and graphics into the matching paths under `apps/` and inspect the diff. The workflow never commits, deploys or uploads to Google Play.

## Rebuild from reviewed screenshots

The full-resolution JPEGs in `apps/parable-bloom-site/public/screenshots/` supply the website and both Play listings. With Python 3 and Pillow installed, run these commands from the repository root. Neither requires Flutter, Gradle or an emulator. Linux CI uses the bundled Parable Display fonts. On macOS the script prefers Georgia and Arial when available.

```sh
python3 scripts/make_feature_graphic.py --bundle
python3 scripts/make_feature_graphic.py --christmas --bundle
python3 scripts/check_marketing_graphics.py
```

The scripts write 1024 × 500 graphics to `apps/parable-bloom/assets/images/` and `play-garden.zip` and `play-christmas.zip` to `apps/parable-bloom/build/`. Each archive contains the English listing, one graphic and eight full-size JPEGs.

## Google Play selection

Both sets include daylight gameplay, home, level completion and the dark Journal. Garden adds both tutorials, dark home and dark completion. Christmas leads with Evergreen gameplay and Christmas home in both modes.

## Review source captures

The hosted Fastlane lane saves 16 PNGs. Raw artifact names omit the device prefix shown in the examples below. The gallery uses the dark tutorial for Ethereal and the dark Journal for Scripture.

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

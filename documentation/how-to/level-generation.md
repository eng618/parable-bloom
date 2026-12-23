# How to Generate, Validate, and Repair Levels

This guide explains how to use the Go-based `level-builder` CLI tool to generate new puzzle levels, validate their solvability and structure, render ASCII/Unicode previews, and repair invalid level files.

---

## 1. Quick Commands Overview

The project provides Taskfile shortcuts for standard level operations:

```bash
# Validate all existing levels
task levels:validate

# Variety report for the shipped corpus (informational; exits 0 unless --enforce)
task levels:variety

# Time one generation of the opener, the last flourishing board, and the boss,
# and time the greedy solver on those boards
task lb:bench

# Validate all levels with exact solvability checks (A* / BFS search)
task levels:validate-solvable

# Generate all module levels
task levels:generate:all
```

---

## 2. Generating Levels

### Generating Module Batches (canonical flow)

Levels are generated per module (21 levels each; modules 1–72, 1512 levels,
shipped in `assets/levels/`)
following the canonical 21-per-module progression (`tools/level-builder/pkg/common/progression.go`):
5× Seedling, Sprout, Nurturing, Flourishing, then a Transcendent challenge.
Each of the five levels in a tier has its own grid, and the batch rotates a
motif (edge anchors, direction-first, center-out, a long border, then a
winding board). If that motif misses the contract, the batch tries the other
placers and records which one won.
Every newly generated level must pass acceptance gates before it is written:
structural rules, greedy solvability, 100% playable coverage, and the
new-ladder contract (scheduled grid, vine count, average length, short-vine
share at most 15%, mask at most 3%, four-way head balance, and a free-vine
share that falls from the first slot of a tier to the last). The files in
`assets/levels/` are on that schedule.

```bash
# Canonical flow: generate modules 1-5 (Levels 1-105) with the batch generator
task levels:generate:all

# Cloud expansions (21 levels per module; MaxModuleID=99):
#   modules 6-24  → Levels 106-504
#   modules 25-72 → Levels 505-1512 (~next 1k pack; 1008 levels)
START_MODULE=25 END_MODULE=72 ./generate_all.sh

# Or generate a single module (e.g., Module 1 = Levels 1-21)
./tools/level-builder/level-builder batch --module 1 --overwrite --verbose

# Deterministic LIFO run with per-level stats JSON (quality metrics included)
./tools/level-builder/level-builder batch --module 1 --lifo --overwrite --stats-out ./stats
```

---

## 3. Validating Levels

Levels must adhere to structural rules (4-connectivity, head orientation, boundary limits, 100% occupancy) and must be mathematically solvable.

### Structural Validation

Runs fast integrity checks across all level JSON files (ID-filename match,
canonical difficulty lock, occupancy ≥ spec with 5% tolerance, 100% playable
coverage, colors, structural rules):

```bash
./tools/level-builder/level-builder validate
```

### Solvability Validation

Proves a legal clearing sequence exists. A greedy fast-path handles the
common case (complete for current mechanics); exact BFS/A* covers ≤24-vine
levels and a heuristic covers larger ones:

```bash
./tools/level-builder/level-builder validate --check-solvable --use-astar --verbose
```

Validation statistics go to `logs/validation_stats.json`; solver results are
cached in `logs/validation_cache.json` (SHA-256 + SolverVersion).

---

## 4. Visualizing Levels (Rendering)

You can render visual grid previews in terminal using Unicode or ASCII formatting:

```bash
# Render level 1 in Unicode with coordinate labels
./tools/level-builder/level-builder render --id 1 --style unicode --coords

# Render from a specific file
./tools/level-builder/level-builder render --file apps/parable-bloom/assets/levels/level_1.json
```

---

## 5. Repairing Corrupted Levels

If a level JSON file is corrupted or fails validation:

```bash
# Dry run to inspect files that need repair
./tools/level-builder/level-builder repair --dry-run

# Repair files in-place using deterministic seed regeneration
./tools/level-builder/level-builder repair --overwrite
```

---

## 6. Uploading Levels to Firestore (dev → preview → prod)

Levels reach players over the air: `levels_{env}/{logicalId}` plus the
`configs_{env}/modules_4.1` and `configs_{env}/biblical_themes` registries. The
uploaders validate inputs locally first (mappings resolve, JSON parses,
1 MiB doc limits), write via BulkWriter with retry, and support resume.

```bash
# 0. Authenticate once (Admin SDK via ADC)
gcloud auth application-default login

# 1. Dry-run first (no writes, no credentials needed)
task firebase:levels:upload ENV=dev ARGS='--dry-run'
task firebase:themes:upload ENV=dev ARGS='--dry-run'

# 2. Dev: full upload, then verify in Singleton/console + in-app (APP_ENV=dev)
task firebase:levels:upload ENV=dev
task firebase:themes:upload ENV=dev

# 3. Re-run safely any time (skips docs already present)
task firebase:levels:upload ENV=dev ARGS='--only-missing'

# 4. Preview, verify, then prod (local backup first — no billing required)
task firebase:levels:upload ENV=preview
task firebase:themes:upload ENV=preview
task firebase:scriptures:upload ENV=preview
CONFIRM_PROD_BACKUP=yes node scripts/firebase/backup_firestore.js prod
CONFIRM_PROD_UPLOAD=yes task firebase:levels:upload ENV=prod
CONFIRM_PROD_UPLOAD=yes task firebase:themes:upload ENV=prod
CONFIRM_PROD_UPLOAD=yes task firebase:scriptures:upload ENV=prod
```

### Publishing just the 505–1512 pack

Verify that levels 1–504 are already present. Repeat the range upload in
dev and preview first. Check the transition from 504 to 505, offline replay
after a download, and completion of challenge 525 before publishing to prod.

```bash
CONFIRM_PROD_UPLOAD=yes node scripts/firebase/upload_levels.js prod --range=505-1512 --dry-run
CONFIRM_PROD_BACKUP=yes node scripts/firebase/backup_firestore.js prod
CONFIRM_PROD_UPLOAD=yes node scripts/firebase/upload_levels.js prod --range=505-1512 --only-missing --skip-registry
# After verifying the staged documents, publish the versioned registry.
CONFIRM_PROD_UPLOAD=yes node scripts/firebase/upload_levels.js prod --range=505-1512 --only-missing
```

The uploader publishes the **entire** versioned registry after writes succeed.
`--only-missing` skips existing level IDs without comparing their contents.
The legacy `configs_prod/modules` document stays untouched. Builds with
registry 4.1 also include the levels as bundled assets, so test cloud loading
with a missing asset or the repository regression test.

Notes:

- Old-ID docs (e.g. `lvl_seed_01`) remain alongside the new scheme after
  migration uploads; the app only reads mapped IDs, so they are harmless —
  delete them in the console if you want a tidy collection.
- `scripts/levels/check_scripture_texts.py` gates prod: KJV gaps fail,
  missing NET only warns (bundled-KJV fallback covers offline).
- Emulator testing: start a local Firestore emulator, then prefix any
  command with `FIRESTORE_EMULATOR_HOST="localhost:8080"` (prod guard is
  bypassed against the emulator).

## 7. Generator Resilience Workflow

When generating dense or complex levels (e.g. Transcendent 16x20 grids), the generator uses a layered resilience strategy:

1. **LIFO Center-Out Generation**: Generates initial vine placement guaranteeing partial solvability.
2. **Local Backtracking**: If high-coverage filler vines create deadlocks, attempts local step rollbacks.
3. **Incremental Solvability Checks**: Validates each added filler incrementally to reject harmful placements early.
4. **Cycle-Breaker Repair**: Analyzes the blocking graph for circular dependencies ($A \rightarrow B \rightarrow C \rightarrow A$) and removes offending pairs/triplets.
5. **Circuit Breaker Fallback**: Bounded state exploration limits prevent infinite loops during batch runs.

For deeper algorithmic details on solver mechanics, see:

- [Backtracking Algorithm](../explanation/level-builder/backtracking.md)
- [Blocking Heuristics](../explanation/level-builder/blocking_heuristics.md)
- [Circuit Breaker Orchestration](../explanation/level-builder/circuit_breaker.md)
- [Filler Phase Mechanics](../explanation/level-builder/filler_phase.md)
- [Incremental Solver](../explanation/level-builder/incremental_solver.md)
- [Level System Reference Specification](../reference/level-system.md)
- [System Architecture](../explanation/architecture.md)

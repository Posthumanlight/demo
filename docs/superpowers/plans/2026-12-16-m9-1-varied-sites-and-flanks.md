# Map generator: varied objective sites and a varied *flanks* middle (M9.1)

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:subagent-driven-development (recommended) or superpowers:executing-plans. Steps use checkboxes. **No commits:** the user commits; "commit" means leave the work in the working tree. At execution start, copy this plan to `docs/superpowers/plans/2026-12-16-m9-1-varied-sites-and-flanks.md`.

## Context

Generated maps (M9) place objective sites only on the centre column:
- `CENTRE` is the middle cell;
- `FLANK` is the pair on the centre column at ¼ and ¾ height;
- `PER_LANE` is each lane's path midpoint.

*Flanks* always gets the same solid centre block: a fixed `MapGenAreaRule` at 250–750 ‰. Battles therefore look alike. The user wants:
1. Objective sites anywhere: to the sides, diagonally, or both of a pair on one side.
2. A *flanks* middle that differs from map to map.

**Outcome:** site slots become data-driven random regions, and area rules can vary their size and outline per seed. Every map stays exactly fair, because writes are still orbit writes and sites still come in mirror pairs.

**Spec:** `docs/design/procedural-battle-maps.md` (§5.2, §8, §9), updated first.
**Base:** the uncommitted M9 working tree. **Raise with the user:** commit M9 before this starts.

## Decisions (Q&A, 2026-12-16)
- **Site positions are random within a region**, picked from the map's seed.
- **Pairs stay fair.** Any site that isn't its own image gets its mirror twin, as now (`MapSymmetry.images`).
  - "Both on one side" is a pair whose two sites sit in the same top or bottom half. `MIRROR` symmetry produces that: one site west, one east, on the same row.
  - Under `POINT`, the twin is diagonal.
- **Sites per map:** each slot has a count **range** (number of picks), so the total number of sites varies per map.
- **Region terms are relative to the armies:**
  - `depth`: per mille from your own deploy edge (0) to the centre column (1000);
  - `lateral`: per mille across the map, top (0) to bottom (1000).

  The generator picks in the west half (the representative side), and the image follows.
- **Spacing:** site clear areas never touch. Tiles are ≥ `max_footprint + 3` apart (Chebyshev), and a tile is ≥ 2 cells from any deploy-zone cell. A pick that breaks this is drawn again (up to 20 tries); after that the pick is skipped.
- **The *flanks* middle is shaped by noise.** The base rectangle's edges are randomly grown or shrunk within ranges, then the outline is roughened with `IntNoise`. It is still a blocked centre.
- **All three presets get the new site slots.**

### My calls (correct me if wrong)
- **One slot model replaces `CENTRE` / `FLANK` / `PER_LANE` (DRY).** `MapGenObjectiveSlot` becomes:
  - `count: Vector2i` (picks per slot; for `on_lane`, picks per lane);
  - `depth: Vector2i` and `lateral: Vector2i` (per mille ranges);
  - `on_lane: bool` (candidates are restricted to lane path cells; `lateral` is ignored);
  - `role: StringName`.

  CENTRE becomes `depth (1000,1000), lateral (500,500)` and FLANK becomes `depth 1000, lateral 250`, so the old rules are just data.
  - The `Rule` enum is removed.
  - Shipped presets and test fixtures are migrated.
- **One placement routine for both callers.** `SitePlacer.place(ctx, slots)` is used by `BlueprintStep` (area slots, after the barriers) and by `LaneStep` (lane slots, after carving). Both reuse `BlueprintStep.place_sites` for orbit expansion, reserved squares and row-major order. The routine is renamed and moved into `SitePlacer` as a static.
- **Candidates** are representative-half cells inside the depth × lateral box:
  - the cell's role is FREE, KEEP_OPEN or LANE, never BARRIER or DEPLOY, so sites don't punch holes in walls;
  - for `on_lane`, only that lane's path cells;
  - row-major order; the pick is `ctx.random.roll(0, n−1)`.

  Draw order: per slot, `count` first, then the index for each pick.
- **Depth → x:** `x = d0 + (cx − d0) · depth / 1000`, where `d0` is the zone's inner column + 1 and `cx = (W−1)/2`. The candidate box is the cells whose x and y fall inside the two mapped ranges. A depth-1000 site sits on the centre column, and a self-image site (the centre cell, or any centre-column cell under MIRROR) counts once.
- **Area-rule variation (generic, so any preset can use it).** `MapGenAreaRule` gains:
  - `grow: Rect2i` (per mille deltas, min and max per edge, drawn once per edge pair from `ctx.random`; the orbit write keeps symmetry);
  - `rough_depth: int` (cells);
  - `rough_pct: int` (0–100).

  Cells within `rough_depth` of the outline flip in or out when `IntNoise` at that cell passes the threshold, decided on representatives. Defaults (all 0) keep today's behaviour exactly.
  - Validation: `rough_depth` < half the rect's smaller side, so the block can't be cut through.
  - Max routes is still enforced by the existing checks and the thicken repair.
- **Generator version:** new RNG draws change the golden maps, so `GENERATOR_VERSION` goes 1 → 2. Golden maps are re-pinned (observed once).
- **Preset data:**

  | Preset | Site slots | Middle |
  |---|---|---|
  | `open` | centre (1); random pair count (1,2), depth 450–850, lateral 100–900 | — |
  | `chokepoints` | centre (1); pair between the west wall and the centre: count (1,1), depth 650–950, lateral 100–900 | — |
  | `flanks` | `on_lane`: count (1,1) per lane, depth 400–900 | centre block `grow` x −100..+50 ‰ per side, y −100..0 ‰ per side (never past the lane rows); `rough_depth` 2, `rough_pct` 35 |

  Tuning in the execution task may change these values; each change is recorded with its reason.

### Issues raised
- **M9 is uncommitted** (≈ 72 changed paths). Commit it first so this change reviews as its own diff.
- **Fewer or more sites change scoring pace.** "Take and hold" scores 5 VP per owned site per round, so 3–5 sites shorten games under a 60 VP cap. That's a scenario-tuning question; the demo scenario is hand-made and unaffected.
- **Each pair has a "home" site and a "far" site.** Under `POINT` one site of each pair is nearer each army. That is fair overall, but the near site is easy to take. The `depth` band lets designers keep pairs near the centre if that feels wrong.
- **Site letters change per map** (A, B, C… row-major). Secondaries reference sites by id, so this is fine; just don't expect "B" to be the middle.
- **Large armies:** deeper zones shrink the room left for depth bands. If a band is empty after the zones, the slot is skipped, and `metrics` records `skipped_site_picks` so tuning can see it.

## Global Constraints
- Same as M9:
  - `sim/mapgen/` stays pure (`RefCounted`/`Resource`) and integer-only;
  - all randomness through `ctx.random` (`MapGenRandom`), deterministic order (row-major, documented draw order);
  - every canvas write is an orbit write;
  - leak traps (CLAUDE.md);
  - read preset sub-resources only via `*_or_default()`;
  - Edit tool for GDScript;
  - no commits; leave `docs/factions/` alone.
- Commands as in CLAUDE.md:
  - `--import` after new `class_name`;
  - the full GUT suite (report the count, no "leaked" lines) plus changed files alone with `-gselect`;
  - the verbose boot clean;
  - `tools/mapgen_preview.gd` per preset.
- **Fallback rate stays < 5 %** per preset in the 200-seed tool sweep, and **0 fallbacks** in the suite sweep.

## Review Focus
1. **Symmetry and fairness:**
   - every placed site's image is a site;
   - FairnessCheck passes on symmetric maps;
   - a pair under MIRROR lies on one row;
   - a self-image site (the centre) is placed once.
2. **Spacing:** no two sites closer than `max_footprint + 3`; no site within 2 of a deploy zone; reserved squares never overlap a deploy zone.
3. **Determinism:**
   - the same seed gives the same sites and outline;
   - the documented draw order;
   - goldens re-pinned with `GENERATOR_VERSION 2`.
4. ***Flanks* stays *flanks*:** across seeds the middle differs (outline cells differ between at least 2 of 3 seeds), yet `routes` = 2 and no lane crosses the block.
5. **Edge cases:**
   - an empty band skips the slot and records it;
   - `max_footprint` 3 on small maps;
   - the old enum gone from every `.tres` and test.

---

### Task 0: Docs (spec first)
- [ ] `procedural-battle-maps.md`:
  - §5.2: the new slot model (depth/lateral bands, `on_lane`, count ranges, spacing, candidate roles, draw order);
  - §5.3: lane slots placed after carving;
  - §8: the preset fields (`MapGenObjectiveSlot`, `MapGenAreaRule.grow/rough_*`);
  - §9.1, §9.2, §9.6: the new site and middle descriptions;
  - §10: the version bump.
- [ ] `objectives-and-victory.md` §3.1: generated sites come in fair pairs anywhere in the slot's band.

### Task 1: Unified site slots and `SitePlacer`
**Files:**
- Modify: `sim/mapgen/map_gen_objective_slot.gd` (new fields; remove `Rule`; `validate`: ranges ordered, within 0..1000, count ≥ 0).
- Create: `sim/mapgen/site_placer.gd` (`SitePlacer`, statics), which takes over `BlueprintStep.place_sites`.
- Modify: `steps/blueprint_step.gd` (area slots), `steps/lane_step.gd` (lane slots), `map_metrics.gd` (`skipped_site_picks: int` in `to_dict`).
- Migrate the presets' slots minimally, keeping today's positions with fixed ranges, so this task's goldens only change where draws change.

**Produces:**
- `SitePlacer.place(ctx, slots: Array[MapGenObjectiveSlot], lane: int = -1)`.
- `SitePlacer.candidates(ctx, slot, lane) -> Array[Vector2i]` (public for tests).
- `SitePlacer.add_sites(ctx, tiles, roles)` (the old `place_sites`).

- [ ] **Step 1: Failing tests** (`tests/sim/mapgen/test_site_placer.gd`):
  - the CENTRE-as-data slot gives (8,6) on 17×13;
  - the FLANK-as-data slot gives (8,3)/(8,9);
  - a random area slot under POINT gives a diagonal pair, and under MIRROR a same-row pair;
  - spacing and zone-distance rules hold over 50 seeds;
  - BARRIER and DEPLOY cells are never candidates;
  - an empty band skips and counts in `skipped_site_picks`;
  - same seed → same sites;
  - `on_lane` sites lie on lane path cells within the depth band;
  - the count range is respected.
- [ ] **Steps 2–4:** FAIL → implement → `--import` → full suite green. Fix tests that used the old enum.

### Task 2: Varied area rules (size jitter and rough outline)
**Files:**
- Modify: `sim/mapgen/map_gen_area_rule.gd` (`grow`, `rough_depth`, `rough_pct`, `validate`).
- Modify: `steps/blueprint_step.gd` `_write_rect`. Move it into a small static `AreaShaper.cells(ctx, rule) -> Array[Vector2i]` (representative cells), so keep-open and barrier rects share it.

**Draw order:** per rule, the left/right edge delta, then the top/bottom delta (one draw per mirrored edge pair). The rough outline uses `IntNoise` (no draws) with a salt per rule index.

- [ ] **Step 1: Failing tests** (`tests/sim/mapgen/test_area_shaper.gd`):
  - defaults (0) reproduce today's rect exactly;
  - grow ranges move edges within bounds;
  - the outline differs between seeds while the canvas stays symmetric;
  - `rough_depth` never cuts the block through (every row and column of the base block keeps a blocking run of at least `min_side − 2·rough_depth`);
  - same seed → same cells.
- [ ] **Steps 2–4:** FAIL → implement → green.

### Task 3: Presets, version, goldens, sweep tuning
**Files:**
- `data/mapgen/presets/{open,chokepoints,flanks}.tres` (the table above);
- `MapGenerator.GENERATOR_VERSION` → 2;
- `tests/sim/mapgen/test_map_presets.gd` (re-pin goldens, observed once);
- `tests/sim/mapgen/test_map_sweep.gd`: add the Review Focus 1–2 property asserts per map:
  - every site's image is a site;
  - spacing and zone distance;
  - for *flanks*, routes == 2 and lanes don't cross the block.
- Add the Review Focus 4 test: *flanks* outlines differ across seeds 1–3.

- [ ] **Step 1:** Failing tests: the new property asserts and the variety test.
- [ ] **Step 2:** Set the data, tune until the suite sweep has 0 fallbacks and the 200-seed tool sweep stays < 5 % per preset. Record every value change.
- [ ] **Step 3:** Full suite green. Paste one preview map per preset for seeds 1–3 into the report.

### Task 4: CLAUDE.md and verification
- [ ] CLAUDE.md Map generation bullet:
  - site slots are depth/lateral bands placed by `SitePlacer`;
  - area rules vary via `grow` / `rough_*`;
  - `GENERATOR_VERSION` 2.
- [ ] Verification:
  - `--import`;
  - the full suite green with the count, no leaks;
  - changed files alone;
  - the boot is clean;
  - the preview tool for each preset at a few seeds.
  - **Manual:** in the sandbox, Generate each preset at several seeds; sites appear off-centre in fair pairs, and the *flanks* middle changes shape.

## Execution: subagents or native
**Recommendation: subagent-driven, as in M9, with Tasks 0 and 4 done natively.**
- **Why subagents:**
  - Three code tasks that change shared generator code and every preset's output.
  - Symmetry, spacing and determinism slips would be pinned into new goldens.
  - Independent review per task caught exactly that class of bug in M9.
  - This conversation is long, so native work would compact mid-way.
- **Models and review:**
  - sonnet for Tasks 1–2;
  - opus for Task 3, which tunes against the sweep;
  - one combined review per task;
  - an opus final review.
- **Native would be fine** if the user prefers speed: the scope is about a third of M9.

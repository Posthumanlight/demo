# Attacks and damage

**Status:** Implemented: the basic attack (§1), distance (§2), line of sight (§3), the damage pipeline
(§4), death with corpse records (§6) and the attack's `consumes_action` / `ends_turn` flags
([turn-order-and-actions.md](turn-order-and-actions.md)), move-then-attack as one order (§1.1), conditional
bonuses such as "+25 % vs [Infantry]" and damage hooks with a full trace (§4.5). Abilities can deal damage (§4.1), commanders can be the source, and area damage is implemented (§5).
Resurrecting corpses is implemented by the `resurrect` operation ([abilities.md](abilities.md) §6).

---

## 1. The basic attack

Every unit has a built-in **Attack** ability ([abilities.md](abilities.md)):

| Property | Value |
|----------|-------|
| Tags | [Attack] plus [Melee] if `attack_range` is 1, otherwise [Ranged] |
| Target | One hostile unit within `attack_range` (§2); ranged attacks also need line of sight (§3) |
| Flags | `consumes_action`, `ends_turn` ([turn-order-and-actions.md](turn-order-and-actions.md) §3.1) |
| Operation | `deal_damage` with `attack × count` as the base amount (§4) |

- **Melee** = the target's footprint is adjacent to the attacker's footprint (including diagonally). A melee
  unit typically moves next to its target and attacks in the same turn.
- **Ranged** attacks work at any distance up to `attack_range`, **including adjacent targets**. There is no
  minimum range and no penalty for being engaged.
- **No retaliation by default.** A defender only strikes back if it has a reaction ability that says so
  (e.g. [Counterattack]: "once per round, after being attacked in melee, attack the attacker";
  [abilities.md](abilities.md) §8).
- Unit types may replace the basic attack (different tags, flags or extra operations); other abilities can
  deal damage through the same `deal_damage` operation.

### 1.1 Move, then attack

A unit that isn't in range yet can **move and attack in one order**: the attack order carries an optional
`path` (the same full path a move order carries). It is one order, so it is all or nothing:

- The whole order is **validated before anything happens**: the path step by step (as a move order), then the
  target from the path's last anchor (range, line of sight). If either fails, nothing changes.
- It costs the turn's move as well as the attack's own flags (one move per turn still applies).
- It resolves in stages: the move, its triggers, then the attack. If a trigger during the move makes the attack
  illegal (the attacker or the target died, the target is no longer in range), the attack is **interrupted**:
  an `order_interrupted` event records why, no attack is made, and the order's full cost is still paid, so the
  turn ends (as walking into a trap would).
- Victory is checked after each stage ([objectives-and-victory.md](objectives-and-victory.md) §1). If the move
  ends the battle (e.g. its site capture takes an alliance over the VP cap), `battle_ended` is the order's last
  event and no attack is made (the cost is still paid, as above).

---

## 2. Distance and range

Distance between two units is measured between their **footprints**, in tiles, consistent with movement
costs (a diagonal counts as 1.5):

```
for a pair of cells:  d = max(|dx|, |dy|) + floor(min(|dx|, |dy|) / 2)
between footprints:   the smallest d over all pairs of cells (one from each footprint)
```

| Offset (dx, dy) | Distance |
|-----------------|----------|
| (1, 0), (1, 1) | 1 (adjacent) |
| (2, 0), (2, 1) | 2 |
| (2, 2) | 3 |
| (4, 3) | 5 |

- **Range is a hard limit**: a target is in range if its distance ≤ the ability's range (`attack_range` for
  the basic attack). Nothing beyond it can be targeted, and there is no penalty within it.
- The same distance is used by abilities, auras and the `distance` condition
  ([conditions-and-events.md](conditions-and-events.md) §2).

---

## 3. Line of sight

Ranged attacks and abilities marked `requires_line_of_sight` need line of sight (LOS) to the target.
Melee attacks (range 1) never do. Commanders ignore it ([commanders-in-battle.md](commanders-in-battle.md) §4).

Line of sight is **binary**: there are no heights. A cell either takes part in line of sight or it doesn't.
All of it lives in one place in the sim (`sim/sight/`, `LineOfSight.can_see`); attacks, abilities, the line
area shape and the map generator's metrics all use it.

### 3.1 Who needs a line (exemptions)

Exemptions are tags ([tags.md](tags.md)); rules check these effect tags, never a unit kind.

| Tag | Effect |
|-----|--------|
| `ignores_line_of_sight` | This unit's own shots and abilities need no line of sight. |
| `always_visible` | Shots and abilities aimed at this unit need no line of sight. |
| [Towering] | Grants both: it sees over everything and is seen over everything. It still blocks its foes' lines (§3.2). |
| [Artillery] | Grants `ignores_line_of_sight`: it fires blind, but others still need line of sight to hit it. |

An exempt check is fully exempt: it skips concealment (§3.3) as well as blocking.

### 3.2 What blocks a line

- **Terrain** whose `sight` is `blocks` ([combat-map.md](combat-map.md) §3): the high wall. The low wall is an
  impassable but see-through barricade; water and forest never block a line passing through them.
- **Units hostile to the viewer** (the shooter). Friendly units never block, so ranged units can fire past their
  own front line. The viewer and the target themselves never block. In battles with more than two sides,
  "hostile" is always relative to the viewer: a unit allied to the target but hostile to the viewer blocks.
- Two tags override the side rule:

  | Tag | Effect |
  |-----|--------|
  | `blocks_sight` | Blocks every viewer's lines, friend or foe. |
  | `never_blocks_sight` | Blocks no one's lines. |

  A unit with both blocks (`blocks_sight` wins).
- Flying units get no exception: a hostile flyer blocks like any unit.

### 3.3 Concealment (forest)

- A unit whose **whole footprint** stands on terrain whose `sight` is `conceals` (forest) is **concealed**: it can't
  see out and can't be seen. This holds from outside the forest **and** from inside the same forest.
- A unit only partly in forest (e.g. a 2x2 with 3 of its 4 cells in forest) is not concealed.
- Forest never blocks a line that merely passes through it.
- For a move-then-attack (§1.1) the shooter's concealment is judged at its planned anchor.

### 3.4 Tracing a line

- A line goes from the **centre of a shooter cell** to the **centre of a target cell** and passes through
  every cell it crosses (a "supercover" line; computed with integer math).
- If the line passes **exactly through a corner** between cells, it is blocked there only if **both** cells
  diagonal to that corner block. **Proposed.**
- The shooter's and the target's own footprint cells never block.
- **Multi-tile units:** LOS exists if **any** shooter cell has a clear line to **any** target cell.

```
S shooter, T target (both 1x1). W high wall, w low wall, ^ forest,
E unit hostile to S, F unit friendly to S.

  S . . . T     clear
  S . W . T     blocked: high wall
  S . w . T     clear: the low wall is see-through
  S . ^ . T     clear: the line only passes through forest
  S . E . T     blocked: a unit hostile to the shooter
  S . F . T     clear: friendly units never block
  S . . . T     with T on a forest cell (^) whose whole footprint is forest: concealed, blocked
  . W . . .
  S . . . T     clear: the line stays in its row and never crosses the W above
```

A ranged unit can shoot past its own lines, but enemies screen each other: it has to find a gap, move, or be
[Towering] / [Artillery].

---

## 4. Damage

All damage, from attacks or abilities, goes through one **damage pipeline**. Values are integers; each
step rounds down.

### 4.1 Base amount

The `deal_damage` operation defines its base per creature and how it scales:

- Basic attack: `attack × count`.
- Abilities: e.g. `stat(source, attack) × count × 50 %` (a weaker area attack), a flat amount (a mine
  dealing 40), or `stat(source, X) × count` for a custom stat.
- **Implemented:** an ability's amount is `flat + Σ stat(role) × percent` ([abilities.md](abilities.md) §6.1),
  or the basic attack's pipeline at a percent (Line Shot: 75 %). A **flat amount has no stack scaling**, and it
  **Proposed:** crits only if the source has `crit_chance` (commanders have none, so their skills never crit). The
  target's defence still reduces it through the normal pipeline (§4.2).
- The source can be a **commander** (off the grid): `source_anchor` is then absent, so position-dependent
  damage doesn't apply to it. Example: Strike deals 15 + 3 × `magic`.

**Stack scaling comes before percentages**: the per-creature value (base stat + flat modifiers) is multiplied
by `count` first, and percentage modifiers then apply to the total. This way a +25 % bonus on attack 3 isn't
lost to rounding (3 × 125 % would round back to 3 per creature). This is how per-creature stats
(`per_creature = true`) feed into damage ([units-and-stats.md](units-and-stats.md) §3).

### 4.2 Pipeline

```
1. base     = (per-creature value + flat mods) × count       (§4.1)
2. bonuses  = floor(base × (100 + Σ percent mods) / 100), then multiply mods
              (conditional mods on the attacker, e.g. +25 % vs [Cavalry], are active here)
3. critical = if roll(1..100) ≤ crit_chance:  floor(dmg × crit_multiplier / 100)
4. defence  = D = max(0, target.defence − source.armor_penetration)
              dmg = floor(dmg × K / (K + D))                  K = 100 (global, tunable)
5. taken    = floor(dmg × target.damage_taken / 100)
6. minimum  = if base > 0 and dmg < 1 and damage_taken > 0:  dmg = 1
   hooks    = before-phase damage hooks, in listener order (§4.5); they may set any amount ≥ 0
7. apply    = remove dmg HP from the target stack (units-and-stats.md §1)
```

- The **minimum rule** protects the stat pipeline only: defence and rounding never turn a real hit into 0.
  Hooks run after it, so an effect that absorbs everything (a full shield) does bring the damage to 0.

- **Critical hits**: **one roll per attack** for the whole stack, using the battle's random generator. In
  an area attack, each target hit gets its own roll. The generator is used only when `0 < crit_chance < 100`:
  `crit_chance` 0 never crits and 100 (or more) always crits, both without a roll.
- **Defence** gives percentage reduction with diminishing returns and never reaches 100 %. `K` is a single
  constant in the sim (`DamageCalculator.DEFENCE_K`); it moves to rules data when balancing starts.

  | Effective defence D | 0 | 10 | 25 | 50 | 100 | 200 | 300 |
  |---|---|---|---|---|---|---|---|
  | Damage taken (K = 100) | 100 % | 91 % | 80 % | 67 % | 50 % | 33 % | 25 % |

- **Armor penetration** lowers the target's defence for this hit only, never below 0.
- Abilities may set `ignores_defence` (skip step 4) for "true damage". **Immunity** is
  `damage_taken = 0` (for example from an effect active only against [Fire] abilities).

### 4.3 Worked example

10 Troopers (`attack 6`, `armor_penetration 5`, passive "+25 % attack vs [Infantry]") attack 8 Guards
(`hp 12`, `defence 20`, [Infantry]).

```
base     = 6 × 10                    = 60
bonuses  = floor(60 × 125 / 100)     = 75
critical = no crit                   = 75          (on a crit: floor(75 × 150 / 100) = 112)
defence  = D = 20 − 5 = 15;  floor(75 × 100 / 115) = 65   (crit: floor(112 × 100 / 115) = 97)
apply    = Guards 96 HP → 31 HP: 3 Guards left (top_hp 7), 5 killed   (crit: 97 ≥ 96 → all 8 killed)
```

### 4.4 Preview

Because only critical hits are random, the client shows an exact preview before the player commits:
**damage and kills without a crit, and with a crit**, plus the crit chance. Preview uses the same sim code
as resolution (no duplicated formula in the client).

- For a move-then-attack (§1.1), the preview is computed from the **planned anchor**: the damage request
  carries the anchor the attack is made from (`DamageRequest.source_anchor`), and position-dependent rules
  (cover, flanking; future) read it, never the unit's current anchor.
- Triggers along the path (a mine) are not predicted: the preview assumes the move isn't interrupted.

### 4.5 Hooks and trace

- **Before phase:** after the minimum rule (step 6) and before HP is removed, every damage application runs
  the registered **damage hooks** in listener order ([conditions-and-events.md](conditions-and-events.md) §4.2,
  §4.5). A hook can lower or raise the pending amount (a shield, a reduction), down to exactly 0, or cancel
  the damage (`cancel`: "the hit is negated", flagged in the trace). Hooks are pure, so the preview includes
  them.
- **After phase:** the resulting `damage_dealt` (and `unit_died`) events go through the event queue, where any
  number of triggers can react: deal damage back, heal, apply an effect…. Damage caused by a trigger runs
  through this same pipeline, so it is traced and can trigger further rules (up to the chain limit).
- **Trace:** each application records an ordered **damage trace**, carried by `damage_dealt` and shown in the
  preview. It lists every step:
  - the base (stat × count);
  - each modifier contribution with its source (e.g. `ability:anti_infantry +100 %`);
  - the ability percent;
  - crit, defence (with armor penetration) and damage taken (with their modifiers);
  - the minimum rule;
  - each hook's change.

  Each entry has the value before and after.

---

## 5. Area damage

**Implemented.**

- Abilities with an area hit every unit matching their area filter in the area
  ([abilities.md](abilities.md) §5). Friendly fire happens only if the filter includes friendly units.
- Each affected unit is resolved separately, through the full pipeline, in a fixed order: distance from the
  area's origin, then unit id.

---

## 6. Death

- A stack whose `count` reaches 0 **dies**: a `unit_died` event fires and the unit leaves the grid
  immediately (its cells are free for movement this same turn).
- Its effects are removed; auras it emitted end; triggers listening to its own death (`unit_died` with
  `self` as the unit) still fire once.
- **A dead stack can't be damaged.** Damage aimed at a unit that is no longer alive (e.g. a trigger that hits
  "the target" again after the first hit killed it) does nothing and produces no events, so a unit dies
  exactly once. Triggers can still read the corpse (its side, tags, last anchor).
- The dead stack leaves a non-blocking **corpse** record (unit type, side, `starting_count`, last anchor).
  A `resurrect` operation can target a corpse of the caster's side and bring the stack back on its place if the
  footprint is free, or in the nearest free footprint ([abilities.md](abilities.md) §6).

---

## 7. Open questions

- Should an adjacent unit always count as seen (today a ranged unit can't shoot an adjacent enemy concealed in
  forest, while a melee unit can hit it)?
- Should ranged attacks against adjacent targets have any drawback (currently none)?
- Can a corpse be resurrected after the battle (adventure map) or only during it?

# Units and stats

**Status:** Implemented: stat catalog, stat modifiers, unit definitions with inheritance, stack health
math, resource pools, the shared stat-change service. Not yet: conditional modifiers' concrete conditions,
`scale_by_stacks` (comes with effects).

A unit on the battle grid is a **stack** of identical creatures (HOMM3-style). Its numbers come from an
**open stat system**: a fixed set of core stats plus any number of additional stats added as data.

---

## 1. Stacks

A unit (stack) has:

| Field | Meaning |
|-------|---------|
| `unit_type` | The unit definition (stats, tags, abilities). |
| `count` | Living creatures in the stack. |
| `top_hp` | Current HP of the "top" creature, `1..hp`. All other creatures are at full HP. |
| `starting_count` | `count` when the battle started. Caps resurrection. |
| `side` | Owning side. |
| `anchor` | Position on the grid ([combat-map.md](combat-map.md) §4). |
| effects, ability state | Active effects ([effects.md](effects.md)); cooldowns and charges ([abilities.md](abilities.md)). |
| pools | Current values of resource pools such as energy (§5). |

- **Total HP** of a stack = `(count − 1) × hp + top_hp`.
- **Taking damage** removes HP from the total, then recomputes the stack:
  ```
  total     = max(0, total − damage)
  count     = ceil(total / hp)          (0 if total is 0)
  top_hp    = total − (count − 1) × hp
  killed    = old count − count
  ```
- **A stack with `count = 0` is dead**: it leaves the grid immediately ([attacks-and-damage.md](attacks-and-damage.md) §6).
- **Damage output scales with `count`** at the moment of the attack, so damaged stacks hit back weaker.
- **Healing** raises `top_hp` only, never above `hp`; it never revives creatures. Bringing creatures back is a
  separate **resurrect** operation, which can raise `count` up to `starting_count` ([abilities.md](abilities.md) §6).
  A **destroyed** stack can also return from its corpse (on its old cells if free, otherwise on the nearest
  free ones), with the HP the operation gives, again capped by `starting_count`; it acts from the next round.

- **Max HP changes** (a modifier on `hp` is added or removed): every creature gains or loses the same amount.
  Full-HP creatures simply stay full; the top creature's HP moves by the change and is clamped to `1..hp`.
  A max-HP change **never kills** a creature and never changes `count`.

### Example

Guards: `hp 12`, `count 8`, `top_hp 12` → total 96. They take 57 damage → total 39 → `count = ceil(39/12) = 4`,
`top_hp = 39 − 3×12 = 3`. Four guards died.

The 4 Guards then get "+5 max HP": `hp 17`, `top_hp 8` → total 59. When the buff ends: `hp 12`, `top_hp 3`
→ total 39 again. If they had taken more damage meanwhile (say `top_hp 2` at `hp 17`), losing the buff
leaves `top_hp` at the minimum of 1 instead of killing.

---

## 2. Stats

### 2.1 Stat definitions

Every stat is a **stat definition** (data), not a hard-coded field:

| Property | Meaning |
|----------|---------|
| `id` | Stable `snake_case` id, e.g. `armor_penetration`. |
| `display_name`, `description`, `icon` | UI. |
| `default` | Value for units that don't define it. |
| `default_from` | Optional: another stat whose base value is the default. |
| `min`, `max` | Clamp applied to base values and after all modifiers (e.g. `crit_chance` 0..100). |
| `modifiable` | `false` for stats that must never change in battle (e.g. `size`). |
| `per_creature` | `true` if the value describes one creature (hp, attack), for UI ("6 × 10 creatures"). |

All stat definitions live in one **stat catalog** (`godot_files/data/stats/stat_catalog.tres`), together
with the resource pool definitions (§5). The catalog must contain every core stat (§2.2).

A unit type lists **base values** only for the stats it needs; every other stat uses its definition's
`default`. Adding a new stat means adding a definition to the catalog and having some rule read it, never
changing the unit code.

All stat values are **integers**. Percentages are stored as whole percent (`150` = 150 %).

### 2.2 Core stats

| id | Default | Meaning | Used by |
|----|---------|---------|---------|
| `hp` | 1 | HP per creature. | Stack math (§1). |
| `attack` | 0 | Damage per creature for the basic attack. | [attacks-and-damage.md](attacks-and-damage.md) |
| `defence` | 0 | Reduces incoming damage by a percentage with diminishing returns. | attacks-and-damage.md §5 |
| `attack_range` | 1 | Range of the basic attack in tiles. `1` = melee (adjacent only). Hard limit. | attacks-and-damage.md §2 |
| `speed` | 0 | Turn order: higher acts earlier in each round. | [turn-order-and-actions.md](turn-order-and-actions.md) |
| `movement` | 0 | Movement allowance in tiles; budget = `movement × 2` cost units. | [combat-map.md](combat-map.md) §6 |
| `size` | 1 | Footprint is `size × size` cells (1–3). Not modifiable. | combat-map.md §4 |

### 2.3 Standard additional stats

Shipped with the base game; more can be added as data at any time.

| id | Default | Meaning |
|----|---------|---------|
| `armor_penetration` | 0 | Subtracted from the target's `defence` before reduction. |
| `crit_chance` | 0 | Percent chance (0–100) that an attack is a critical hit. |
| `crit_multiplier` | 150 | Damage percent on a critical hit. |
| `max_energy` | 0 | Caps the `energy` pool (§5). |
| `energy_regen` | 0 | Energy gained at the start of the unit's turn. |
| `damage_taken` | 100 | Percent of incoming damage actually taken (e.g. 80 = −20 %). |
| `actions_per_turn` | 1 | Actions the unit has each turn (0..10), spent by the basic attack and by abilities that consume an action ([turn-order-and-actions.md](turn-order-and-actions.md) §3). Commanders have it too. |

Current energy is not a stat: it is the `energy` **pool** (§5).

---

## 3. Stat modifiers

Effects, passive abilities, auras and commanders change stats through **modifiers**. A modifier is data:

| Field | Meaning |
|-------|---------|
| `stat` | Which stat. |
| `kind` | `add` (flat), `percent` (additive percent), `multiply` (percent multiplier), `set` (override). |
| `value` | Integer. For `percent`: `+20` = +20 %. For `multiply`: `50` = ×0.5. |
| `condition` | Optional: only active when the condition holds ([conditions-and-events.md](conditions-and-events.md)). |
| `scale_by_stacks` | For stacking effects: multiply `value` by the effect's stack count. |

### 3.1 Evaluation order

The effective value of a stat for a unit is computed fresh whenever it is read:

```
1. base        = unit type's base value (or the stat default)
2. flat        = base + Σ add
3. percent     = floor(flat × (100 + Σ percent) / 100)
4. multipliers = for each multiply, in a fixed order: value = floor(value × m / 100)
5. set         = if any set modifiers: the one applied last wins
6. clamp       = clamp(value, min, max)
```

- **Fixed order** for step 4 and 5: modifiers are ordered by source application order (the battle keeps
  a monotonically increasing application counter), never by dictionary order.
- `modifiable = false` stats skip steps 2–5.
- **Base values never change during a battle.** Every change, including permanent ones ("Acid: −2 defence
  for the rest of the battle", "Devour: +5 max HP"), is a modifier with its own **source**. So every value can
  be traced to where it comes from, and removing a source removes exactly its modifiers.
- Every stat change in the game goes through one shared service, which also applies the consequences (a
  max-HP change shifts the stack's health, §1; a lower pool maximum clamps the pool, §5).

### 3.2 Conditional modifiers

Many modifiers only apply in a context: "+25 % attack against [Cavalry]", "+2 defence while standing in
[Forest]". A modifier's `condition` is evaluated against the **current interaction** (attacker, target,
ability) when the stat is read for that interaction. Outside any interaction (e.g. the stats panel) the UI
shows the unconditional value and lists conditional bonuses separately.

---

## 4. Unit type definition

A unit type is one data file (`godot_files/data/units/<faction>/<family>/<id>.tres`, §4.3) holding:

- `id`, `display_name` (models and colours are mapped on the client by `id`).
- `parent`: optional unit type this one is a **variant** of (§4.1).
- `stats`: a map from stat id to base value, listing **only values that differ** from the stat default (or
  from the parent).
- `tags` (added) and `tags_removed` ([tags.md](tags.md)).
- **Abilities**: active, passive, trigger, aura and reaction abilities ([abilities.md](abilities.md)). Every unit
  implicitly has the basic **Attack** ability. *(Not implemented yet.)*
- `movement_mode` ([combat-map.md](combat-map.md) §7).

The `count` of a stack comes from the army on the adventure map (or the scenario placement), not from the
unit type.

### 4.1 Variants

A variant names a `parent` and lists only what differs. Chains (`Elite` → `Veteran` → `Recruit`) are allowed;
a cycle is a data error.

| Field | Combined how |
|-------|--------------|
| `stats` | Parent's values, then the child's override them (per stat). |
| `tags` / `tags_removed` | Parent's tags, then the child adds `tags` and removes `tags_removed`. |
| `display_name`, `movement_mode` | Inherited when left empty. |

```
recruit:      stats {hp: 10, attack: 3, defence: 2, speed: 6, movement: 5}   tags [infantry, human]
veteran:      parent recruit, stats {hp: 14, attack: 4}                       tags [veteran]
→ compiled:   hp 14, attack 4, defence 2, speed 6, movement 5               tags [human, infantry, veteran]
```

### 4.2 Compilation

When the game loads, each unit type is **compiled** once: the parent chain is resolved, defaults filled in,
values validated (unknown stat ids and values outside a stat's min/max are data errors), and the result
stored as a compact array indexed by stat. All stacks of the same type share the compiled type.

### 4.3 Unit families

A **family** is a base unit and its upgrades (HOMM3-style: *Magi Noviate* and its upgraded form). Upgrades
are variants (§4.1) whose `parent` chain reaches the base. Each family has one folder, and families are
grouped by faction:

```
data/units/<faction>/<family>/<id>.tres
data/units/f0_empire/t2_magi_noviate/magi_noviate.tres        base (no parent)
data/units/f0_empire/t2_magi_noviate/<upgrade id>.tres        parent: magi_noviate (or another upgrade)
```

- Factions are `f<N>_<name>`. Family folders are `t<tier>_<base id>`; the tier prefix is optional. The unit id drops the
  tier (`magi_noviate`), and the file name is the id.
- Every shipped unit has a look of its own or its base's: anything here can stand on a battlefield. Units that only tests need
  are made in the tests (`TestContent.unit_of_size`).
- The folder name without its tier prefix is the base's id; the base has no `parent`, and every other unit in
  the folder descends from it. `test_data_integrity.gd` checks this.
- Client visuals and models mirror the same tree (`client/units/visuals/…`, `assets/units/…`), keyed by id.

---

## 5. Resource pools

A **pool** is a value that goes up and down during play, capped by a stat. Current energy is the `energy`
pool, capped by `max_energy`.

| Pool property | Meaning |
|---------------|---------|
| `id` | e.g. `energy`. |
| `max_stat` | The stat that caps it (`max_energy`). |
| `regen_stat` | Optional: the stat added at the start of the unit's turn (`energy_regen`). |
| `start_full` | Whether the pool starts at its maximum (otherwise at 0). |

- Spending needs enough in the pool; gaining and regenerating never exceed the maximum.
- If the maximum **decreases**, the current value is clamped to it. If it **increases**, the current value
  stays the same (a bigger tank isn't filled for free).
- Pools are defined in the stat catalog, so new pools (e.g. `ammo`, `rage`) need no code.
- Stack HP is **not** a pool: it has its own model (count and top creature HP, §1).

---

## 6. Open questions

- Is there a maximum stack count, or a cap on stacks per army in battle (HOMM3: 7)? (Adventure-map decision.)
- Should `percent` modifiers from the same source type be capped (e.g. total damage bonus ≤ +300 %)?

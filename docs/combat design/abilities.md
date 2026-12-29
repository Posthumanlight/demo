# Abilities

**Status:** Passive abilities with modifiers (optionally conditional) and granted tags are implemented
(§7.1). **Active abilities are implemented** (§3): targeting (unit or cell, relation filters, shapes `single`,
`square` and `line`; §5), costs (pool cost from the unit or the side, cooldown; §4), the turn flags
`consumes_action` / `ends_turn`, and the operations `deal_damage`, `resurrect` and `grant_extra_turn` (§6).
Six active abilities ship (§3.2). *Future*: charges, per-turn and per-round limits, `consumes_movement`,
the other shapes and operations, requirements, trigger, aura and reaction abilities (triggers can already be
registered in code, [conditions-and-events.md](conditions-and-events.md) §4), and AI use of abilities.

Everything a unit or commander *can do* or *has* beyond raw stats is an **ability**: the basic attack, a grenade,
a heal, "+25 % attack vs [Cavalry]", a poison-on-hit, a leadership aura, an overwatch shot. All abilities
are data, assembled from shared building blocks:

- **targeting**: who or what it can be aimed at (§5);
- **costs and limits**: what it takes to use and how often (§4);
- **operations**: what it does (§6);
- **conditions and events**: when it applies or fires ([conditions-and-events.md](conditions-and-events.md)).

New content is new data. A new *kind* of building block (a new cost type, operation or shape) is added once,
and every ability can use it.

---

## 1. Ability kinds

| Kind | Used how | Examples |
|------|----------|----------|
| **Active** | Chosen by the player (or AI) on the owner's turn. | Attack, Grenade, Heal, Charge, Overwatch |
| **Passive** | Always on (optionally conditional): modifiers, granted tags, immunities. | "+25 % attack vs [Infantry]", "immune to [Poison]", Flying |
| **Trigger** | Fires automatically after an event. | "On hit: apply Poison", "on death: explode", "on turn start: regenerate" |
| **Aura** | Continuously applies an effect to units within a radius. | "Allied [Human] units within 2 get +2 defence" |
| **Reaction** | Fires automatically during *another* actor's turn, possibly before an action resolves. | Overwatch, Counterattack, Strike First |

### 1.1 Who has abilities

- **Unit types** list their abilities. Every unit also has the basic **Attack** ([attacks-and-damage.md](attacks-and-damage.md) §1).
- **Effects** can grant abilities while active ([effects.md](effects.md) §1), e.g. a poison effect grants the
  bearer a trigger that damages it each turn.
- **Commanders** have abilities: their battle skills and army-wide passives ([commanders-in-battle.md](commanders-in-battle.md)).

---

## 2. Common properties

| Property | Meaning |
|----------|---------|
| `id`, `display_name`, `description`, `icon` | Identity and UI. |
| `kind` | active / passive / trigger / aura / reaction. |
| `tags` | What the ability is: [Attack], [Melee], [Ranged], [Spell], [Fire], [Heal]… ([tags.md](tags.md)). Damage dealt by the ability carries its tags (for resistances and bonuses). |
| `requirements` | Conditions that must hold for it to be usable or to fire (e.g. "only in [Forest]", "only below 50 % health"). |
| `costs` | Costs and limits (§4). |

---

## 3. Active abilities

| Property | Meaning |
|----------|---------|
| `targeting` | Target type, range, line of sight, target filter, area (§5). |
| `operations` | What happens, in order (§6). |
| `consumes_action` | Uses one of the owner's `actions_per_turn` ([turn-order-and-actions.md](turn-order-and-actions.md) §3.1). A *free* ability (no action) can be used while the cost and limits allow, even with no action left. |
| `consumes_movement` | Remaining movement becomes 0. *Future.* |
| `ends_turn` | The owner's turn ends after it resolves. |

### 3.1 Using an active ability

1. **Validate**: it's the owner's turn; if `consumes_action`, an action is still available; costs are
   payable (not on cooldown, enough energy or side pool); the target is valid (in range and line of sight if
   the ability needs them, matches the filter, the shape has somewhere to land). Restrictions
   ([effects.md](effects.md) §5) and requirements are *Future*.
2. **Pay** all costs, and use up the action if `consumes_action`.
3. **Resolve operations** in order, for each affected target in the fixed order (distance from the area's
   origin, then unit id). `ability_used` is announced first, then the operations' own events.
4. After-phase triggers react to those events; then the turn flow settles (victory check, `ends_turn`).

**A rejected ability changes nothing**: pools, cooldowns, the random generator and the turn are untouched.
If the battle is decided by the ability (e.g. a free skill kills the last hostile stack), it ends in the same
step and nothing else happens after it.

*Future:* `ability_used (before)` reactions, which may interrupt; the ability would then re-check its target
and may be cancelled ([conditions-and-events.md](conditions-and-events.md) §4.3); and `consumes_movement`.

The server validates the same way, so a client can never use an ability the rules don't allow.

### 3.2 Shipped abilities

| Ability | Owner | Targeting | Costs | Flags | Operation |
|---------|-------|-----------|-------|-------|-----------|
| `rally` | commanders | friendly unit | TP 8 | action | `grant_extra_turn` |
| `strike` | commanders | hostile unit | TP 5 | **free** | `deal_damage` 15 + 3 × `magic` |
| `bombard` | commanders | cell, `square 2`, hostile only | TP 8 | action | `deal_damage` 10 + 2 × `magic` to each |
| `resurrect` | commanders | unit or corpse of the caster's own side | TP 10 | action, ends turn | `resurrect` 20 + 10 × `magic` HP |
| `line_shot` | nobody yet | cell, `line` 6 × 1, hostile only | energy 15, cooldown 2 (unusable on the owner's next 2 turns) | action, ends turn | `deal_damage` 75 % of the basic attack (`attack × count`) |
| `pyrolance` | Magi Synesis | cell, `line` 10 × 1 measured as a range (§5.1), hostile only | cooldown 4 (unusable on the owner's next 4 turns) | action, ends turn | `deal_damage` 150 % of the basic attack (`attack × count`) |

`field_commander` lists the four commander skills; `tactician` inherits them. TP is the side's Tactics Points
pool ([commanders-in-battle.md](commanders-in-battle.md) §6).

---

## 4. Costs and limits

An ability lists **any number of cost components**; all must be payable to use it, and all are paid together.
The same components serve as **limits** on triggers and reactions. One shared implementation covers every
variant.

| Component | Parameters | Payable when | Paying it |
|-----------|-----------|--------------|-----------|
| `cooldown` | N | Not on cooldown | Cooldown N: the ability is unusable on the owner's **next N turns** (usable again on the (N+1)th turn after use); it counts down at the start of the owner's turns, like effect durations. **Implemented.** |
| `charges` | N per battle | Charges left > 0 | −1 charge. *Future.* |
| `per_turn` / `per_round` | N | Used fewer than N times this turn / round | Counter +1 (resets at turn / round start). *Future.* |
| `energy` | amount | Unit's `energy` ≥ amount | Subtract from the unit's `energy` pool. **Implemented** (a pool cost on the owner). |
| `army_resource` | resource id, amount | The side's pool ≥ amount | Subtract from the side's pool. **Implemented** (a pool cost on the side; today `tactics_points`). |

**Army resources** are side-wide pools (e.g. the commander's *Tactics Points (TP)*, *command points*) defined as data:
`id`, starting amount, maximum, regeneration (per round, or at the start of the commander's turn), and which
abilities may draw from it. Any unit's ability can spend from its side's pool; commanders typically do.

**Implemented:** `energy`, `army_resource` and `cooldown`. An **extra turn** is a normal turn, so start-of-turn
steps run on it (energy regenerates, cooldowns count down) ([turn-order-and-actions.md](turn-order-and-actions.md)
§1.2). The cost interface leaves room for the *Future* components.

Examples:
- Grenade: `charges 1`.
- Heal: `energy 20` + `cooldown 2`.
- Commander spell Lightning: `army_resource tactics_points 8` + `per_turn 1`.
- Counterattack (reaction): `per_round 1`.

---

## 5. Targeting

| Property | Meaning |
|----------|---------|
| `target_type` | `self`, `unit`, `cell`, or `none` (global, e.g. "all allies"). |
| `range` | Max distance in tiles from the owner's footprint ([attacks-and-damage.md](attacks-and-damage.md) §2). Can reference a stat (`attack_range`). Commanders ignore range ([commanders-in-battle.md](commanders-in-battle.md) §4). |
| `requires_line_of_sight` | Needs LOS to the target unit or cell ([attacks-and-damage.md](attacks-and-damage.md) §3). Commanders ignore it too. |
| `target_filter` | Which units are valid targets: a relation (`hostile`, `friendly`, `self`, `any`) plus a tag query plus extra conditions. Restrictions like *Stealth* also apply. |
| `area` | Optional. Which units are affected around the target (below). |
| `area_filter` | Which units inside the area are affected (relation + tag query + conditions). **Friendly fire happens only if this filter includes friendly units.** |

### 5.1 Area shapes

All shapes are cell sets computed on the grid; a unit is affected if **any** of its footprint cells is in the
set. Base shapes (`single`, `square` and `line` are **implemented**, the rest *Future*):

| Shape | Parameters | Cells |
|-------|-----------|-------|
| `single` | — | Just the target (default). |
| `square` | N | An N×N block; **the target cell is its top-left corner** (`square 2` = the target cell and the cells to its right, below and diagonally below). Cells off the map are dropped. |
| `radius` | r | Cells within distance r of the target cell. *Future.* |
| `line` | length, width, `measured_as_range` | From the owner toward the aimed cell (below). Implemented with width 1. |
| `cone` | length | Widening from the owner toward the target cell. *Future.* |
| `all` | — | Every cell (with the filter: "all allies", "all [Undead]"). *Future.* |

Shapes are computed with integer math and a fixed cell order. A shape's **origin** is where affected units are
measured from: the target cell for `square`, the line's origin cell for `line`.

**Line geometry** (width 1):
- The **origin** is the user's footprint cell nearest the aimed cell (ties: smaller y, then smaller x).
- The line is a straight grid trace from the origin through the aimed cell, extended until it has `length`
  cells **outside the user's footprint**. The aimed cell may be anywhere except inside the user's own
  footprint (that is rejected): it only gives the direction.
- With `measured_as_range`, `length` is a range instead of a number of cells: the line goes on as long as its cells
  are within `length` tiles of the user's footprint, measured like attack range (a diagonal step counts 1.5;
  [attacks-and-damage.md](attacks-and-damage.md) §2). Length 10 is then 10 cells straight and 7 on a full diagonal
  (`pyrolance`). Without it every direction gets `length` cells (`line_shot`).
- The line **stops before the first cell whose terrain blocks line of sight** (`sight` = `blocks`, with the same
  corner rule as line of sight; [attacks-and-damage.md](attacks-and-damage.md) §3), so a high wall ends it. Low
  walls and forest don't.
- The line **pierces**: every unit with a footprint cell on it that passes the `area_filter` is hit, in order of
  distance from the origin. With a `hostile` filter, friendly stacks on the line are untouched.

---

## 6. Operations

Operations are the verbs of the combat system. Each operation has optional **conditions** (skip it if they
fail) and a **subject** (`targets`, `self`, `source`, or event roles in triggers). Base set (`deal_damage`,
`resurrect` and `grant_extra_turn` are **implemented**, the rest *Future*):

| Operation | Parameters | Does |
|-----------|-----------|------|
| `deal_damage` | amount formula, `ignores_defence` | The damage pipeline ([attacks-and-damage.md](attacks-and-damage.md) §4). The source may be a unit or a commander. Per affected stack, one result; area abilities resolve each stack separately. |
| `heal` | amount formula | Restores the top creature's HP, up to `hp` ([units-and-stats.md](units-and-stats.md) §1). |
| `resurrect` | amount formula (HP); the unit targeting's `allow_corpses` | Adds HP that can revive dead creatures, up to `starting_count`. Can restore a dead stack from its corpse (below). |
| `grant_extra_turn` | — | The target (a living friendly unit) gets a full extra turn right after the current turn (below). |
| `apply_effect` | effect, duration override, stacks | [effects.md](effects.md) §2. |
| `remove_effects` | tag query, max count | Dispel ([effects.md](effects.md) §6). |
| `move_unit` | `push` / `pull` / `teleport` / `swap`, distance | Forced movement. Push and pull stop at the first illegal position; teleport and swap must land on a legal stop ([combat-map.md](combat-map.md) §6.5). Doesn't use the moved unit's movement budget. |
| `summon` | unit type, count formula, cell | Creates a new stack for the owner's side; it acts from the next round. **Proposed:** summoned stacks vanish when the battle ends. |
| `modify_resource` | energy or army resource, amount | Gain or spend. |
| `modify_cooldown` | ability tag query, amount | Reduce or extend cooldowns. |
| `trigger_ability` | ability | Use another ability's operations (for composing; not its costs). |

**`resurrect`** (implemented):
- On a **living, damaged stack** of the caster's own side, the HP revives dead creatures: `count` rises, never
  above `starting_count`, and the stack's `top_hp` follows the stack math
  ([units-and-stats.md](units-and-stats.md) §1). A living stack at **full health** (`count` = `starting_count`
  and `top_hp` = `hp`) is **not a valid target**: the ability is rejected and nothing is spent. (Operations
  can reject an affected unit this way during validation, `AbilityOperation.check_target`.)
- Its amount must be positive: the data is rejected if the flat part is below 1 or a term's percent is
  negative.
- On a **destroyed stack** (a corpse) of the caster's own side, the stack comes back with the HP given. It
  returns to its old cells if they are free, **otherwise to the nearest free cells**: the free anchor with the
  smallest `GridMath.distance` offset from the corpse's anchor (ties: smaller y, then smaller x), searched up
  to distance 3. The footprint must be in bounds, passable and free. **If there is no spot, the ability can't
  target that corpse.** (Implemented in `BattleState.return_anchor`.)
- It targets the caster's **own side only**, not allies, so a wiped-out allied side can't come back with its
  commander.
- A revived stack acts from the **next round** ([turn-order-and-actions.md](turn-order-and-actions.md) §1.2).
  Its events: `unit_revived` ([conditions-and-events.md](conditions-and-events.md) §3).

**`grant_extra_turn`** (implemented): the chosen unit takes a full extra turn right after the current turn
(movement, action, abilities, like any turn); its normal turn later in the round is unaffected. Several extra
turns granted in one turn run in the order they were granted. If the unit dies before its extra turn comes up,
the turn is skipped ([turn-order-and-actions.md](turn-order-and-actions.md) §1.2).

### 6.1 Amount formulas

Amounts are a shared, data-driven formula: a sum of terms, each one of
- a flat value;
- `stat(role, stat) × percent`, optionally `× count(role)` for stack scaling;
- `count(role) × value`;
- an event value (e.g. "damage dealt in the triggering event × 50 %").

All integer math; **each term is rounded down** on its own, then the terms are added.

**Implemented:** `amount = flat + Σ floor(stat(role) × percent / 100)`. Example: `strike` is
`15 + stat(self, magic) × 300 %`, so a commander with `magic` 4 deals 27 before the target's defence.
A term's role is `self` or `source`; in an active ability both mean the user (the caster), whose stat is read
through its own catalog. A second form, **attack-scaled**, runs the basic attack's own pipeline
([attacks-and-damage.md](attacks-and-damage.md) §4.1: `attack × count`, then the stat modifiers) at a percent,
e.g. `line_shot` at 75 %. A **commander** using an attack-scaled amount has no stack, so it deals
`floor(stat × percent / 100)` of its own (effective) stat as a flat amount, with no stack scaling; the
target's defence still applies. Event values, `count(role)` terms, `target` roles and stack scaling of other
stats are *Future*.

---

## 7. Passives and auras

### 7.1 Passive abilities

A passive has **modifiers**, **granted tags**, **restrictions/immunities**, and optional **requirements**
(it is active only while they hold, e.g. "+2 defence while in [Ruins]"). Passives are how unit types get
permanent bonuses without being effects (they can't be dispelled).

**Implemented:**
- A passive ability is a data file in `data/abilities/` listing modifiers (each with an optional condition) and
  granted tags. Unit types list their abilities; variants inherit them and can add or remove some.
- A unit's passives are installed when the unit is created: their modifiers are added with the source
  `ability:<id>` and their tags are granted.
- A conditional modifier only counts in interactions where its condition holds.
- Restrictions, immunities and requirements are *Future*.

Example: **Anti-Infantry** (`data/abilities/anti_infantry.tres`, no unit has it yet): `+100 %` attack with the
condition `tags(target, {all: [infantry]})`, so its owner deals double base damage to [Infantry] stacks.
The bonus appears in the damage trace as `ability:anti_infantry`.

### 7.2 Auras

| Property | Meaning |
|----------|---------|
| `radius` | Distance from the owner's footprint. |
| `filter` | Who is affected: relation + tag query + conditions (e.g. friendly [Human] units, excluding self). |
| `effect` | The effect applied while a unit is inside. Aura effects have no duration of their own. |

- Aura recipients are recomputed after every movement step, death, summon, and change of tags or effects.
- A unit entering the aura gets the effect; leaving removes it (`effect_removed`, reason `aura`).
- The same aura effect from two sources follows the effect's stacking rule (usually `strongest`).

---

## 8. Triggers and reactions

| Property | Meaning |
|----------|---------|
| `event` | Event type and phase to listen for ([conditions-and-events.md](conditions-and-events.md) §3). Triggers: `after` only. Reactions: `before` or `after`. |
| `condition` | When to fire, using event roles (e.g. `source` hostile, ability tagged [Melee], `target` is self). |
| `operations` | What to do. A reaction that "attacks" uses the basic attack's operations against the event's `source`. |
| `costs` | Limits such as `per_round 1` or `charges 3` (§4). |

- Triggers and reactions **fire automatically**; no player input is needed during another player's turn.
- Reactions can't trigger other reactions; ordering and chain limits are in
  [conditions-and-events.md](conditions-and-events.md) §4.
- **Arming:** a reaction can require an effect on its owner, so players opt in on their own turn. Example:
  the active ability *Overwatch* (`consumes_action`, `ends_turn`) applies the effect *Overwatching*
  (duration 1), which grants the reaction "when a hostile unit steps into range and line of sight:
  attack it at 50 % damage, once".

### 8.1 Examples

| Ability | Kind | Definition (sketch) |
|---------|------|---------------------|
| Counterattack | reaction | on `attack(after)` where target = self, ability [Melee], source hostile, self alive → basic attack on source. `per_round 1`. |
| Strike First | reaction | on `attack(before)` where target = self, ability [Melee] → basic attack on source. `per_round 1`. |
| Venomous | trigger | on `damage_dealt(after)` where source = self, ability [Attack] → `apply_effect Poison` on target. |
| Death Burst | trigger | on `unit_died` where unit = self → `deal_damage 30` in `radius 1` around self, `area_filter any`. |
| Regeneration | trigger | on `turn_started` where actor = self → `heal 10`. |

---

## 9. Open questions

- Summoned stacks: vanish at battle end (proposed) or join the army?
- Should `push`/`pull` deal collision damage when blocked?
- Is a reaction that interrupts movement (overwatch) allowed to fire more than once per move if it has
  several uses left?

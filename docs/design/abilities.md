# Abilities

**Status:** Passive abilities with modifiers (optionally conditional) and granted tags are implemented
(§7.1). Active, trigger, aura and reaction abilities, costs and operations are *Future* (triggers can already
be registered in code, [conditions-and-events.md](conditions-and-events.md) §4).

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
| `consumes_action` | Uses the turn's one action ([turn-order-and-actions.md](turn-order-and-actions.md) §3.1). |
| `consumes_movement` | Remaining movement becomes 0. |
| `ends_turn` | The owner's turn ends after it resolves. |

### 3.1 Using an active ability

1. **Validate**: it's the owner's turn; no restriction forbids it ([effects.md](effects.md) §5); if
   `consumes_action`, the action is still available; requirements hold; costs are payable; the target is
   valid (in range, line of sight if needed, matches the filter).
2. **Pay** all costs.
3. `ability_used (before)`: reactions may interrupt; afterwards the ability re-checks its target and may be
   cancelled ([conditions-and-events.md](conditions-and-events.md) §4.3).
4. **Resolve operations** in order, for each affected target in the fixed order (distance from the origin,
   then unit id).
5. `ability_used (after)`, then triggers.
6. Apply `consumes_movement` / `ends_turn`.

The server validates the same way, so a client can never use an ability the rules don't allow.

---

## 4. Costs and limits

An ability lists **any number of cost components**; all must be payable to use it, and all are paid together.
The same components serve as **limits** on triggers and reactions. One shared implementation covers every
variant.

| Component | Parameters | Payable when | Paying it |
|-----------|-----------|--------------|-----------|
| `cooldown` | N | Not on cooldown | Puts the ability on cooldown for N of the **owner's turns** (counts down at the start of the owner's turn, like effect durations). |
| `charges` | N per battle | Charges left > 0 | −1 charge. |
| `per_turn` / `per_round` | N | Used fewer than N times this turn / round | Counter +1 (resets at turn / round start). |
| `energy` | amount | Unit's `energy` ≥ amount | Subtract from the unit's `energy` stat. |
| `army_resource` | resource id, amount | The side's pool ≥ amount | Subtract from the side's pool. |

**Army resources** are side-wide pools (e.g. the commander's *Tactics Points (TP)*, *command points*) defined as data:
`id`, starting amount, maximum, regeneration (per round, or at the start of the commander's turn), and which
abilities may draw from it. Any unit's ability can spend from its side's pool; commanders typically do.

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
| `range` | Max distance in tiles from the owner's footprint ([attacks-and-damage.md](attacks-and-damage.md) §2). Can reference a stat (`attack_range`). Commanders ignore range ([commanders-in-battle.md](commanders-in-battle.md)). |
| `requires_line_of_sight` | Needs LOS to the target unit or cell ([attacks-and-damage.md](attacks-and-damage.md) §3). |
| `target_filter` | Which units are valid targets: a relation (`hostile`, `friendly`, `self`, `any`) plus a tag query plus extra conditions. Restrictions like *Stealth* also apply. |
| `area` | Optional. Which units are affected around the target (below). |
| `area_filter` | Which units inside the area are affected (relation + tag query + conditions). **Friendly fire happens only if this filter includes friendly units.** |

### 5.1 Area shapes

All shapes are cell sets computed on the grid; a unit is affected if **any** of its footprint cells is in the
set. **Proposed** base shapes:

| Shape | Parameters | Cells |
|-------|-----------|-------|
| `single` | — | Just the target (default). |
| `radius` | r | Cells within distance r of the target cell. |
| `line` | length, width | From the owner toward the target cell, `length` tiles. |
| `cone` | length | Widening from the owner toward the target cell. |
| `all` | — | Every cell (with the filter: "all allies", "all [Undead]"). |

Shapes are computed with integer math and a fixed cell order.

---

## 6. Operations

Operations are the verbs of the combat system. Each operation has optional **conditions** (skip it if they
fail) and a **subject** (`targets`, `self`, `source`, or event roles in triggers). **Proposed** base set:

| Operation | Parameters | Does |
|-----------|-----------|------|
| `deal_damage` | amount formula, `ignores_defence` | The damage pipeline ([attacks-and-damage.md](attacks-and-damage.md) §4). |
| `heal` | amount formula | Restores the top creature's HP, up to `hp` ([units-and-stats.md](units-and-stats.md) §1). |
| `resurrect` | amount formula (HP), `can_target_corpses` | Adds HP that can revive dead creatures, up to `starting_count`. Can restore a dead stack from its corpse if its footprint area is free. |
| `apply_effect` | effect, duration override, stacks | [effects.md](effects.md) §2. |
| `remove_effects` | tag query, max count | Dispel ([effects.md](effects.md) §6). |
| `move_unit` | `push` / `pull` / `teleport` / `swap`, distance | Forced movement. Push and pull stop at the first illegal position; teleport and swap must land on a legal stop ([combat-map.md](combat-map.md) §6.5). Doesn't use the moved unit's movement budget. |
| `summon` | unit type, count formula, cell | Creates a new stack for the owner's side; it acts from the next round. **Proposed:** summoned stacks vanish when the battle ends. |
| `modify_resource` | energy or army resource, amount | Gain or spend. |
| `modify_cooldown` | ability tag query, amount | Reduce or extend cooldowns. |
| `trigger_ability` | ability | Use another ability's operations (for composing; not its costs). |

### 6.1 Amount formulas

Amounts are a shared, data-driven formula: a sum of terms, each one of
- a flat value;
- `stat(role, stat) × percent`, optionally `× count(role)` for stack scaling;
- `count(role) × value`;
- an event value (e.g. "damage dealt in the triggering event × 50 %").

All integer math, rounded down at the end.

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

Example: **Anti-Infantry** (`data/abilities/anti_infantry.tres`, on the gunship): `+100 %` attack with the
condition `tags(target, {all: [infantry]})`, so the gunship deals double base damage to [Infantry] stacks.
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

- Should cooldowns count the owner's turns (proposed) or rounds?
- Summoned stacks: vanish at battle end (proposed) or join the army?
- Should `push`/`pull` deal collision damage when blocked?
- Is a reaction that interrupts movement (overwatch) allowed to fire more than once per move if it has
  several uses left?

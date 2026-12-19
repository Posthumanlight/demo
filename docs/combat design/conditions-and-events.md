# Conditions and events

**Status:** Implemented: the context and roles (§1), the `tags` condition (§2), battle events with cause
tracing (§3), the event queue with listener order and chain limit (§4.2), and the damage before phase (§4.5).
Trigger rules belong to the battle (§4.6), with their kinds defined in code for now; data-defined trigger
abilities, reactions (§4.3) and the other condition types are *Future*.

This doc defines the shared vocabulary the other combat docs build on:
- **conditions**: yes/no tests ("is the target [Cavalry]?", "is the unit standing in [Forest]?");
- **battle events**: the moments rules can react to ("a unit was damaged", "a round ended");
- **resolution order**: how triggered rules are ordered so every machine computes the same result.

Every condition and event type is defined once and reused by modifiers, abilities, effects, auras, triggers,
reactions and objectives. A new rule *kind* means one new condition or event type; all content can then use it.

---

## 1. Interaction context and roles

A condition is evaluated against a **context**: the situation it's asked about. Contexts expose
**roles**, and conditions refer to roles by name:

| Role | Meaning | Present when |
|------|---------|--------------|
| `self` | The unit (or commander) that owns the rule being evaluated (the effect's bearer, the ability's owner, the aura source). | Always |
| `source` | Who is acting: the attacker, the caster, the effect's applier. | Interactions, most events |
| `target` | Who is acted on: the attacked unit, the ability target, the effect's bearer. | Interactions, most events |
| `ability` | The ability being used. | Ability use, attacks |
| `effect` | The effect being applied, expiring or dispelled. | Effect events, dispels |
| `cell` | A grid cell (ability target cell, step destination, objective cell). | Cell-targeted abilities, movement steps |
| `event` | The event's own data (damage amount, creatures killed, path…). | Triggers |

Example: "+25 % attack against [Cavalry]" is a modifier on `self` with condition
`tags(target, {all: [cavalry]})`. When self attacks a cavalry stack, `target` is that stack and the bonus applies.

---

## 2. Condition types

All conditions are data: a type plus parameters. **Proposed** base set:

| Type | Parameters | True when |
|------|------------|-----------|
| `tags` | role, tag query | The role's effective tags match ([tags.md](tags.md) §4). Works for units, commanders, abilities, effects. |
| `terrain_tags` | role, tag query, `all_cells` | The terrain under the role's footprint matches (any cell, or every cell if `all_cells`). |
| `relation` | role A, role B, relation (`same_unit`, `friendly`, `hostile`, `same_side`) | A and B have that relation ([combat-map.md](combat-map.md) §5). |
| `distance` | role A, role B, `min`, `max` (tiles) | The footprint distance between A and B ([attacks-and-damage.md](attacks-and-damage.md) §2) is in range. |
| `stat` | role, stat, comparison, value *or* role + stat | Compares an effective stat. |
| `health` | role, comparison, percent | The role's total HP as a percent of `starting_count × hp`. |
| `count` | role, comparison, value | Creature count. |
| `has_effect` | role, tag query *or* effect id, `min_stacks` | The role has a matching effect. |
| `is_turn_of` | role | It is currently that role's turn. |
| `round` | comparison, value | The current round number. |
| `line_of_sight` | role A, role B | A has line of sight to B ([attacks-and-damage.md](attacks-and-damage.md) §3). |
| `on_objective` | role, site id *or* tag query | The role stands on the objective site, or its side owns it ([objectives-and-victory.md](objectives-and-victory.md) §3.1). |
| `chance` | percent | A roll on the battle's random generator succeeds. Use sparingly; the roll is consumed on evaluation. |
| `all` / `any` / `not` | list of conditions / one condition | Logical combinations. |

Conditions never change state (except `chance`, which advances the random generator). They are evaluated in
a fixed order (the order they appear in the data); `all` and `any` short-circuit left to right.

---

## 3. Battle events

Everything that happens in a battle is announced as an event. Events are both the **hook points** for
triggered rules and the **record** the client animates and replays store
([combat-map.md](combat-map.md) §12).

Some events have a **before** phase (an action has been declared but not resolved: reactions may act first)
and all have an **after** phase (it happened: triggers react).

| Event | Phases | Data |
|-------|--------|------|
| `battle_started` | after | — |
| `round_started` / `round_ended` | after | round number |
| `turn_started` / `turn_ended` | after | actor |
| `unit_stepped` | before, after | unit, from, to (one step of a move) |
| `unit_moved` | after | unit, from, full path actually travelled |
| `ability_used` | after (before: *Future*) | actor, ability, target (unit or cell), affected (unit ids in resolution order), cells (the area covered) |
| `attack` | before, after | attacker, target, ability, melee/ranged |
| `damage_dealt` | after | source, target, ability, amount, critical, creatures killed |
| `unit_healed` | after | source, target, amount |
| `unit_revived` | after | unit, anchor, count, top_hp. A stack brought back from its corpse; resurrecting a living stack reports `unit_health_changed` instead (no separate `creatures_resurrected` event). |
| `extra_turn_granted` | after | unit (the unit takes an extra turn after the current one) |
| `unit_died` | after | unit, killer (if any) |
| `effect_applied` / `effect_removed` | after | bearer, effect, source, reason (expired, dispelled, replaced) |
| `site_captured` | after | site, side (new owner), previous side (0 = nobody), capturing unit ([objectives-and-victory.md](objectives-and-victory.md) §3.1) |
| `victory_points_scored` | after | side, amount, objective, mission, the side's new total, its alliance's new total |
| `mission_dealt` | after | side, mission (id, objective, parameters) ([objectives-and-victory.md](objectives-and-victory.md) §3.3) |
| `mission_completed` / `mission_discarded` | after | side, mission id |
| `side_retreated` | after | side |
| `battle_ended` | after | outcome |

Implemented as `BattleEvent` types so far: `battle_started`, `round_started`, `round_ended`, `turn_started`,
`turn_ended`, `unit_moved`, `attack`, `damage_dealt`, `unit_died`, `battle_ended`, `ability_used` (after phase only),
`extra_turn_granted`, `unit_revived`, `site_captured`, `victory_points_scored`, `mission_dealt`,
`mission_completed`, `mission_discarded`, plus state-sync events the
client uses (`unit_stats_changed`, `unit_health_changed`, `unit_pool_changed`), `trigger_skipped` (§4.2
chain limit) and `order_interrupted` (a later stage of an order became illegal, e.g. a move-then-attack whose
attacker died on the way; [attacks-and-damage.md](attacks-and-damage.md) §1.1). After-phase triggers can listen to any of them (§4). The before phase exists so far only for
damage (§4.5); `ability_used (before)` reactions are *Future*. `ability_used` (after phase only) carries the
user (`actor`), the `ability`, its `target` (unit or cell), the `affected` unit ids and the `cells` covered. It
follows the costs' pool changes and comes before the operations' own events.

**Tracing:** every event carries `cause` (the id of the trigger whose action produced it; empty for the
direct result of an order or of the turn flow) and `depth` (0 for direct results, +1 per trigger level), so a
log can show exactly what caused what.

A rule listens to an event type, optionally a phase, and a condition, with the event's data available as
roles (e.g. on `damage_dealt`, `source` = the damager, `target` = the damaged unit).

---

## 4. Resolution order

### 4.1 Orders resolve immediately

When an actor's order (move, attack, ability) is accepted, it resolves completely before the next order is
read: all events it causes, and everything those events trigger, are resolved first.

### 4.2 The event queue (implemented)

- Resolving an action produces events. Each event is processed in **FIFO** order.
- Processing an event finds every listening rule (triggers, reactions, auras that need re-evaluation) and
  **sorts** them:
  1. Rules owned by the **acting** actor first.
  2. Then other actors in their order in the **current round's turn order** (actors who already acted keep
     their original position).
  3. Within one actor: in the order its abilities and effects are listed in data, then by application order.
- Each listening rule whose condition holds resolves in that order. The events *it* causes are appended to
  the end of the queue.
- Rules not owned by any actor (global rules) come after every actor's rules. A dead actor's rules don't
  fire, except those listening to its own `unit_died`.
- **Chain limit:** an event caused by a trigger caused by a trigger… stops after a depth of **8**. Deeper
  triggers are skipped and recorded as a `trigger_skipped` event (trigger id, depth). This makes infinite
  loops impossible.

### 4.3 Before-phase reactions and interruption

- Reactions listening to a **before** phase resolve before the declared action.
  Example: "strike first when charged" listens to `attack(before)` with `tags(ability, {all: [melee]})` and
  `relation(target, self, same_unit)`.
- After before-reactions, the declared action **re-checks** its requirements: if the acting unit died,
  can no longer act, or the target is gone or out of range, the action is **cancelled**. Costs already
  paid stay paid, and the action counts as used. **Proposed.**
- **Movement** resolves step by step (`unit_stepped`). If a reaction during a step kills the mover or makes it
  unable to move, the rest of the path is cancelled. The `unit_moved` event reports the path actually travelled.
- **Reactions cannot trigger reactions** (only one level of interruption). Triggers can chain (subject to the
  chain limit).

### 4.4 Determinism

- Listener order is fully defined by §4.2. Never iterate unordered collections.
- Random checks (`chance` conditions, critical hits) consume the battle's random generator in resolution
  order, so the same orders always produce the same rolls.

### 4.5 The damage before phase is pure

- Every damage application passes through a **before phase** after the damage pipeline (including its
  minimum-1 rule) and before HP is removed ([attacks-and-damage.md](attacks-and-damage.md) §4.2, §4.5).
  Before-phase hooks may **change the pending amount (to any value ≥ 0) or cancel it**, and each change is
  recorded in the damage trace.
- Before-phase hooks **never change battle state** and use no randomness. This lets the damage preview run
  them too and stay exact.
- Anything that changes state in response to damage (spending a shield, healing, applying poison) is an
  **after-phase trigger** on `damage_dealt` (or `unit_died`).
- Damage aimed at a unit that is already dead does nothing (no events), so an on-hit trigger can never kill a
  stack twice ([attacks-and-damage.md](attacks-and-damage.md) §6).

### 4.6 Trigger rules belong to the battle

- The rules a battle reacts with are part of its **state**, stored as plain data: id, kind, owner (a unit id or
  none) and parameters. A snapshot or replay therefore includes them, and two battles never share rules, even
  when their unit ids coincide.
- What a **kind** does (its listeners, hooks, conditions and actions) is code, registered once on the battle
  services and shared by every battle. Adding a rule with an unknown kind, or loading one, is an error.
- Data-defined trigger abilities (later) will be read from the units' abilities, which are already state.

---

## 5. Limits and usage counters

Triggers and reactions often need limits ("once per round", "3 times per battle"). They use the same
**limit / cost** building blocks as active abilities ([abilities.md](abilities.md) §4): per-turn, per-round and
per-battle counters, cooldowns, charges and resource costs. There is no separate mechanism.

---

## 6. Open questions

- Is a chain depth of 8 right?
- Should a cancelled action refund its costs?
- Should `chance` conditions roll per evaluation (current proposal) or once per event?

# Effects (buffs and debuffs)

**Status:** Agreed, not implemented.

An **effect** is something attached to a unit for a while: a blessing, poison, a stun, a shield, a stance.
Buffs and debuffs are the same mechanism; "positive" and "negative" are just tags.

---

## 1. Effect definitions

| Property | Meaning |
|----------|---------|
| `id`, `display_name`, `description`, `icon` | Identity and UI. |
| `tags` | e.g. [Magic], [Poison], [Stun], [Positive], [Negative] ([tags.md](tags.md)). Used by dispels, immunities, conditions. |
| `duration` | Turns (see §3), or `permanent` (until removed or the battle ends). |
| `stacking` | How re-application behaves (§4). |
| `max_stacks` | For `stack`: the cap. |
| `modifiers` | Stat modifiers while active, optionally scaled by stacks ([units-and-stats.md](units-and-stats.md) §3). |
| `granted_tags` | Tags the bearer has while the effect is active (e.g. [Burning]). |
| `granted_abilities` | Passive/trigger/reaction abilities the bearer has while active (e.g. "on turn start: take 10 [Poison] damage per stack"). |
| `restrictions` | What the bearer can't do while active (§5). |
| `consume_on` | Optional: an event + condition that removes the effect (or one stack) when it happens, e.g. "on being damaged" for a shield. |
| `dispellable` | `false` for effects that can't be dispelled (e.g. racial traits implemented as effects). |

The **instance** on a unit also records: who applied it (`source`), remaining duration, stack count, and its
application order number (for deterministic ordering, [units-and-stats.md](units-and-stats.md) §3.1).

---

## 2. Applying an effect

An `apply_effect` operation ([abilities.md](abilities.md) §6) tries to put an effect on a target:

1. **Immunity check:** if the target has a rule saying "immune to effects matching {tag query}" and the
   effect matches, nothing happens (an `effect_resisted` event is logged for the UI). **Proposed.**
2. **Stacking** (§4) decides whether a new instance is created, an existing one is refreshed, stacked, or
   the application is ignored.
3. `effect_applied` fires.
4. Modifiers, granted tags and abilities take effect immediately: an attack bonus applied this turn already
   counts for this turn's attack.

---

## 3. Duration

Durations count the **affected unit's own turns** and are checked **at the beginning of its turn**
([turn-order-and-actions.md](turn-order-and-actions.md) §2):

- At the start of each of the bearer's turns: if the effect has **0** turns left, it **expires** (removed
  before the unit acts). Otherwise it loses one turn and stays active for this turn.
- So an effect with `duration N` is active **during the bearer's next N turns** and everything in between,
  then expires at the start of the turn after that.

```
Enemy casts Slow (duration 1) on unit U in round 3, before U's turn:
  round 3, U's turn starts: 1 left → becomes 0, Slow active during this turn
  round 4, U's turn starts: 0 left → Slow expires, U acts normally

U casts Shield (duration 1) on itself during its turn in round 3:
  active for the rest of round 3 (protects U against later attackers)
  round 4, U's turn starts: 1 left → 0, still active during U's turn and until…
  round 5, U's turn starts: expires
```

- Effects on a unit that is skipped (stunned) still count down: the turn starts, then ends.
- **Commanders** never carry effects (they aren't on the grid); army-wide commander bonuses are modifiers, not
  effects ([commanders-in-battle.md](commanders-in-battle.md)). **Proposed.**
- `permanent` effects never expire on their own; they can be dispelled (if `dispellable`) or consumed.

---

## 4. Stacking

Each effect definition chooses how applying it to a unit that **already has the same effect** behaves.
**Same effect** = same effect id (optionally also the same source, if the definition sets `per_source`, so
two different casters' poisons stack separately).

| Rule | On re-application |
|------|-------------------|
| `refresh` | Keep one instance; reset its duration to the new value (the longer of the two, **Proposed**). |
| `stack` | Add stacks (capped at `max_stacks`) and refresh the duration. Modifiers marked `scale_by_stacks` multiply by stacks. |
| `strongest` | Keep whichever instance is stronger (by a `strength` value in the effect data); equal strength → refresh. |
| `independent` | Add a new, separate instance with its own duration. |
| `ignore` | If already present, the new application does nothing. |

All the stacking variants share one code path. Adding a variant means adding a rule here and one handler.

---

## 5. Restrictions (control effects)

Instead of hard-coded statuses, effects carry **restrictions**:

| Restriction | Meaning | Example effect |
|-------------|---------|----------------|
| `cannot_act` | The turn is skipped (§3 still applies). | Stun, Freeze |
| `cannot_move` | Movement budget is 0. | Root, Entangle |
| `cannot_use_abilities` + tag query | Abilities matching the query can't be used. | Silence: `{any: [spell]}`; Disarm: `{all: [attack]}` |
| `cannot_react` | Reaction abilities don't fire. | Suppressed |
| `cannot_be_targeted_by` + tag query | Abilities matching the query can't target this unit. | Stealth: `{all: [ranged]}` |

New restriction kinds can be added as data-driven rules, the same way as conditions.

---

## 6. Removing effects

- **Expiry**: duration ran out (§3).
- **Dispel**: a `remove_effects` operation removes effects matching a tag query (e.g. `{all: [magic,
  negative]}` = cleanse magical debuffs), optionally limited to N effects. Order: most recently applied first.
  Effects with `dispellable = false` are never removed.
- **Consumed**: the effect's `consume_on` event happened.
- **Death**: all of a unit's effects are removed when it dies.
- **Aura effects** are removed when the bearer leaves the aura or the aura's source dies
  ([abilities.md](abilities.md) §7).

Each removal fires `effect_removed` with the reason.

---

## 7. Examples

| Effect | Tags | Duration | Stacking | Content |
|--------|------|----------|----------|---------|
| Bless | [Magic], [Positive] | 2 | refresh | +20 % attack |
| Poison | [Poison], [Negative] | 3 | stack (max 5), per_source | granted trigger: on turn start, 5 damage per stack ([Poison] damage) |
| Stun | [Stun], [Negative] | 1 | ignore | restriction `cannot_act` |
| Shield | [Magic], [Positive] | 2 | strongest | `damage_taken` −50 %; consumed on the first `damage_dealt` against the bearer |
| Entrenched | [Positive] | 1 | refresh | +5 defence, granted tag [Entrenched] |

---

## 8. Open questions

- On `refresh`, take the new duration or the longer of the two (proposed)?
- Should immunities come only from tags and abilities, or also from an "immunity" property on unit types?
- Do effects need a visible/hidden flag (hidden helper effects used by complex abilities)?

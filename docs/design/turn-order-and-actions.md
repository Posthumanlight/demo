# Turn order and actions

**Status:** Implemented: rounds and speed order (§1), move + one action (§3), end of turn and round (§4, §5),
and battle end by last alliance standing. Start of turn (§2) runs energy regeneration. *Future*: heroes in the
order, effect durations, cooldowns, `turn_started` triggers, stun skips, objective scoring at round end and
turn deadlines (a server rule).

---

## 1. Rounds

- A battle is played in **rounds**. In each round every living actor (unit or hero) takes exactly
  **one turn**.
- Turn order is by **speed**, highest first. Heroes have a speed stat and take their place in the same
  order as units ([heroes-in-battle.md](heroes-in-battle.md)).
- There is no Wait or Defer: an actor acts when its turn comes, or ends its turn without acting.

### 1.1 Building the order

At the start of each round, all living actors are sorted:

1. **Speed**, descending (effective speed at the moment the round starts).
2. **Ties**: by side, in a side order that rotates each round, so no side always wins ties.
   Round 1 uses the base side order, ascending side id (scenarios number the attacker 1); each later round
   moves the first side to the end.
3. Within one side: by unit id (stable, deterministic). A side's hero goes before its units of equal speed.

### 1.2 Changes during the round

- **The order is fixed when the round starts.** Speed changes during the round (haste, slow) take effect
  from the next round. **Proposed**: predictable for asynchronous play, and the order bar never shuffles.
- Actors that **die** are skipped. Units **created** during the round (summons, fully resurrected
  stacks) first act next round.
- An actor whose turn is **skipped** by an effect (e.g. stun) still "has its turn": start-of-turn processing
  happens (durations count down), then the turn ends immediately.

---

## 2. Start of turn

When an actor's turn begins, in this order:

1. **Effect durations** count down; expired effects are removed ([effects.md](effects.md) §3).
2. **Cooldowns** of its abilities count down ([abilities.md](abilities.md) §4).
3. **Energy** regenerates by `energy_regen`, up to `max_energy`.
4. `turn_started` triggers fire (e.g. poison damage, regeneration).
5. If the actor died, or an effect prevents it from acting (stun), the turn ends here.

---

## 3. What a unit may do in its turn

A unit's turn is **move + one action**:

- **Movement**: the unit may make **one move** per turn, using its movement budget
  ([combat-map.md](combat-map.md) §6). After that its movement is used up, even if budget is left. It may
  still act after moving (move then attack).
- **One action**: the basic **Attack**, or an ability that consumes the action.
- **Free abilities** (abilities that don't consume the action) can be used any number of times, before or
  after moving, as far as their own costs and limits allow.
- **End turn**: the player can end the turn at any point. Unused movement and the unused action are lost.

### 3.1 Ability flags

Each active ability declares what using it consumes ([abilities.md](abilities.md) §3):

| Flag | Effect |
|------|--------|
| `consumes_action` | Uses the turn's one action. The basic Attack has this. |
| `consumes_movement` | Sets the remaining movement budget to 0 (e.g. "Brace", heavy weapons). |
| `ends_turn` | The turn ends right after the ability resolves. |

Common combinations:

| Example | consumes_action | consumes_movement | ends_turn |
|---------|:---:|:---:|:---:|
| Basic attack (move then attack, HOMM3-like) | ✔ | | ✔ |
| Shoot then keep moving ("skirmisher") | ✔ | | |
| Toss a grenade (free) | | | |
| Dig in (+defense, no more moving) | | ✔ | |
| Overwatch (arm a reaction, end turn) | ✔ | ✔ | ✔ |

> The basic Attack ends the turn by default, so "move then attack" is the normal pattern. A unit type
> can replace its basic attack with one that doesn't end the turn (e.g. tag-driven [Skirmisher]).

### 3.2 Order of actions in the turn

Within a turn the player issues orders one at a time (`move`, `attack`, later `use_ability`, and `end_turn`).
Only the active unit's orders are accepted. Each order is
validated against the current state and resolves immediately ([conditions-and-events.md](conditions-and-events.md) §4).
The server keeps, per actor and turn: remaining movement budget, whether the action is used, and whether the
turn has ended.

---

## 4. End of turn

1. `turn_ended` triggers fire.
2. Instant victory checks run: last alliance standing, an alliance reaching the VP cap
   ([objectives-and-victory.md](objectives-and-victory.md)).
3. The next actor in the round's order starts its turn, or the round ends.

## 5. End of round

1. Objectives are scored: control points, round-based tasks ([objectives-and-victory.md](objectives-and-victory.md)).
2. `round_ended` triggers fire.
3. Victory checks: VP cap, round limit.
4. If the battle continues, the next round's order is built.

---

## 6. Asynchronous play

- Each turn is one asynchronous step: the server notifies the owner of the active actor and waits for their
  orders. The orders of one turn may arrive over several requests (move, then attack) or as one batch.
- AI actors and actors with nothing to do (e.g. stunned) resolve immediately on the server.
- **Reactions never wait for input.** They fire automatically by their rules; players set them up on their
  own turn ([abilities.md](abilities.md) §8).
- Turn deadlines and what happens when a player doesn't act in time are server rules (not combat rules).
  **Proposed** default: on timeout, the turn ends with no further actions.

---

## 7. Open questions

- Should there be a universal "Defend" action (skip turn for +defense) available to every unit, or only as a
  unit-specific ability?

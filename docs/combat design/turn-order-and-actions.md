# Turn order and actions

**Status:** Implemented: rounds and speed order (§1), move + `actions_per_turn` actions (§3), extra turns and
resurrected stacks (§1.2), ability flags (§3.1), end of turn and round (§4, §5),
and battle end by last alliance standing. Start of turn (§2) runs energy regeneration and `turn_started`
triggers; an actor that dies during its turn ends it at once (§4.1). Move-then-attack is one order (§3.2).
Commanders take their place in the order (§1.1) and use skills on their turn. Cooldowns count down at the start
of the owner's turn (§2). Objectives are scored at the end of the round, before the VP checks (§5).
*Future*: effect durations, stun skips and turn deadlines (a server rule).

---

## 1. Rounds

A battle whose scenario has deploy zones opens with **turn 0**, the deployment phase
([deployment.md](deployment.md)); round 1 starts after the last side's Ready. Without zones it starts at once.

- A battle is played in **rounds**. In each round every living actor (unit or commander) takes exactly
  **one turn** (an **extra turn** granted by an ability is the only exception, §1.2).
- Turn order is by **speed**, highest first. Commanders have a speed stat and take their place in the same
  order as units ([commanders-in-battle.md](commanders-in-battle.md)).
- There is no Wait or Defer: an actor acts when its turn comes, or ends its turn without acting.

### 1.1 Building the order

At the start of each round, all living actors are sorted:

1. **Speed**, descending (effective speed at the moment the round starts).
2. **Ties**: by side, in a side order that rotates each round, so no side always wins ties.
   Round 1 uses the base side order, ascending side id (scenarios number the attacker 1); each later round
   moves the first side to the end.
3. Within one side: by unit id (stable, deterministic). A side's commander goes before its units of equal speed; a commander whose side has no living unit is skipped.

### 1.2 Changes during the round

- **The order is fixed when the round starts.** Speed changes during the round (haste, slow) take effect
  from the next round. **Proposed**: predictable for asynchronous play, and the order bar never shuffles.
- Actors that **die** are skipped, and so is a commander whose side has no living unit (it has left the battle).
  Units **created** during the round (summons) first act next round. A stack **resurrected from its corpse**
  also first acts next round; a damaged stack that is merely healed or partly revived keeps its place.
- **Extra turn** (granted by an ability such as Rally): the unit takes a full turn **right after the current
  turn**, then the round continues. Its normal turn later in the round is unaffected. Several extra turns
  granted during one turn run in the order they were granted. An extra turn is a normal turn: start-of-turn
  steps run (§2). If the unit has died by the time its extra turn comes up, that turn is skipped.
- An actor whose turn is **skipped** by an effect (e.g. stun) still "has its turn": start-of-turn processing
  happens (durations count down), then the turn ends immediately.

---

## 2. Start of turn

When an actor's turn begins, in this order:

1. **Effect durations** count down; expired effects are removed ([effects.md](effects.md) §3).
2. **Cooldowns** of its abilities count down: an ability with cooldown N is unusable on the owner's next N
   turns and usable again on the (N+1)th turn after use ([abilities.md](abilities.md) §4).
3. **Energy** regenerates by `energy_regen`, up to `max_energy`.
4. `turn_started` triggers fire (e.g. poison damage, regeneration).
5. If the actor died, or an effect prevents it from acting (stun), the turn ends here.

---

## 3. What a unit may do in its turn

A unit's turn is **move + `actions_per_turn` actions** (the stat, default 1; commanders have it too):

- **Movement**: the unit may make **one move** per turn, using its movement budget
  ([combat-map.md](combat-map.md) §6). After that its movement is used up, even if budget is left. It may
  still act after moving (move then attack).
- **Actions**: each use of the basic **Attack**, or of an ability that consumes an action, uses up one of the
  `actions_per_turn`. With the default of 1 that is one action per turn.
- **Free abilities** (abilities that don't consume an action) can be used any number of times, before or
  after moving, as far as their own costs and limits allow, even with no action left.
- **End turn**: the player can end the turn at any point. Unused movement and unused actions are lost.

### 3.1 Ability flags

Each active ability declares its flags in data ([abilities.md](abilities.md) §3); they say what using it
consumes:

| Flag | Effect |
|------|--------|
| `consumes_action` | Uses one of the turn's `actions_per_turn`. The basic Attack has this. |
| `consumes_movement` | Sets the remaining movement budget to 0 (e.g. "Brace", heavy weapons). *Future.* |
| `ends_turn` | The turn ends right after the ability resolves. |

Common combinations (shipped: Rally and Bombard use an action only; Strike is free; Resurrect and Line Shot
use an action and end the turn; [abilities.md](abilities.md) §3.2):

| Example | consumes_action | consumes_movement | ends_turn |
|---------|:---:|:---:|:---:|
| Basic attack (move then attack, HOMM3-like) | ✔ | | ✔ |
| Shoot then keep moving ("skirmisher") | ✔ | | |
| Toss a grenade (free) | | | |
| Dig in (+defence, no more moving) | | ✔ | |
| Overwatch (arm a reaction, end turn) | ✔ | ✔ | ✔ |

> The basic Attack ends the turn by default, so "move then attack" is the normal pattern. A unit type
> can replace its basic attack with one that doesn't end the turn (e.g. tag-driven [Skirmisher]).

### 3.2 Order of actions in the turn

Within a turn the player issues orders one at a time (`move`, `attack`, `use_ability`, and `end_turn`).
Only the active actor's orders are accepted (a unit, or a commander, which can use skills and `end_turn`). Each order is
validated against the current state and resolves immediately ([conditions-and-events.md](conditions-and-events.md) §4).
The server keeps, per actor and turn: remaining movement budget, the actions used, and whether the
turn has ended.

- **Move then attack is one order**: an attack order with a path ([attacks-and-damage.md](attacks-and-damage.md)
  §1.1). It is validated whole before anything changes, so a rejected attack never leaves a move behind. If a
  trigger during the move makes the attack illegal, the attack is interrupted (`order_interrupted`) and the
  order's full cost is paid: the turn ends. Victory is checked after each stage: if the move decides the
  battle (e.g. by the VP cap), the order stops there with `battle_ended`
  ([objectives-and-victory.md](objectives-and-victory.md) §1).

---

## 4. End of turn

1. `turn_ended` triggers fire.
2. Instant victory checks run: last alliance standing, an alliance reaching the VP cap
   ([objectives-and-victory.md](objectives-and-victory.md)).
3. The next actor in the round's order starts its turn, or the round ends.

### 4.1 Death of the active actor

If the active actor dies or leaves the battle during its own turn (a commander leaves when its side has no
living unit), **from any cause** (a start-of-turn step, a `turn_started`
trigger, a trigger set off by its own order such as a mine on its path), its turn ends at once: `turn_ended`
fires for it, victory is checked, and the next actor starts. The battle never waits on a dead actor.

## 5. End of round

1. `round_ended` is announced.
2. Objectives are scored ([objectives-and-victory.md](objectives-and-victory.md) §3): "Take and hold" scores
   each owned site, in ascending side order (a side out of the battle scores nothing); then impossible
   secondary missions are discarded and every hand is filled up again.
3. Victory checks: last alliance standing, VP cap, round limit.
4. If the battle continues, the next round's order is built.

Before the first round, the battle start does the same kind of setup: sites under starting units are captured
and the secondary hands are dealt; then victory is checked and round 1 starts.

`round_ended` is announced before the scoring, but its triggers run later. *Known limitation*: today they run
after the next round's opening events; nothing relies on `round_ended` triggers yet.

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

- Should there be a universal "Defend" action (skip turn for +defence) available to every unit, or only as a
  unit-specific ability?

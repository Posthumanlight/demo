# Map turns and orders

**Status:** Draft. Items marked **Proposed** are listed under *Open questions*.

The strategic layer is played in **days**. Every player plans its day at the same time; the server then resolves
all players' orders together, plays out the battles they cause, and closes the day. This doc owns the day's
structure, the order types, simultaneous movement, contact, and when battles happen. What each order *does*
(build, recruit, siege…) is owned by the doc it links to.

---

## 1. The day

```
Day N
 1. Orders     every player submits an order set (hidden), then Ready; or the deadline passes
 2. Resolution the server resolves all order sets at once, in fixed phases (§3)
      a. economy orders         (build, recruit, hire, laws, edicts, trade, claims, army transfers in nodes)
      b. movement               (lock-step, all armies together; visits; contacts)  §4
      c. sieges                 (siege days counted, assaults declared)             sieges.md
 3. Battles    every battle from 2b–2c is played out; the day waits for all of them  §5
 4. Results    battle outcomes applied in battle-id order: losses, retreats, captures, experience
 5. Day end    income → upkeep → refill → (week start: growth) → expiries → fog update → notifications
Day N+1
```

- Phases 2 and 4–5 are instant server work. Only phases 1 and 3 wait for players.
- **The day resolves as soon as every player is Ready**; the deadline only caps the wait. **Proposed.**
- The day-end order matters and is fixed: income first, so refill and upkeep pay from the new stockpile. Each
  step is owned by its doc ([resources-and-economy.md](resources-and-economy.md),
  [manpower-and-reinforcement.md](manpower-and-reinforcement.md), [buildings.md](buildings.md),
  [laws-and-edicts.md](laws-and-edicts.md)).

---

## 2. Orders

### 2.1 The order set

A player's day is one **order set**: an ordered list of orders. The player may edit it freely until Ready (or
until the deadline). Other players never see it, not even after resolution; they see only what their fog lets
them observe of its effects.

| Order | Owner doc | Phase |
|-------|-----------|-------|
| Build (in a city or node) | [buildings.md](buildings.md) | 2a |
| Recruit stacks (into a node's garrison or a visiting army) | [manpower-and-reinforcement.md](manpower-and-reinforcement.md) | 2a |
| Transfer stacks (army ↔ garrison, army ↔ army in the same node) | [armies.md](armies.md) | 2a |
| Hire / dismiss hero | [heroes.md](heroes.md) | 2a |
| Set law, issue edict | [laws-and-edicts.md](laws-and-edicts.md) | 2a |
| Claim a resource site (pay gold and manpower) | [items-and-map-sites.md](items-and-map-sites.md) | 2a |
| Trade at a market | [resources-and-economy.md](resources-and-economy.md) | 2a |
| Move army (full tile path) | this doc, §4 | 2b |
| Build siege weapons / assault | [sieges.md](sieges.md) | 2c |
| Diplomatic proposal or answer | [diplomacy.md](diplomacy.md) | day end |

### 2.2 Validation

- Every order is **validated when submitted**, against the state at the start of the day
  (`validate(state, player, order)`), so the player gets immediate feedback.
- The set is validated **as a whole** too: total costs must fit the stockpile at the start of the day, and the
  same stack can't be moved twice. Resources gained during the day (pickups, battle loot) arrive at day end and
  can't be spent before the next day.
- At resolution each order is **re-validated at its phase**. An order that became illegal through another
  player's actions (e.g. its path is now blocked) is cut short or dropped with an event saying why, as an
  interrupted battle order is ([turn-order-and-actions.md](<../combat design/turn-order-and-actions.md>)).
- A move order carries the **full path**; the server checks it step by step instead of re-running pathfinding,
  as in battle.

### 2.3 Ties between players

Economy orders of different players never interact, except over **shared, limited things** (the same hero for
hire in a shared pool, the last unit of a market). Such conflicts are settled by a draw from the match's random
generator, one draw per conflict in conflict-id order, never by submission time. **Proposed.**

---

## 3. Resolution phases

1. **Economy (2a).** Each player's economy orders apply in the player's own list order; players are processed in
   player-id order, which is safe because they don't interact (§2.3). Units recruited now can join an army that
   moves the same day.
2. **Movement (2b).** All move orders together (§4).
3. **Sieges (2c).** Siege counters advance; assaults ordered for today become battles
   ([sieges.md](sieges.md)).

Every phase produces events; the client plays them back as the day's animation (§7).

---

## 4. Movement

### 4.1 Movement points and steps

Each army has a daily budget of **movement points** (MP, [armies.md](armies.md)). Every step of its path, one tile to the
next, costs MP ([adventure-map.md](adventure-map.md) §6); a path may not cost more than the army has for the day.

**There is no time within the day.** MP and terrain decide only how *far* an army gets, never how early it gets there.
Instead, movement goes by the number of the step: all armies take their first step together, then their second, and so
on. A step through a swamp is one step, like a step on a road; it only costs more MP. **Proposed.**

### 4.2 Lock-step resolution

1. In each **step**, every army that still has path left enters its next tile, **all at once**.
2. Then the contact check (§4.3) runs over the new positions, then visits (§4.5).
3. An army in contact stops: its remaining path is dropped and its remaining MP is lost for the day.
4. Repeat until no army has path left. An army whose path is done stands still while the others go on.

Within a step, events are listed in army-id order, but nothing depends on that order.

### 4.3 Contact

**Two hostile player armies are in contact when, after any step, they stand in the same territory**
([adventure-map.md](adventure-map.md) §4), wherever they are in it. **Contact with a neutral guard is only on the same
or directly neighbouring tiles** (8 neighbours). Hostile = at war ([diplomacy.md](diplomacy.md)) or a neutral guard.
Contact starts a battle (§5).

- **An army defends the whole territory it stands in.** A hostile army can't walk past it; it can only take another
  way through the territory graph.
- **Swapping territories.** Two hostile armies that cross the same border in opposite directions in the same step
  are in contact too, although they never share a territory. Otherwise they could pass through each other.
  **Proposed.**
- **Neutral guards** are stationary and only guard their surroundings: walking next to one is a fight, crossing the rest
  of the territory is not. To pass a guarded crossing, an army must beat its guard.
- **Starting together.** Two hostile armies already in the same territory at the start of the day (e.g. war began at
  the last day end) are in contact before the first step if either of them has a move order. If neither has one, nothing
  happens. **Proposed.**
- Own and allied armies never make contact; they may pass through each other's tiles (§2 of
  [adventure-map.md](adventure-map.md)).

### 4.4 Several armies at once

- All contacts found in the same step that share an army or a territory form **one battle**. Every army is its own side;
  diplomacy sets the alliances. Battles already support N sides.
- An army that comes into contact, in a later step, with armies already stopped in contact **joins that
  battle**. **Proposed.** It arrives as reinforcement in the same fight rather than causing a second battle the
  same day.
- Because contact stops movement, **an army fights at most one battle per day** (it may also be the defender of
  an assault on the node it stands in, [sieges.md](sieges.md)).

### 4.5 Visits

- An army that enters an object's visit tile visits it in that step: it takes a pickup, claims a resource
  site, enters a market ([items-and-map-sites.md](items-and-map-sites.md)). A site can also be claimed without an army,
  by an order (§2.1). Entering a node's entrance tile enters
  an own or allied node, or starts a siege of a hostile one ([sieges.md](sieges.md)).
- Contact is checked **before** visits in each step: an army that makes contact on a visit tile fights first;
  the winner, if it still stands there, visits after the battle (phase 4).
- **Same visit tile, same step, not hostile** (own or allied armies): the army with the lowest id visits;
  for the others the object is already taken. **Proposed.** Otherwise the army that gets there in fewer steps wins,
  regardless of who submitted first.

### 4.6 Targets are tiles

Move orders target tiles, never moving armies: there is no "chase hero X" order. To intercept, a player moves
to where it expects the enemy to be. Stationary targets (nodes, objects, guards) are tiles too. **Proposed.**

---

## 5. Battles

- Every contact (§4.4) and every assault ([sieges.md](sieges.md)) of the day becomes a battle, numbered in a
  stable order (contacts by step, then assaults; ties by the lowest army id involved). Each gets its own seed from the match's random
  generator, one draw per battle in battle-id order.
- The battle is built from the map situation ([battle-integration.md](battle-integration.md)): the battle map
  from the tile terrain, a side per army, the hero as commander, the stacks as units.
- All of the day's battles run **in parallel**, each one activation at a time, as specified in the combat docs.
- **The day waits for every battle.** Day N+1's orders open only after all of day N's battles are over.
- **Auto-resolve vs neutrals.** A battle against neutral guards only may be auto-resolved by its player: the sim
  plays both sides with the AI, from the battle's seed, so the result is deterministic and replayable. Battles
  between players are always played.

---

## 6. Keeping days moving

Turn = day and "the day waits for every battle" make waiting the main pacing risk. The counter-measures:

| Problem | Measure |
|---------|---------|
| A player never submits orders | At the deadline the player's order set is empty (armies hold, nothing is built). After **3** missed days in a row the AI plays that player until they return. **Proposed.** |
| A player never takes a battle activation | Each activation has its own deadline; when it passes, the AI takes that activation. **Proposed.** |
| A player sits on a battle vs neutrals | The deadline auto-resolves it (§5). **Proposed.** |
| Everyone is fast | The day resolves as soon as all are Ready (§1); battles end as fast as they are played. |

Deadlines are two match settings chosen at setup ([victory-and-match-setup.md](victory-and-match-setup.md)):

| Setting | Range |
|---------|-------|
| **Map turn duration** (a day's orders) | 1 minute to unlimited |
| **Battle turn duration** (one activation) | 20 seconds to unlimited |

With an unlimited duration the deadline measures above don't apply to that part of the game: the match simply
waits for its players.

---

## 7. What players see

- During phase 1 a player sees only its own pending orders and the state at the start of the day, filtered by its
  fog ([fog-of-war.md](fog-of-war.md)).
- After resolution each player receives **the day's events filtered by its fog**: it sees an enemy army's steps
  only while that army is in its vision. The client plays the events back step by step, so
  movement, contacts and visits animate in the order they happened.
- Battle results reach other players only as far as their fog shows the battle site.

---

## 8. Worked example

Hero **H1** (player 1, 12 MP per day) and hero **H2** (player 2, 8 MP), at war, on grass (orthogonal step =
4 MP). Budgets are tiny to keep the example short. Row 0, columns 0–6; columns 0–2 belong to territory **T1**, columns
3–6 to **T2**, and the two are linked:

```
             T1    | T2
day start:   H1 . . | . . . H2        H1 moves east 3 steps (12 MP), H2 moves west 2 steps (8 MP)
step 1:      . H1 . | . . H2 .        H1 in T1, H2 in T2: no contact
step 2:      . . H1 | . H2 . .        no contact; H2's path is done
step 3:      . . .  | H1 H2 . .       H1 enters T2, where H2 stands → contact
```

H1 and H2 fight on day N; neither moves further. Had H1 ordered only two steps, it would stand at column 2, still in T1:
no contact, and the day ends with them two tiles apart in different territories. On day N+1 there is a fight as soon as
one of them enters the other's territory. Submission order plays no part in any of this.

---

## 9. Data and code shape (Proposed)

- Runtime state in `sim/adventure/` (`RefCounted`/`Resource`, no Nodes), mirroring the battle sim:
  `validate(state, player, order)` for submission and `resolve(state, order_sets) -> events` for the day.
- Map orders and events serialize with `to_dict()`/`from_dict()` through a codec, like battle orders and events;
  every order and event type is registered there.
- The match's random generator is a `BattleRandom`-like class with its full state saved.
- Replays: the initial state, the seed, each day's accepted order sets, and each battle's order log.

---

## 10. Open questions

(Settled: hostile player armies fight in the same territory, neutral guards on neighbouring tiles (§4.3); there is no
time within the day (§4.1).)

- Resolve the day as soon as every player is Ready (§1)? (Proposed: yes.)
- Shared, limited things (§2.3): settled by a random draw from the match generator? An alternative is a rotating
  priority (player order rotated each day, as battle side order is rotated).
- Armies move step by step, all together, and terrain never delays a step (§4.1)? (Proposed: yes.)
- Two hostile armies that swap territories in the same step (§4.3): in contact? (Proposed: yes.)
- Starting the day in the same territory (§4.3): contact only if one of them moves? (Proposed: yes.)
- Late arrivals join a battle already formed that day (§4.4)? (Proposed: yes.)
- Same visit tile in the same step, not hostile (§4.5): lowest army id wins? (Proposed: yes; alternative: a draw.)
- No "follow army" orders (§4.6)? (Proposed: none in v1.)
- What happens when a deadline passes: AI takeover after 3 missed days, AI plays a missed activation (§6)?
  (The two durations themselves are settled: map turn 1 min – unlimited, battle turn 20 s – unlimited.)
- Deadline auto-resolve of battles vs neutrals (§6): the agreed rule is "the day always waits for every battle";
  this adds a cap so one absent player can't freeze the match. Keep it?

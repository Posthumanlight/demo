# Objectives and victory

**Status:** Implemented: last alliance standing, the VP cap and the round limit (§1); victory points (§2);
objective sites with sticky capture (§3.1); one primary objective per army (§3.2); random secondary missions
(§3.3). *Future*: retreat (§4), battle results for the adventure map (§5), multi-tile areas, control radius,
site requirements and effects, counter-based tasks (§3.5).

Battles are won by **alliances**. An alliance wins by being the last one standing, by reaching the
**victory point cap**, or by having the most victory points when the **round limit** runs out.

---

## 1. How a battle ends

| Ending | When checked | Result |
|--------|--------------|--------|
| **Last alliance standing** | After every action, at the end of every turn and round | The only alliance with units left on the grid wins. |
| **Victory point cap** | After every action and every stage of a multi-stage order, at the end of every turn and round (so whenever VP may have been scored) | The first alliance to reach the cap wins: a kill that takes it over the cap mid-turn ends the battle at once. |
| **Round limit** | At the end of the last round, after that round's scoring | The alliance with the most VP wins; a tie is a **draw**. |
| **Retreat** (*Future*) | When a side retreats | That side leaves the battle (§4); then the other checks apply. |

- The checks run in this order: last alliance standing, VP cap, round limit. The first that decides the battle
  ends it.
- If everyone is eliminated at the same moment (e.g. a death explosion), the battle is a **draw**.
- **VP-cap tie:** if two or more alliances are at or above the cap and tie for the highest total, nobody wins
  yet: the battle continues until one is ahead or the round limit is reached.
- **Only alliances still in the battle win on VP.** The VP cap and the round limit compare only alliances with
  at least one side still in the battle (a side is in the battle while it has a living unit). An eliminated
  alliance keeps its VP (they are shown and reported) but can't win on them: e.g. if it was tied at the cap, the
  other alliance now leads alone and wins; at the round limit the most VP among the remaining alliances wins.
- **Mid-order endings.** The checks also run between the stages of a multi-stage order: if the move of a
  move-then-attack ([attacks-and-damage.md](attacks-and-damage.md) §1.1) ends the battle (e.g. its capture
  completes a mission that crosses the VP cap), `battle_ended` is the order's last event and the attack is never
  made. The order's cost is still paid, as for an interrupted order (it no longer matters: the battle is over).
- The scenario defines the **VP cap** and the **round limit**. Both are optional: `0` turns one off, and a pure
  "fight to the death" battle sets neither.
- A battle ended by VP reports reason `vp_cap` or `round_limit`; the winners are **all sides of the winning
  alliance**.

---

## 2. Victory points

- VP are scored by a **side** (an army) through its own objectives (§3). An **alliance's VP total** is the sum
  of its sides' VP. The alliance total is what the endings (§1) compare, and what the HUD and the battle
  result show; the per-side split is shown on request (a tap: touch first, no hover).
- All objectives, VP totals, owned sites and dealt missions are **public**: every player sees everything.
- VP are only gained, never lost.
- **A side no longer in the battle scores nothing** (no living unit, e.g. wiped out): its primary doesn't score
  at round end, and its missions don't score from events, even a kill credited to one of its dead units. Its
  VP stay with its alliance (§1).
- Each scoring fires `victory_points_scored` (side, amount, objective, mission, the side's new total and its
  alliance's new total), so abilities and triggers can react (e.g. a future commander skill
  "when we score VP: +3 TP").

---

## 3. Objectives

Objectives are data: one `.tres` file per objective in `data/objectives/`. Each has:

| Property | Meaning |
|----------|---------|
| `id`, `display_name` | Identity and UI. The name may contain the mission's parameters, e.g. "Secure {site}". |
| `category` | `primary` or `secondary` (§3.2, §3.3). A primary can't be dealt as a secondary and the other way round. |
| `vp` | The VP it gives each time it scores. |
| kind | What it reacts to and when it scores: one class per kind; the shipped kinds are in §3.2–§3.4. |

A **mission** is one objective given to one side, with its parameters filled in (e.g. which site). Missions have
ids (ascending, in the order they were given) so the client and the replay can refer to them.

**Kill credit.** A kill counts for a side when the destroyed stack was **hostile** to that side and the
**killer belongs to that side**: one of its units (living or dead) or its commander (the `killer` of
`unit_died`). An ally's kill scores for the ally's own objectives, not yours. A death with no killer, or a
friendly kill, scores for nobody.

**Objectives react through the trigger queue.** Captures and mission scoring are global after-phase listeners
([conditions-and-events.md](conditions-and-events.md) §4.2), so they obey its **chain limit**: their events
would be one level deeper than the event they react to, so an event already at depth 8 (the end of a chain of
eight triggers) captures nothing and scores nothing (`trigger_skipped` records the skipped listener). This is
deliberate: the loop guard has no exceptions. No shipped trigger chain gets that deep.

### 3.1 Objective sites

An **objective site** is **one tile** of the grid, marked in the scenario (not in the map, so a map can be reused
with other objectives). Sites have an `id` and a `display_name`. A site's tile must be in bounds and passable. On
generated maps the generator places the site tiles by its slots: random spots inside a region (anywhere across the
map, at a chosen depth between the armies), always as fair mirror pairs (or the centre cell alone), and keeps a
reserved area around each clear ([procedural-battle-maps.md](procedural-battle-maps.md) §5.2). The number of sites
varies per map; they are named `A`, `B`, `C`… in row-major order.

- **Capture on entering.** A unit captures a site when its footprint **covers the site's tile**:
  - at the **end of a move** (where the unit stands once `unit_moved` resolves; passing through on the way doesn't
    count, and a unit pushed off the tile by an earlier reaction doesn't take it);
  - when it is **revived** onto the tile ([abilities.md](abilities.md) §6);
  - when it **starts the battle** on the tile.
- **Sticky.** The site belongs to the capturing **side** until another side captures it. It stays owned after the
  unit leaves or dies.
- An alliance **owns** a site when one of its sides owns it. An ally stepping on your alliance's site takes it
  over for its own side: the alliance still owns it (no change to the alliance's site count), but it counts as
  that ally's capture (e.g. for its "secure" mission).
- **No contest.** Only a unit standing on the tile counts, and only one unit can stand on a tile, so a site is never
  contested.
- Each capture fires `site_captured` (site, new side, previous side, the capturing unit). Nothing fires when
  the owner doesn't change.
- *Future*: multi-tile areas, a control radius (on or next to the area), contested areas, requirements on who can
  capture (e.g. only [Infantry]) and effects on holders (e.g. +defence while on the site).

### 3.2 Primary objectives

- Each army (side) has **one primary objective**. For now the scenario assigns it; later the player chooses it
  for the army before the battle. A side without one scores no primary VP.
- Each army scores **only from its own primary**: an army whose primary is "Destroy the enemy" gets no primary VP
  for owning sites, even though its sites still count for its allies' "Take and hold".
- Primaries score every time their rule is met, for the whole battle.

| Primary | Scores |
|---------|--------|
| **Take and hold** (`take_sites`) | At the end of each round: `vp` for every site **its alliance** owns, while the side is still in the battle (§2). Two allied armies with this primary both score for the same sites. |
| **Destroy the enemy** (`destroy_enemy`) | `vp` for every hostile stack the side destroys (kill credit above), at once. |

### 3.3 Secondary missions

- Each side holds a **hand of secondary missions** (`hand_size`, default 2), dealt at the start of the battle from
  the scenario's **secondary pool** using the battle's seeded random generator.
- A secondary **scores once**. Then it leaves the hand (`mission_completed`) and a **replacement is dealt** at
  once (`mission_dealt`).
- **Dealing.**
  1. The candidates are built in a fixed order: the pool's order, then each objective's possible parameters,
     sorted:
     - "Secure {site}": every site the side doesn't own itself, by site id;
     - "Destroy an enemy {unit_type}": the exact unit type of every living hostile stack, by type id;
     - "Destroy an enemy [{tag}]": each of the objective's candidate tags that a living hostile stack has, in
       the listed order.
  2. A candidate identical to a mission already in the hand (same objective, same parameters) is left out.
  3. One candidate is drawn with the battle's random generator (one roll per mission dealt).
  4. With no candidate, the hand stays short; it is filled again at the end of the round.

  Every side is dealt and refilled, including a side whose units are all gone: its missions can never score
  again (§2), but dealing (and its random rolls) stays uniform and deterministic.

  A roll is made only when there is at least one candidate, so a scenario without a secondary pool (or a refill
  with nothing to deal) makes no random rolls for missions.
- **Impossible missions.** At the end of each round, a mission that can no longer be completed (no living hostile
  stack of its type or tag is left, e.g. an ally destroyed the last one) is discarded (`mission_discarded`), and
  every hand is filled up again.

| Secondary | Completed when |
|-----------|----------------|
| **Secure {site}** (`secure_site`) | The side captures that site (§3.1). |
| **Destroy an enemy {unit_type}** (`hunt_type`) | The side destroys a hostile stack whose unit type is **exactly** that type: a variant doesn't count (a Magi Synesis is not a Magi Noviate). |
| **Destroy an enemy [{tag}]** (`hunt_tag`) | The side destroys a hostile stack with that tag ([tags.md](tags.md)). |

**Unit types in objectives.** "Destroy an enemy {unit_type}" is the one place where a rule names a unit type instead
of a tag ([tags.md](tags.md) §5): an objective may name a type as content identity ("destroy their Katafractes").
Everything else (bonuses, targeting, movement) still asks tags.

### 3.4 Shipped objectives (demo)

| Objective | Category | VP |
|-----------|----------|----|
| Take and hold (`take_sites`) | primary | 5 per site owned by the alliance, each round end |
| Destroy the enemy (`destroy_enemy`) | primary | 10 per hostile stack destroyed |
| Secure {site} (`secure_site`) | secondary | 15 |
| Destroy an enemy {unit_type} (`hunt_type`) | secondary | 20 |
| Destroy an enemy [{tag}] (`hunt_tag`; candidate tags infantry, vehicle, aircraft) | secondary | 15 |

The demo scenario ([combat-map.md](combat-map.md) §14) has three sites (A, B, C); side 1 and side 3 play
"Take and hold", side 2 "Destroy the enemy"; the VP cap is 60 and the round limit 8; each side holds 2
secondaries.

### 3.5 Kinds of objective

Each kind is one class (implemented) that says which events it reacts to, whether it scores at the end of a round,
which parameters it can be dealt with and when it becomes impossible. New objectives of an existing kind are
data; a new kind is one class. *Future* ideas for later kinds, using the event and condition system
([conditions-and-events.md](conditions-and-events.md)):

| Example | Scoring |
|---------|---------|
| *Cut them down*: kill 50 enemy creatures | Counter on `damage_dealt.creatures_killed` → 20 VP when the counter reaches 50. |
| *Hold the line*: own both bridges at the end of a round | End of round, condition on two sites → 15 VP. |
| *Survive*: the banner unit is alive at round 5 | `round_ended` with round = 5 and a condition on a tagged unit → 25 VP. |
| *First blood* | First `unit_died` of a hostile unit → 5 VP. |

They need two building blocks beyond conditions: **counters** (accumulate a value from events) and
**thresholds** (score when a counter reaches a value).

---

## 4. Retreat (*Future*)

- A side may retreat on its **commander's turn** ([commanders-in-battle.md](commanders-in-battle.md) §3).
- All of that side's units leave the grid immediately (not dead: their stacks survive with their current
  counts). `side_retreated` fires.
- The retreating side's VP stay with its alliance; if allies remain, the alliance can still win.
- What happens to a retreating army afterwards (where it goes, costs) is an adventure-map rule.

---

## 5. Battle results

The battle reports to the adventure map (*Future*, beyond the outcome):

- The outcome: winning alliance or draw, and how it ended (annihilation, VP cap, round limit, retreat).
- For every side: surviving stacks and their counts, whether it retreated, its VP and its alliance's VP.
- Resurrected creatures count as survivors; summoned stacks don't (they vanish, [abilities.md](abilities.md) §6).

---

## 6. Open questions

(Settled: the VP-cap tie plays on (§1); VP are never lost (§2).)

- Round-limit draw: should there be a tiebreaker (e.g. remaining army value) instead of a draw?
- Do sites have their own effects on holders (e.g. +defence while on the site)?
- How the player picks the primary before the battle (army setup screen, adventure map).

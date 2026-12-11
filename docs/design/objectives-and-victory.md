# Objectives and victory

**Status:** Last alliance standing is implemented (§1). Victory points, objectives, retreat and the round
limit are *Future*.

Battles are won by **alliances**. An alliance wins by being the last one standing, by reaching the
**victory point cap**, or by having the most victory points when the round limit runs out.

---

## 1. How a battle ends

| Ending | When checked | Result |
|--------|--------------|--------|
| **Last alliance standing** | After every action and at the end of every turn | The only alliance with units left on the grid wins. |
| **Victory point cap** | Whenever VP are scored | The first alliance to reach the cap (e.g. 100) wins. |
| **Round limit** | At the end of the last round | The alliance with the most VP wins; a tie is a **draw**. |
| **Retreat** | When a side retreats | That side leaves the battle (§4); then the other checks apply. |

- If everyone is eliminated at the same moment (e.g. a death explosion), the battle is a **draw**.
- If two alliances pass the VP cap during the same scoring step, the one with **more VP** wins; equal → the
  battle continues until one is ahead or the round limit is reached. **Proposed.**
- The scenario defines the **VP cap** and the **round limit** (both optional: a pure "fight to the death"
  battle sets neither).

---

## 2. Victory points

- VP belong to an **alliance** (allied sides share one VP total).
- All objectives, VP totals and progress are **public**: every player sees everything.
- VP are only gained, never lost. **Proposed.**
- Each scoring fires `victory_points_scored` (an event: abilities and triggers can react, e.g. a commander skill
  "when we score VP: +3 TP").

---

## 3. Objectives

Objectives are data, defined per scenario. Each has:

| Property | Meaning |
|----------|---------|
| `id`, `display_name`, `description` | Identity and UI. |
| `category` | `primary` or `secondary`: UI grouping (and adventure-map consequences); no difference in scoring rules. |
| `applies_to` | Which alliances can score it: all, or a specific side or role (e.g. only the defender). |
| `scoring` | How and when it gives VP (§3.2). |
| `repeatable` | Whether it can score more than once. |

### 3.1 Points of interest (control objectives)

A **point of interest** is an area on the map (one cell or several), marked in the scenario.

- **Control is decided at the end of each round.** An alliance controls a point if **at least one of its
  units** stands on the area or adjacent to it (within the point's `control_radius`, default 1), **and no
  other alliance's unit does**.
- **Contested = nobody.** If units of several alliances are within the radius, nobody controls the point
  that round.
- A controlled point scores its VP for that round (e.g. 10 VP per round).
- `objective_control_changed` fires when control changes, for UI and triggers.
- Points of interest can have **requirements** (conditions on the units that count, e.g. only [Infantry]
  can hold it). **Proposed.**

### 3.2 Task objectives

Tasks score when their **condition** is met. They reuse the event and condition system
([conditions-and-events.md](conditions-and-events.md)), so new task types are mostly data:

| Example task | Scoring |
|--------------|---------|
| *Slay the Beast*: destroy the enemy [Monster] stack | `unit_died` where the unit is hostile and [Monster] → 30 VP, once. |
| *Cut them down*: kill 50 enemy creatures | Counter on `damage_dealt.creatures_killed` → 20 VP when the counter reaches 50. |
| *Hold the line*: control both bridges at the end of a round | End of round, condition on two points → 15 VP, repeatable. |
| *Survive*: still have the commander's banner unit alive at round 5 | `round_ended` with round = 5 and a condition on a tagged unit → 25 VP. |
| *First blood* | First `unit_died` of a hostile unit → 5 VP. |

Task scoring needs two building blocks beyond conditions: **counters** (accumulate a value from events)
and **thresholds** (score when a counter reaches a value).

---

## 4. Retreat

- A side may retreat on its **commander's turn** ([commanders-in-battle.md](commanders-in-battle.md) §3).
- All of that side's units leave the grid immediately (not dead: their stacks survive with their current
  counts). `side_retreated` fires.
- The retreating side's VP stay with its alliance; if allies remain, the alliance can still win.
- What happens to a retreating army afterwards (where it goes, costs) is an adventure-map rule.

---

## 5. Battle results

The battle reports to the adventure map:

- The outcome: winning alliance or draw, and how it ended (annihilation, VP cap, round limit, retreat).
- For every side: surviving stacks and their counts, whether it retreated, VP of its alliance.
- Resurrected creatures count as survivors; summoned stacks don't (they vanish, [abilities.md](abilities.md) §6).

---

## 6. Open questions

- VP-cap tie when two alliances pass the cap together (proposed: higher total wins, otherwise play on).
- Round-limit draw: should there be a tiebreaker (e.g. remaining army value) instead of a draw?
- Can VP ever be lost (e.g. a "lose 10 VP when your general dies" objective)? Proposed: no.
- Do points of interest have their own effects on holders (e.g. +defence while on the point)?

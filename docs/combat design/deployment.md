# Deployment phase ("turn 0")

**Status:** Implemented for hot-seat play (the sandbox on generated maps). *Future*: hidden simultaneous
submissions on the server, AI deployment, swapping two units.

Before round 1, each side may rearrange its units inside its **deploy zone**. Armies start where the scenario (or
automatic deployment, [procedural-battle-maps.md](procedural-battle-maps.md) §3.2) put them; turn 0 lets the
players change that before anyone acts.

---

## 1. When there is a turn 0

- A battle has a turn 0 when its scenario has **deploy zones** ([combat-map.md](combat-map.md) §13). Generated maps
  always do; the hand-made demo map has none, so it starts round 1 at once, as before.
- Each side uses the zone that lists it (allied sides share their slot's zone).

## 2. Who deploys, and when

- The sides that have a zone and at least one living unit deploy **one at a time, in ascending side id**.
- While a side deploys, it may move any of its units any number of times (§3), then press **Ready**.
- Ready hands turn 0 to the next side. After the last side's Ready the battle starts (§4).
- During turn 0 no battle order is accepted (move, attack, end turn, abilities): they fail with
  `BATTLE_NOT_STARTED`. After turn 0, deployment orders fail with `NOT_DEPLOYING`.

## 3. Moving a unit (redeploy)

A redeploy puts one unit of the deploying side at a new anchor. It is legal when the unit's **whole footprint** at
the new anchor:

- lies inside the side's deploy zone (else `OUTSIDE_DEPLOY_ZONE`);
- is in bounds, on passable ground and free of other units; the unit's own current cells count as free, so a 2x2
  can shift by one cell (else `BLOCKED`).

A redeploy is free (no movement points, no action) and can be repeated. It is not a move: there is no path,
it fires no movement triggers and **captures no objective site**. There is no swapping: the target cells must be
empty.

A unit of another side gives `NOT_DEPLOYING_SIDE`; an unknown unit `UNKNOWN_UNIT`.

**Tapping (client):** with a unit selected, a tap picks, of the legal anchors whose footprint covers the tapped cell,
the one nearest the unit's current anchor (ties: smaller y, then x), as a move does in battle. So a 2x2 tapped one
cell past its right edge moves one cell right, and one tapped on the zone's last column stays inside the zone.

## 4. Battle start

After the last Ready the normal battle start runs ([combat-overview.md](combat-overview.md) §4): `battle_started`,
the battle-start steps (every unit captures the site under its **final** position, then secondaries are dealt),
round 1 and its first turn.

## 5. Orders and events

| Order | Fields | Accepted when | Result |
|-------|--------|---------------|--------|
| `redeploy` | `unit`, `anchor` | the unit's side is deploying and §3 holds | `unit_redeployed` |
| `confirm_deployment` | `side` | `side` is deploying | `deployment_confirmed`, then `deployment_turn_started` (next side) or the battle start events |

| Event | Fields | Meaning |
|-------|--------|---------|
| `deployment_turn_started` | `side` | This side deploys now (the first one when the battle opens). |
| `unit_redeployed` | `unit`, `from`, `to` | A unit was put at another anchor in its zone. |
| `deployment_confirmed` | `side` | The side pressed Ready. |

Error codes: `NOT_DEPLOYING` (24), `NOT_DEPLOYING_SIDE` (25), `OUTSIDE_DEPLOY_ZONE` (26), plus `BLOCKED` and
`UNKNOWN_UNIT`.

## 6. Sandbox demo

The battle sandbox ([combat-map.md](combat-map.md) §14) shows turn 0 on generated maps: a panel in the right column
names the deploying side and has **Ready**. For trying armies out, it also has a **Demo army** box (demo only, not a
game rule):

- **Unit type ◀ ▶** cycles every shipped unit type; **Side ◀ ▶** cycles the deploying sides.
- **Add unit** adds a stack of 5 of that type for that side on a random free spot of the side's zone where its
  whole footprint fits; a full zone gives "No room for … in side N's deploy zone."
- **Remove selected** removes the tapped unit (any side). A side's last unit can't be removed ("A side needs at
  least one unit."), since the battle would end at once.
- Either rebuilds the battle from the edited army: every unit keeps its turn-0 position, and turn 0 starts again
  from the first side. Both are ignored while events are playing.

After a side's Ready the panel waits a moment before the next side can act, so a double tap on Ready can't skip a
side's deployment (hot-seat); a Ready pressed meanwhile is ignored with "Wait a moment, then press Ready again."
The Zones and ZoC overlays switched on during turn 0 apply from round 1.

## 7. Asynchronous play (Future)

On the server each side will submit its deployment (its redeploys and Ready) without seeing the others' until every
side has submitted, as for simultaneous map orders. The sim already accepts the orders one side at a time; hiding
them is a server rule.

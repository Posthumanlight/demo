# Armies

**Status:** Draft. A hero's army (§1) and hiring at mercenary camps (§2) are implemented (M20). Splitting and merging, garrisons and
battles (§3) are **Planned**: until battles are connected to the map, an army is only shown.

---

## 1. A hero's army

- Every hero leads up to **7 stacks**. A stack is a unit type and a number of creatures.
- Units of a type the army already has join that stack.
- A type without a stack needs a free place; without one it can't be hired.
- A hero starts without an army (*Planned:* a starting army).

---

## 2. Mercenary camps

The only places on the map where units are hired. Recruiting in cities comes with [buildings.md](buildings.md).

- A camp offers **2 different unit types**. Every unit type of the game is equally likely.
- The number of each is what a **strength of 150** makes, rounded ([neutrals.md](neutrals.md) §2 for the power of a unit):

| Unit | Power | In stock | Gold each |
|---|---|---|---|
| Magi Noviate | 8 | 19 | 80 |
| Magi Synesis | 10 | 15 | 100 |
| Assassin | 26 | 6 | 260 |
| Katafractes | 41 | 4 | 410 |

- **Every week a new offer:** on days 8, 15, 22, … both types are drawn again and the stock is full. What is hired out during a
  week stays gone. Nothing piles up.
- The offer follows from the match's seed, the camp and the week.
- **Mercenaries cost gold only**, no manpower: they are not the player's own people. Prices are in `data/units/unit_prices.json`,
  one line per unit, **balanced by hand**. New units get a starting price of 10 × their power from `tools/unit_power.gd`, which never
  changes a number that is there. Every shipped unit must have a price.
- Talents lower the price ([hero-talents.md](hero-talents.md) §4); it is rounded up and never below 1.
- Two players who hire at the same camp on the same simultaneous day clash, as at a mine
  ([map-turns-and-orders.md](map-turns-and-orders.md) §2.3).

---

## 3. Planned

Splitting and moving stacks, giving units to another hero, garrisons, what battles do to an army
([battle-integration.md](battle-integration.md)), recruited size and refill
([manpower-and-reinforcement.md](manpower-and-reinforcement.md)).

---

## 4. Open questions

- Should a region's theme decide which mercenaries a camp offers, as asked for guards in [neutrals.md](neutrals.md) §5?

# Neutral guards

**Status:** Draft. What a guard is, unit powers and guard armies (§1–§3) are implemented. Their battles (§4) are **Planned**: until
then every guard is beaten without losses. A beaten guard gives experience ([heroes.md](heroes.md) §5). Items marked **Proposed** are listed under *Open questions*.

A neutral guard is an army that belongs to nobody. It stands still and keeps heroes away from something valuable.

Where guards are placed and how strong they are is in [strategic-map-generation.md](strategic-map-generation.md) §4.4, when a hero
meets one in [map-turns-and-orders.md](map-turns-and-orders.md) §4.3.

---

## 1. What a guard is

- It has a tile, a **strength** (a number, today 130 to 1000) and what it guards ([items-and-map-sites.md](items-and-map-sites.md) §5).
- Its **army** follows from the strength (§3): up to 7 stacks, like a hero's. A hand-made map can give a guard an exact army instead;
  then the strength is only a label.
- Players see the whole army before they fight: on the map as the leading unit, in texts with exact numbers. **Proposed.**

---

## 2. Unit power

**Power** says what one creature of a unit type is worth. An army of strength 260 is 10 creatures of power 26, or 26 of power 10.

- All powers are in one file, `data/units/unit_power.json`, and are **balanced by hand**:

```json
{
	"version": 1,
	"power": {
		"assassin": 26,
		"katafractes": 41
	}
}
```

- Whole numbers from 1. The file must list every shipped unit once and nothing else; the game says which one is missing, unknown or
  listed twice.
- **New units** get a starting value from `tools/unit_power.gd`, which also fills in their price as mercenaries
  ([armies.md](armies.md) §2). It never changes a number that is there, unless it is told to calculate all of them anew (`--all`;
  `--table=power` leaves the prices alone). If the file lists a unit that doesn't exist, it writes nothing: the id may just be mistyped.
  `--drop` takes out units that are really gone.
- The starting value is √(toughness × damage), where toughness is `hp × (100 + defence) / 100` and damage is `attack`, raised by the
  average of its critical hits. Two armies of equal power are then about equally strong. Range, speed and abilities don't
  count: correct those by hand.
- Changing a unit's stats doesn't change its power.

---

## 3. From strength to an army

1. **How many unit types:** rolled by weight among the rows the guard is strong enough for (`data/adventure/guard_armies.tres`):

| Unit types | Weight | From strength |
|---|---|---|
| 1 | 90 | 0 |
| 2 | 7 | 500 |
| 3 | 3 | 800 |

   A strength of 500 to 799 therefore gives 93 % one type and 7 % two. More rows, up to 7 types, need no code.

2. **Which ones:** the types share the strength equally. A unit fits if its share buys **5 to 40** creatures (rounded). The army draws
   different ones among those that fit, all equally likely. So weak guards are weak units and strong guards strong ones.
3. If fewer units fit than were rolled, the army has fewer types. If none fits, it is the one that comes closest.
4. The strongest unit leads: it is the one seen on the map.

With today's powers (the number in brackets), one unit type:

| Strength | Magi Noviate (8) | Magi Synesis (10) | Assassin (26) | Katafractes (41) |
|---|---|---|---|---|
| 130 | 16 | 13 | 5 | – |
| 250 | 31 | 25 | 10 | 6 |
| 600 | – | – | 23 | 15 |
| 1000 | – | – | 38 | 24 |

- **Nothing is stored.** The army is worked out from the map's seed, the guard's id and its strength (`GuardArmies.of`), always with the
  same result. The rules, the texts and the map all ask there.
- So a new unit, or a new power, changes the guards of existing maps. **Before matches can be saved, the armies must become part
  of the match**: a running match must not change with the content, and a guard that survives a battle has lost creatures.

---

## 4. Battles (Planned)

- Meeting a guard starts a battle against its stacks ([map-turns-and-orders.md](map-turns-and-orders.md) §5); it may be auto-resolved.
- What the guard keeps when the hero retreats, whether guards grow over time or join a strong hero: not decided.

---

## 5. Open questions

- Exact numbers for everybody, or "a few", "many", "a horde" until a hero has scouted them?
- Should a region's theme or a faction decide which units guard there? With one faction there is nothing to choose from yet.
- Is an equal share per type right, or should the leading unit get more?
- Are small whole numbers fine enough? One step is 12 % for the weakest unit. Powers and guard strengths can be scaled up together.

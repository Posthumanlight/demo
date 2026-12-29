# Hero talents

**Status:** Draft. Skills, perks, the level-up offer (§1–§3) and the placeholder talents (§4) are implemented (M20). Battle talents,
faction trees and odds changed by laws (§5) are **Planned**. Items marked **Proposed** are listed under *Open questions*.

A hero that goes up a level learns one talent. How it gets there is in [heroes.md](heroes.md) §5.

---

## 1. Skills and perks

- A **skill** has three ranks, I to III. Rank II needs rank I, rank III needs rank II.
- A **perk** needs a skill of a certain rank.
- In the data both are the same thing: a **talent** with a list of talents it needs. Longer trees need no code.

| Field | Meaning |
|-------|---------|
| `id`, `display_name`, `description` | Identity and player text. |
| `requires` | Talents the hero must know first. Empty = it can always be learned. |
| `weight` | How often it is offered, compared with the others. |
| `modifiers` | What it changes: stat modifiers on the hero's map stats ([heroes.md](heroes.md) §4). |

One file per talent, `data/adventure/talents/<id>.tres`. A talent nobody could ever learn is an error when the rules are loaded.

---

## 2. The offer

- Every level above the first gives **one choice** among up to **four** talents:
  - up to 2 that need something the hero already knows, and
  - up to 2 that need nothing.
  - If one group has too few, the other fills up.
- They are drawn by weight among all the hero could learn now.
- **The offer never changes while it waits.** It follows from the match's seed, the hero and how many talents it knows. So it is the
  same after a rewound day, after loading, and however long the player waits.
- When nothing is left to learn, a level gives nothing.

---

## 3. Choosing

- A choice may be **postponed**. The hero's level button in the HUD says so until it is made
  ([match-screen.md](../ui/match-screen.md) §3). So an open choice can never hold up the end of a day.
- Several open choices are made one after the other; each offer already counts what was learned before it.
- A talent works at once. More movement counts from the next morning.
- A choice made is final.

---

## 4. Placeholder talents

All of them work on the map today. Numbers and names are placeholders.

| Skill | Each rank | Perk | Needs | Gives |
|---|---|---|---|---|
| Logistics | +10 % movement | Forced March | Logistics II | +6 movement |
| Commerce | the market gives 10 points more ([resources-and-economy.md](resources-and-economy.md) §3) | Caravan Master | Commerce I | +5 points, +3 movement |
| Diplomacy | hiring costs 10 % less | Recruiter | Diplomacy II | 5 % less, +5 % experience |
| Learning | +10 % experience | Field Studies | Learning I | +5 % experience, +3 movement |

Percentages of several talents are added up before they are applied, as in battle
([units-and-stats.md](<../combat design/units-and-stats.md>) §3).

---

## 5. Planned

- **Battle talents:** passives and skills for the hero as commander
  ([commanders-in-battle.md](<../combat design/commanders-in-battle.md>)), once battles are connected to the map.
- Trees per faction or hero class; laws that change the odds ([laws-and-edicts.md](laws-and-edicts.md)).

---

## 6. Open questions

- Should a level also raise the commander's battle stats, as in HoMM? To be decided with battle talents.
- Can a talent be unlearned? (Proposed: no.)

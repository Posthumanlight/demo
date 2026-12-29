# Tags

**Status:** Implemented: tag definitions (`data/tags/tag_catalog.tres`), `grants` closure with cycle checks,
tag queries (§4), unit tags from unit types and from passive abilities (§3.1). *Future*: tags granted by
effects, tags on terrain and effects as condition carriers, expanding ability tags through `grants`.

Tags are labels such as [Infantry], [Human] or [Faction_Name]. They are the main way rules refer to
*kinds* of things: a bonus "against [Cavalry]", an aura "for [Human] allies", a dispel "of [Magic]
debuffs", an ability "usable only in [Forest]". Any interaction can be gated by tags, without any rule
naming a specific unit type.

---

## 1. Tag definitions

Every tag is a **tag definition** (data):

| Property | Meaning |
|----------|---------|
| `id` | Stable `snake_case` id, e.g. `infantry`, `space_marine`, `faction_name`. |
| `display_name` | Shown in the UI as `[Display Name]`. |
| `category` | UI grouping only: e.g. `type`, `race`, `faction`, `keyword`, `ability`, `effect`, `terrain`. No rule meaning. |
| `grants` | Other tags this tag implies (see §2). |
| `visible` | Whether players see it (internal helper tags can be hidden). |
| `description` | Tooltip. |

Tags are **flat**: there is no hierarchy in the ids themselves. Grouping is done with `grants`.

---

## 2. Tags granting tags

A tag can **grant** other tags. A unit with [Space_Marine] automatically also has every tag that
[Space_Marine] grants, and every tag *those* grant, and so on.

```
space_marine ── grants ──> infantry, human, imperium
imperium     ── grants ──> faction_imperium_any
```

A unit tagged only `space_marine` has the **effective tag set**
`{space_marine, infantry, human, imperium, faction_imperium_any}`.

- The effective set is the **transitive closure** of the unit's tags under `grants`.
- Cycles (`a` grants `b`, `b` grants `a`) are a **data error** rejected when definitions are loaded.
- Rules always match against the effective set. Data authors give a unit its most specific tags and let
  `grants` add the general ones.

---

## 3. What carries tags

| Carrier | Example tags | Typical use |
|---------|--------------|-------------|
| **Unit types** | [Infantry], [Human], [Cavalry], [Undead], [Faction_Name], [Flying_Creature] | Bonuses vs, aura recipients, targeting limits. |
| **Commanders** | [Faction_Name] | Skills and auras limited to the commander's faction ([commanders-in-battle.md](commanders-in-battle.md) §5). |
| **Abilities** | [Attack], [Melee], [Ranged], [Spell], [Fire], [Psychic], [Heal] | Immunities ("immune to [Psychic]"), restrictions ("silenced: can't use [Spell]"), bonuses ("+20 % [Fire] damage"). |
| **Effects** | [Magic], [Poison], [Stun], [Morale], [Positive], [Negative] | Dispels ("remove [Magic] debuffs"), immunities, stacking groups. |
| **Terrain types** | [Forest], [Water], [Ruins], [Obstacle] | "+2 defence in [Ruins]", "can't use [Fire] in [Water]". |

### 3.1 Dynamic tags on units

A unit's effective tags are not fixed for the whole battle:

- **Effects and passive abilities can grant tags** while active (e.g. a debuff granting [Burning], a stance
  granting [Entrenched]). Granted tags expand through `grants` like any other.
- Tags are re-evaluated whenever effects change, so a rule that asks "has [Burning]?" always sees the
  current state.

### 3.2 Keyword tags

Some tags act as **keywords**: rules check for them to grant an exception, as with `ignores_zoc`
([combat-map.md](combat-map.md) §9). A keyword does nothing by itself; it only matters to the rules that check it.
New keywords are added as tag definitions plus the rule that checks them.

Line-of-sight keywords ([attacks-and-damage.md](attacks-and-damage.md) §3). Rules check only the four hidden effect
tags; [Towering] and [Artillery] are the visible keywords that grant them:

| Tag | Visible | Grants | Effect |
|-----|---------|--------|--------|
| `ignores_line_of_sight` | no | | Its own shots and abilities need no line of sight. |
| `always_visible` | no | | Shots and abilities aimed at it need no line of sight. |
| `blocks_sight` | no | | Blocks every viewer's lines, friend or foe (wins over `never_blocks_sight`). |
| `never_blocks_sight` | no | | Blocks no one's lines. |
| [Towering] | yes | `ignores_line_of_sight`, `always_visible` | Sees and is seen over everything; still blocks its foes. [Titan] grants it. |
| [Artillery] | yes | `ignores_line_of_sight` | Fires blind; others still need line of sight to hit it. |

---

## 4. Tag queries

Rules select things with a **tag query**, the same structure everywhere:

| Field | Matches when the subject's effective tags… |
|-------|--------------------------------------------|
| `all` | contain **every** listed tag |
| `any` | contain **at least one** listed tag (ignored if empty) |
| `none` | contain **none** of the listed tags |

All non-empty fields must match. An empty query matches everything.

Examples:
- `{all: [infantry], none: [undead]}`: living infantry.
- `{any: [fire, lightning]}`: abilities dealing fire or lightning damage.
- `{all: [magic, negative]}`: magical debuffs (for a dispel).

A tag query is one kind of **condition**: conditions can apply it to the attacker, the target, the
ability, an effect or the terrain under a unit ([conditions-and-events.md](conditions-and-events.md) §2).

---

## 5. Rules for data authors

- Prefer a tag over a unit-type check. "Bonus vs [Dragon]" works for every future dragon.
  The one exception: an **objective** may name an exact unit type as content identity ("Destroy an enemy
  Katafractes", [objectives-and-victory.md](objectives-and-victory.md) §3.3). Rules (bonuses, targeting, movement)
  never do.
- Use `grants` for families: faction tags grant shared faction tags, specific creature tags grant their
  type and race.
- Don't encode numbers in tags (`armor_3`). Numbers belong in stats ([units-and-stats.md](units-and-stats.md)).
- Ability tags describe *what the ability is* ([Fire], [Ranged]); unit tags describe *what the unit is*. A
  fire-breathing unit's attack is tagged [Fire]; the unit itself isn't.

---

## 6. Open questions

- Should objective sites carry tags (e.g. a [Relic] site only [Human] units can capture)?

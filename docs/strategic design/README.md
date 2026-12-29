# Strategic design docs

Game-design specifications for Metawars' strategic layer: the adventure map, territory, economy, empire
management and heroes. One file per feature. Start with [strategic-overview.md](strategic-overview.md).
The tactical battles are in [combat design](<../combat design/README.md>).

### Foundations

| Doc | Feature | Status |
|-----|---------|--------|
| [strategic-overview.md](strategic-overview.md) | Pillars, glossary, match flow, scale targets, doc map | Draft |
| [adventure-map.md](adventure-map.md) | Regions, territories, tiles, terrain and movement costs, crossings, nodes and objects on tiles | Draft |
| [world-map-view.md](world-map-view.md) | How the map looks: scale of objects, camera, the two looks, terrain relief and decoration, tapping | Implemented |
| [map-turns-and-orders.md](map-turns-and-orders.md) | The day, simultaneous turns, clashes and rewinding, movement, contact (implemented); battles, deadlines | Draft |

### Territory and armies

| Doc | Feature | Status |
|-----|---------|--------|
| control-nodes-and-cities.md | Node tiers, ownership, capture and conversion, friendly territory, node income | Planned |
| sieges.md | Assault at a disadvantage or 1–3 days of siege weapons; garrisons, alerts, relief, supply cut | Planned |
| fog-of-war.md | Map knowledge vs vision, exploration, region reveal at 50 % of nodes, per-player server views | Planned |
| [armies.md](armies.md) | A hero's stacks, mercenary camps (implemented); merge and split, garrisons, battle entry and exit (Planned) | Draft |
| manpower-and-reinforcement.md | Recruitment, recruited size (cadres), full refill, losing a whole army | Planned |

### Empire management

| Doc | Feature | Status |
|-----|---------|--------|
| [resources-and-economy.md](resources-and-economy.md) | Gold, Metals, Materials, Food, Manpower: base values, the market (implemented); sinks, upkeep, faction resources (Planned) | Draft |
| buildings.md | City and node build options, dwellings and growth, unit upgrade gating, unique buildings | Planned |
| laws-and-edicts.md | Law slots, exclusive laws, swap cooldown, edicts | Planned |

### Heroes

| Doc | Feature | Status |
|-----|---------|--------|
| [heroes.md](heroes.md) | The hero file, movement points, map stats, experience and levels, the start of a match (implemented); slots, hiring, defeat, equipment (Planned) | Draft |
| [hero-talents.md](hero-talents.md) | Skills, perks, level-up offers (implemented); battle talents, faction trees, law-weighted odds (Planned) | Draft |
| [items-and-map-sites.md](items-and-map-sites.md) | Resource sites and claiming them, buildings, pickups, guard data (claiming without an army and vision not yet); dwellings, artifacts (Planned) | Draft |

### World and match

| Doc | Feature | Status |
|-----|---------|--------|
| [neutrals.md](neutrals.md) | Neutral guards: unit power, how strength becomes an army (implemented); their battles, auto-resolve (Planned) | Draft |
| diplomacy.md | Diplomatic states, treaties, allied battles, shared vision | Planned |
| victory-and-match-setup.md | Victory conditions, elimination, match settings and deadlines | Planned |
| battle-integration.md | Map contact or assault → battle scenario; battle results → map | Planned |
| [strategic-map-generation.md](strategic-map-generation.md) | Templates, generation steps, themes and content, fairness, the map file, preview | Implemented |

Faction-specific content (faction resources, build trees, faction laws, hero classes) is in
[docs/factions/](../factions/).

## Conventions

The same as the combat docs ([combat design README](<../combat design/README.md>)): design docs describe rules
and intent, `CLAUDE.md` describes code; status markers **Planned** (not written yet), **Draft**, **Agreed**,
**Implemented**; **Proposed** decisions are listed in each doc's *Open questions* until confirmed; every rule has
one owning doc and the others link to it. Links to planned docs resolve once those docs are written.

ASCII legend for map examples: `^` impassable, `=` road, `N` node footprint, `e` node entrance, `$` object,
`v` visit tile, `g` guard, `x` crossing, capital letters = territory tiles, `H1`… = heroes / armies.

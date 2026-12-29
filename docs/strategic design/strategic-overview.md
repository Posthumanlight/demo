# Strategic overview

**Status:** Draft. Items marked **Proposed** are defaults chosen while writing; each is listed under
*Open questions* in the doc that owns it.

This is the entry point to the strategic layer: the adventure map, territory, economy, empire management and
heroes. It describes how a match flows from start to finish and which document owns which rule. The tactical
battles are specified separately in [combat design](<../combat design/combat-overview.md>).

---

## 1. The strategic docs

| Doc | Owns | Status |
|-----|------|--------|
| [adventure-map.md](adventure-map.md) | Regions, territories, tiles, terrain and movement costs, crossings, object placement | Draft |
| [world-map-view.md](world-map-view.md) | How the map looks and is tapped: scale, camera, the two looks, relief, decoration | Implemented |
| [map-turns-and-orders.md](map-turns-and-orders.md) | The day: simultaneous turns, clashes and rewinding, turns one after another, movement, contact, battles, day end | Draft |
| control-nodes-and-cities.md | Node tiers, ownership, capture and conversion, friendly territory, node income | Planned |
| sieges.md | Assaults at a disadvantage, siege-weapon days, garrisons, alerts, relief | Planned |
| fog-of-war.md | Map knowledge vs vision, exploration, region reveal by capture, per-player server views | Planned |
| [armies.md](armies.md) | A hero's stacks, mercenary camps (implemented); merge and split, garrisons, battle entry and exit (Planned) | Draft |
| manpower-and-reinforcement.md | Recruitment cost, recruited size (cadres), refill, losing a whole army | Planned |
| [resources-and-economy.md](resources-and-economy.md) | Resources, base values, the market (implemented); sources and sinks, upkeep, faction resources (Planned) | Draft |
| buildings.md | City and node build options, dwellings and growth, upgrade gating, unique buildings | Planned |
| laws-and-edicts.md | Law slots, exclusive laws, swap cooldown, edicts | Planned |
| [heroes.md](heroes.md) | The hero file, movement points, map stats, experience and levels, the start of a match (implemented); slots (1/2/3), hiring, defeat, equipment (Planned) | Draft |
| [hero-talents.md](hero-talents.md) | Skills, perks, level-up offers (implemented); battle talents, faction trees, law-weighted odds (Planned) | Draft |
| [items-and-map-sites.md](items-and-map-sites.md) | Resource sites and claiming them, buildings, pickups, guard data (claiming without an army and vision not yet); dwellings, artifacts (Planned) | Draft |
| [neutrals.md](neutrals.md) | Neutral guards, their armies and battles, auto-resolve | Draft |
| diplomacy.md | Diplomatic states, treaties, allied battles, shared vision | Planned |
| victory-and-match-setup.md | Victory conditions, elimination, match settings | Planned |
| battle-integration.md | Map contact → battle scenario; battle results → map | Planned |
| [strategic-map-generation.md](strategic-map-generation.md) | Templates, generation steps, themes and content, fairness, the map file, preview | Implemented |

Faction-specific content (faction resources, build trees, faction laws, hero classes) lives in
[docs/factions/](../factions/), one file per faction. The strategic docs hold only the generic rules.

---

## 2. Design pillars

1. **Territory is the empire.** Power comes from holding territories: every territory has one node (a control
   node or a city) and its land follows that node. The resource sites in it are claimed one by one, by an army or, if you
   own the node, with gold and manpower ([items-and-map-sites.md](items-and-map-sites.md) §3). The map is read as a
   network of territories, not as a sea of tiles.
2. **Few heroes, each one matters.** A player starts with one hero and can never have more than three. Only
   heroes lead armies. Every hero decision (where it goes, what it learns) is significant.
3. **Losses heal, ground does not.** Units refill their losses from Manpower while in friendly territory
   ([manpower-and-reinforcement.md](manpower-and-reinforcement.md)), so a lost battle hurts through lost time,
   lost Manpower and lost ground rather than through permanently gutted armies. Holding territory is what wins.
4. **Two pillars of empire management.** *Buildings* are local and physical: what a city or node produces and
   recruits. *Laws* are empire-wide policy chosen into limited slots. The two never gate the same thing.
5. **Simultaneous until players meet, deterministic, authoritative.** Heroes act at once. All players play the same day at the
   same time, each on an own copy of the morning; the server then brings the turns together. When two players get in each
   other's way, only their days are played again and turns go one after another until everybody votes otherwise. The order in
   which players finish never matters (see CLAUDE.md, *Determinism*).
6. **Playable in a few minutes a day, on a phone.** A day's orders for one player should take minutes to give,
   with touch only. Anything that needs long sessions belongs in battles, which are themselves split into
   short activations.

---

## 3. Glossary

| Term | Meaning |
|------|---------|
| **Match** | One strategic game: a map, 2+ players, played day by day until victory. |
| **Day** | One strategic turn of every player, played at the same time or one after another ([map-turns-and-orders.md](map-turns-and-orders.md)). 7 days make a **week**. |
| **Clash** | Two players' actions of the same simultaneous day exclude each other: both used the same thing, or their armies met. Both days are rewound ([map-turns-and-orders.md](map-turns-and-orders.md) §2). |
| **Tile** | One square of the adventure map. Armies stand and move on tiles. |
| **Region** | A data-defined area of the map (like a zone in a HoMM3 template): a group of territories with a shared theme, richness and guard strength. |
| **Territory** | A connected patch of tiles around one node. Every passable tile belongs to exactly one territory. Owning the node owns the territory; its resource sites are claimed separately. |
| **Node** | The centre of a territory. Two tiers: **control node** (small, 2–3 building choices) and **city** (major, full build tree, recruitment). |
| **Territory graph** | Territories linked where an army can walk from one to the other. Dense inside a region; between regions only through 1–2 **crossings**. |
| **Crossing** | A narrow, usually guarded passage linking two territories of different regions (a pass, bridge, gate). |
| **Object** | Anything else placed on tiles: resource sites, buildings, pickups, artifacts, neutral guards ([items-and-map-sites.md](items-and-map-sites.md)). |
| **Army** | A hero and the unit stacks it leads. The only thing that moves on the map. |
| **Garrison** | Stacks stationed in a node without a hero. They defend it but never move on the map. |
| **Hero** | A player's character: leads an army, levels up, learns talents, is the army's **commander** in battle ([commanders-in-battle.md](<../combat design/commanders-in-battle.md>)). |
| **Stack** | A unit type and a creature count, as in battle ([units-and-stats.md](<../combat design/units-and-stats.md>)). |
| **Recruited size (cadre)** | The most creatures a stack may hold: what its owner actually recruited into it. Losses below it refill from Manpower. |
| **Contact** | An army enters a territory where a hostile army stands, or walks next to a neutral guard; it starts a battle. |
| **Siege** | Taking a hostile node: assault at a disadvantage, or spend 1–3 days building siege weapons first ([sieges.md](sieges.md)). |
| **Law / edict** | Empire policy. A law occupies a slot until swapped; an edict is temporary ([laws-and-edicts.md](laws-and-edicts.md)). |
| **Map knowledge / vision** | Knowledge: permanent awareness of terrain, nodes and objects. Vision: live sight of armies. Fog of war treats them separately ([fog-of-war.md](fog-of-war.md)). |

---

## 4. Match flow

```
Match setup (victory-and-match-setup.md)
  ├─ map: a hand-made map or one generated from a region template (strategic-map-generation.md)
  ├─ each player: a faction, a starting city, one hero with a starting army, starting resources
  └─ fog: each player knows its starting region (fog-of-war.md)
Day N (map-turns-and-orders.md)
  ├─ Turns: every player recruits, builds, sets laws and moves heroes, all with effect at once; unseen by the others
  │    ├─ visits: pickups, sites, cities
  │    └─ battles: contact or assault starts one; vs neutrals it may be auto-resolved
  ├─ Together: the finished turns are applied; players who clashed play the day again, one after another
  └─ Day end: income, upkeep, refill, weekly growth, movement points, fog update, notifications
Victory (victory-and-match-setup.md)
```

---

## 5. Scale targets (Proposed)

| | Target | Why |
|---|---|---|
| Players | 2–8, any mix of humans and AI, in free-for-all or teams | Battles already support N sides and alliances. |
| Heroes per player | 1 at start, at most 3 ([heroes.md](heroes.md)) | Pillar 2. |
| Match length | 60–120 days on a standard map | HoMM-like pace with daily turns. |
| Turn durations | **Chosen at match setup** ([victory-and-match-setup.md](victory-and-match-setup.md)): map turn 1 minute – unlimited, battle turn 20 seconds – unlimited; the day resolves **as soon as every player is Ready** | The group picks its own pace: a live session with short deadlines, or a slow async match. |
| Orders per day | A few minutes of input per player | Pillar 6. |

Every day still waits for its slowest player and its slowest battle, up to the deadline the match chose.
[map-turns-and-orders.md](map-turns-and-orders.md) §6 says what happens when a deadline passes.

---

## 6. Relation to the battle layer

- A hero is its army's **commander** in battle; its talents and items give the commander's passives, skills and
  army bonuses ([commanders-in-battle.md](<../combat design/commanders-in-battle.md>)). A garrison fights without
  a commander.
- An army's stacks become the battle's units with their current counts. Every army in a battle is one **side**;
  diplomatic relations decide the alliances.
- The battle's results (surviving counts, retreat, winner) come back to the map, where these docs decide what
  follows: losses, refill, experience, captures. The seam is [battle-integration.md](battle-integration.md).

---

## 7. Determinism and the server

- Players act at the same time, so they never share a random generator: each has an own one per day, seeded from the match's
  seed, the day and the player ([map-turns-and-orders.md](map-turns-and-orders.md) §5). Battle seeds come from it.
- Every gameplay value is an integer; every collection is iterated in stable-id order.
- The server holds the only true state. Each player receives only what its fog allows
  ([fog-of-war.md](fog-of-war.md)): a client must never receive hidden armies or other players' unfinished turns.
- A match is reproducible from the initial state, the seed, the log of all accepted orders, and every battle's
  order log.

---

## 8. Open questions

- Player count and teams (§5): 2–8 with teams? Are teams fixed at match setup, or only formed through
  diplomacy?
- Match length target (§5): is 60–120 days right for a standard map?
- Should a day resolve early once every player is Ready (§5)? (Proposed: yes.)
(Settled in milestone 20: a week has 7 days, as in HoMM.)

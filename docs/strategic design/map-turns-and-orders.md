# Map turns and orders

**Status:** Draft. §1–§4 are implemented for several players on one device (M19, `sim/adventure/`), except claims without an army
and the day-end steps other than income, movement points and the new week. Battles (§5), deadlines (§6) and fog (§7) are not. Items marked
**Proposed** are listed under *Open questions*.

The strategic layer is played in **days**. Heroes act at once, on the player's own view of the map, and all players play the
same day at the same time as long as they don't get in each other's way. This doc owns the day's structure, how the turns of
several players come together, movement, contact, and when battles happen. What each order *does* (build, recruit, siege…) is
owned by the doc it links to.

---

## 1. The day

```
Day N
 1. Turns      every player acts: heroes walk, visit and fight, buildings are ordered, …; then End turn
                 simultaneous:       all players at the same time, each on an own copy of the morning (§2)
                 one after another:  player 1, then player 2, …, each on the true map (§3)
 2. Together   the finished turns are compared and applied; a clash rewinds the players in it (§2.2)
 3. Day end    income → upkeep → refill → (new week: growth, camps) → movement points → expiries → notifications
Day N+1        every player first sees what the others did (§7)
```

- **Everything happens at once.** An order takes effect the moment it is given: the hero walks, the pile is gone, the gold can
  be spent. There is no list of planned orders.
- The day ends as soon as every player has ended the turn; the deadline (§6) only caps the wait.
- The day-end order is fixed: income first, so refill and upkeep pay from the new stockpile. Each step is owned by its doc
  ([resources-and-economy.md](resources-and-economy.md), [manpower-and-reinforcement.md](manpower-and-reinforcement.md),
  [buildings.md](buildings.md), [laws-and-edicts.md](laws-and-edicts.md)). Today: income of claimed sites
  ([items-and-map-sites.md](items-and-map-sites.md) §3), every hero's movement points, then the new week.
- **A week has 7 days.** A new one starts on days 8, 15, 22, …; mercenary camps then have a new offer ([armies.md](armies.md) §2).

---

## 2. Simultaneous turns

A match starts with simultaneous turns. All players play the day from the same morning. Nobody sees what the others do until
all have ended the turn.

### 2.1 Bringing the turns together

When the last player ends the turn, every pair of players is checked for a **clash** (§2.3).

- **No clash:** all turns are applied to the true map. It makes no difference which one goes first, and every day comes out exactly
  as its player saw it. The day ends.
- **A clash:** §2.2.

The result never depends on who finished first or clicked first.

### 2.2 A clash ends simultaneous turns

1. The turns of **all players involved in any clash** are dropped: their day never happened.
2. The turns of everybody else are applied and stay.
3. From now on turns go **one after another** (§3). The clashed players play the same day again, in player order, now on the
   true map: they see what the others did, and what the clashed player before them does this time.
4. Then the day ends as usual.

### 2.3 What a clash is

Two players clash when

- both used the same thing: took the same pickup, claimed the same site, hired at the same camp or beat the same guard, or
- their armies met: a hero of one **entered** a territory in which a hero of the other stood, walked or arrived that day. Where
  a hero stood in the morning counts too; or
- in any other way it would matter whose turn came first.

The third point is for two heroes who already share a territory in the morning, for example after a meeting. Staying there is
no clash by itself. It is one if both stop on the same tile, if one's way leads over the tile where the other stops, or if one
visits its own mine while the other claims it.

**Why whole territories:** two hostile armies in the same territory fight (§4.3). There is no common clock within a
simultaneous day, so nobody can say whether they were there at the same time. A fight between players therefore only ever
happens while turns go one after another.

---

## 3. One after another

- Players play in player order: 1, 2, 3, … Each sees the true map, with everything the players before did.
- The order is the same every day. Rotating it would give somebody two turns in a row.
- **Back to simultaneous turns:** any player may vote for them, and take the vote back. When **every** player's vote stands, the
  next day is simultaneous and all votes are cleared.

---

## 4. Movement

### 4.1 Movement points and steps

A hero has a daily budget of **movement points** (MP, [heroes.md](heroes.md) §3). Every step of its path, one tile to the next,
costs MP ([adventure-map.md](adventure-map.md) §6); a path may not cost more than the hero has left. Movement points that are
not used are lost at day end.

A move order carries the **full path**. The rules check it step by step instead of searching for a way again, as in battle.
Targets are tiles, never moving heroes: there is no "follow" order. **Proposed.**

### 4.2 A step

In this order:

1. The hero enters the tile and pays for it.
2. **Contact** (§4.3): a hero in contact stops. If it beats a guard, the way is clear: it keeps its remaining movement points and can
   walk on with another order. If another player's army still stands there, the rest of its movement is lost for the day.
3. **Visit** (§4.4).

### 4.3 Contact

**Two armies of different players are in contact when one enters the territory in which the other stands**
([adventure-map.md](adventure-map.md) §4), wherever they are in it. **Contact with a neutral guard is only on the same or
directly neighbouring tiles** (8 neighbours). Contact starts a battle (§5).

- **An army defends the whole territory it stands in.** A hostile army can't walk past it; it can only take another way through
  the territory graph.
- **Neutral guards** are stationary and only guard their surroundings: walking next to one is a fight, crossing the rest of the
  territory is not. To pass a guarded crossing, an army must beat its guard. A hero may beat several guards in a day, as far as its
  movement goes; once battles are connected, its losses will set the limit.
- **Moving inside a territory** that a hostile army already shares (e.g. after a battle nobody won) is no new contact.
- The tile of a hostile army can't be entered.
- Own heroes never make contact. They may walk through each other's tiles but never stop on the same one. A hero that contact
  would stop on an own hero's tile stops on the last free tile before it.

### 4.4 Visits

- A hero that enters an object's visit tile visits it in that step: it takes a pickup, claims a site
  ([items-and-map-sites.md](items-and-map-sites.md)). A site can also be claimed without an army, by an order.
- **Windows** (city, market, chest, …) open only where the walk ends. Passing a market's door is not a visit, and a chest one walks
  over stays closed. **Proposed.**
- **What a window offers is an order of its own** (trade, hire, take, learn), given while the hero stands there. It needs no movement
  points. Nothing waits for an answer: a day can end with a chest unopened or a talent not chosen.
- Contact comes before the visit: a hero that meets a guard on a visit tile fights first and visits after it has won.

### 4.5 Far targets

A player may point at a place that takes several days. The hero walks today's part. The rest is only a reminder on the
player's screen, offered again after a won fight and the next day; it is no order, so it never moves a hero by itself.

---

## 5. Battles

- Contact starts a battle at once, in the middle of the turn. The turn goes on when it is over.
- The battle is built from the map situation ([battle-integration.md](battle-integration.md)): the battle map from the tile's
  terrain, a side per army, the hero as commander, the stacks as units.
- **Auto-resolve vs neutrals.** A battle against a neutral guard may be auto-resolved: the sim plays both sides with the AI, from
  the battle's seed. Battles between players are always played.
- **Today** battles are not connected to the map. A guard is always beaten; two heroes of different players only stop.
- **Randomness:** two players act at the same time, so they can't share one random generator. Each player gets an own one per
  day, seeded from the match's seed, the day and the player. The same actions on a rewound day then give the same results.
  **Proposed**; not needed before battles.
- **Offers don't use that generator.** What a camp has in a week ([armies.md](armies.md) §2) and which talents a hero may choose
  ([hero-talents.md](hero-talents.md) §2) is worked out from the match's seed and what it is about, always with the same result: in
  every player's copy of the day and after a rewind. Every match has its own seed; guards follow the map's.

---

## 6. Keeping days moving

| Problem | Measure |
|---------|---------|
| A player never ends the turn | At the deadline the turn ends as it is. After **3** missed days in a row the AI plays that player until they return. **Proposed.** |
| A player never takes a battle activation | Each activation has its own deadline; when it passes, the AI takes that activation. **Proposed.** |
| A player sits on a battle vs neutrals | The deadline auto-resolves it (§5). **Proposed.** |
| Everyone is fast | The day ends as soon as all have ended the turn (§1). |
| Turns go one after another for long | The vote (§3). |

Deadlines are two match settings chosen at setup ([victory-and-match-setup.md](victory-and-match-setup.md)):

| Setting | Range |
|---------|-------|
| **Map turn duration** (one player's turn) | 1 minute to unlimited |
| **Battle turn duration** (one activation) | 20 seconds to unlimited |

With an unlimited duration the deadline measures above don't apply to that part of the game: the match simply waits for its
players.

---

## 7. What players see

- During its turn a player sees its own actions at once, and the others as they were in the morning (simultaneous) or as they
  are now (one after another), filtered by its fog ([fog-of-war.md](fog-of-war.md)).
- At the start of its next turn it is shown **what the others did since**, as animation, as far as its fog allows.
- Other players' unfinished turns are never sent to anybody. After a clash the players in it learn with whom they clashed and
  over what; nobody else learns more than that turns now go one after another.
- Battle results reach other players only as far as their fog shows the battle site.

---

## 8. Worked example

Three players, simultaneous turns, day 1. The mine lies in territory **B**, between players 1 and 2; player 3 lives far away.

```
          A (home of 1) | B: mine | C (home of 2) | D (home of 3)
player 1  walks into B and claims the mine
player 2  walks into B and claims the mine
player 3  takes a pile of gold in D
```

All three end their turns. Players 1 and 2 used the same mine: a clash. Their days are dropped, player 3's stays, the pile is
gone. Turns now go one after another. It is still day 1:

1. Player 1 plays the day again, claims the mine and ends the turn. This time it is final.
2. Player 2 sees player 1's hero at the mine. Entering B means contact now.
3. Player 3 has already played this day. The day ends, player 1 gets the mine's income.

On day 2 player 1 plays first, then 2, then 3, until all three have voted for simultaneous turns.

---

## 9. Data and code shape

- `sim/adventure/match/` (`RefCounted`, no Nodes): `AdventureState` is what is true on the map, `AdventureMatch` whose turn it is.
  `AdventureEngine.submit(match, order)` is the only way in. A player's turn runs on a copy of the state, with a log of its
  orders; applying a turn to the true map means running its log there.
- Orders and events serialize with `to_dict()`/`from_dict()` through a codec, like battle orders and events; every type is
  registered there.
- Replays: the initial state and the log of all accepted orders, *End turn* and votes included, and each battle's order log.

---

## 10. Open questions

(Settled in milestone 19: heroes act at once; turns are simultaneous until players clash; a clash rewinds the players in it and
nobody else; turns stay one after another until all vote otherwise. In milestone 20: a week has 7 days. Settled before: hostile armies fight in the same territory,
neutral guards on neighbouring tiles.)

- **Battles in a rewound day.** Rewinding also throws away the battles fought that day, and the player knows how they end. Keep
  their results, or fight them again? To be decided before battles are connected to the map.
- A player can end simultaneous turns, and rewind a neighbour who did nothing wrong, by walking into its territory. Is the
  warning on the route enough?
- How players vote on a server: a button any time, or a question at the end of the day?
- Windows open only where the walk ends (§4.4)? (Proposed: yes.)
- No "follow army" orders (§4.1)? (Proposed: none in v1.)
- One random generator per player and day (§5)? (Proposed: yes.)
- What happens when a deadline passes: AI takeover after 3 missed days, AI plays a missed activation (§6)? (The two durations
  themselves are settled: map turn 1 min – unlimited, battle turn 20 s – unlimited.)
- Deadline auto-resolve of battles vs neutrals (§6): one absent player can't freeze the match. Keep it?

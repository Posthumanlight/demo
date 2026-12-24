# Match screen

**Status:** Draft; built in milestone 19. The screen on which a match on the adventure map is played: controls, HUD, windows and
the change between players on one device. Presentation only: rules are in
[map-turns-and-orders.md](<../strategic design/map-turns-and-orders.md>), the look of the map in
[world-map-view.md](<../strategic design/world-map-view.md>).

---

## 1. Getting there

*Play* in the map preview starts a match on the map on screen. It is disabled for a map without start positions. Nothing is saved
yet: *Leave match* asks first.

---

## 2. Controls

| Tap on | What happens |
|---|---|
| An own hero | It is selected. If it stands at a city, market, …, that window opens again when the hero is tapped once more |
| A place, object or guard | The route of the selected hero appears, with a tip: "Gold mine · 2 days · Tap again to go" |
| The same target again, or *Move* | The hero walks today's part |
| A place nobody can reach | A tip says so |

- **The route** shows today's part, the later days, and where a fight or another player's army stops the hero, each in its own
  colour. A warning in the tip says when the next step ends simultaneous turns.
- What is left of a route is offered again the next day; *Move* continues.
- Tapping an object means its entrance. What you see is what you tap ([world-map-view.md](<../strategic design/world-map-view.md>) §5).
- While something moves, news is shown or a window is open, taps on the map and the turn buttons do nothing.
- Camera, zoom and the strategic view work as in the map preview.

---

## 3. HUD

```
+----------------------------------------------------+
| Gold 500 Metals 5 Mater. 5 Food 20 Men 10  P1 Day 3|
|[H1]                                      [Minimap ]|
|[+ ]               M A P                  [Kingdom ]|
|[+ ]                                      [Menu    ]|
|                                          [Vote    ]|
|+------------------------------------+ +-----------+|
|| Aurelia  Lv 1   Move 42/60  [Move] | | END TURN  ||
|| [ ][ ][ ][ ][ ][ ][ ]              | |           ||
|+------------------------------------+ +-----------+|
+----------------------------------------------------+
```

- It fits a canvas of 820×460 units (the largest UI on a phone) without overlapping or scrolling. Buttons are at least 52 units
  high. The space between the parts belongs to the map.
- **Placeholders:** the minimap, *Kingdom*, the hero's level, the seven army slots, the second and third hero slot.
- **Vote** appears only while turns go one after another. It shows how many players have voted.
- **Menu** holds the display options ([display-options.md](display-options.md)) and *Leave match*.

---

## 4. Windows

What a hero finds at the end of its walk opens a window over the dimmed map; *Close* or Esc closes it. Every window is one data
file (title, text, optional scene). Without a scene it is a placeholder. A real city or market screen replaces the placeholder by
naming its scene.

---

## 5. Several players on one device

1. A curtain hides the map: "Player 2". Tapping it starts the turn.
2. The player sees the map as it was at its last look, and then what the others did since. A tap skips that.
3. The player's turn, until *End turn*.

After a clash the curtain says who clashed over what, that the day starts again for these players, and that turns now go one after
another.

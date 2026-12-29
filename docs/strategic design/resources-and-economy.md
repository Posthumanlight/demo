# Resources and economy

**Status:** Draft. The resources (§1), their base values (§2) and the market (§3) are implemented (M20). Everything else (§4) is
**Planned**.

---

## 1. Resources

Gold, metals, materials, food and manpower. A player's stock belongs to the player, not to a hero or a place. It can never be
negative: what can't be paid can't be ordered.

Sources today: resource piles, chests and the income of claimed sites ([items-and-map-sites.md](items-and-map-sites.md)). Gold is
spent on mercenaries ([armies.md](armies.md) §2).

---

## 2. Base values

What one unit of a resource is worth in gold. The numbers follow from the resource piles, which are all worth the same.

| Resource | Base value | Traded at the market |
|---|---|---|
| Gold | 1 | yes |
| Metals | 100 | yes |
| Materials | 100 | yes |
| Food | 25 | yes |
| Manpower | 50 | **no** |

Manpower is not for sale: it is meant to be the limit on refilling losses.

---

## 3. The market

A hero that stands at a market exchanges any traded resource for any other one.

- The player gets **50 %** of the value of what it gives. Talents raise that share ([hero-talents.md](hero-talents.md) §4).
- Trades are made in whole **lots**. A lot is the smallest exchange that gives at least one unit, rounded in the market's favour:

| Give → get | A lot | Give → get | A lot |
|---|---|---|---|
| gold → metals | 200 for 1 | metals → gold | 1 for 50 |
| gold → food | 50 for 1 | food → gold | 1 for 12 |
| metals → materials | 2 for 1 | metals → food | 1 for 2 |
| food → metals | 8 for 1 | | |

- No chain of trades ever makes a profit.
- There is no limit per day and no stock. Two players can trade at the same market on the same day without a clash.
- The share is part of the market's data, so other markets can be better or worse.

---

## 4. Planned

Upkeep, faction resources, prices that react to trade, what metals, materials and food are spent on
([buildings.md](buildings.md)).

---

## 5. Open questions

- Should several markets give better rates, as in HoMM3? Markets have no owner today.

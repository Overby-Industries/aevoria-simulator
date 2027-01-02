# Difficulty tiers

What picking a tier does in the game today. The design is
`docs/difficulty-architecture.md`, except that Tier 0 begins after the collapse
([FOUNDING.md](FOUNDING.md)).

**New Game** on the Commonwealth's Level Select opens the picker
(`godot/scripts/tier_picker.gd`). The tier sets what the game starts with
(`godot/scripts/difficulty_tier.gd`):

| Tier | Stations | Biological | Silicon-based | Supplies for | O2, H2O, PGM | Ships per service |
|---|---|---|---|---|---|---|
| 0: The Awakening | 1 | 6 | 14 | nothing banked | 0 each | 0 |
| 1: The Bootstrapper | 1 | 10 | 20 | 5 days | 15 each | 1 |
| 2: The Expansion | 3 | 30 | 60 | 7 days | 30 each | 2 |
| 3: The Siege | 5 | 60 | 120 | 5 days | 50 each | 4 |
| 4: The Civilization | 8 | 112 | 224 | 10 days | 100 each | 6 |

Supplies are food, water and Steel. The services are shelter, power,
sanitation, healthcare and communications.

The design gives no numbers, so these are game balance. To change them, edit
`TIERS` at the top of `difficulty_tier.gd`. No rebuild is needed.

A higher tier is harder for one reason so far: more people need more food,
water and Steel every day. Tier 4 uses 16 times the Steel that Tier 0 does.

## Goals

Every tier has a level of its own for its threats and victory condition:

| Tier | Level | What it plays |
|---|---|---|
| 0 | Day One | A world after the war, six places to keep going, a vote on the Code, and a council that has to end ([FOUNDING.md](FOUNDING.md)) |
| 1 | The Fine Print | Debt, a captured supplier and a probe ([BORROWING.md](BORROWING.md)) |
| 2 | Only Housekeeping | A hidden attack on the constitution and on the silicon-based citizens' vote ([AMENDMENTS.md](AMENDMENTS.md)) |
| 3 | Until It's Over | Attacks on three stations, a planted rumor, somebody in office helping the Combine, and a motion for emergency powers ([CAPTURE_TRIBUNAL.md](CAPTURE_TRIBUNAL.md)) |
| 4 | The Quiet Years | 48 years of wear, a hidden owner behind three license holders, and a newcomer like nobody before ([GOVERNANCE_HEALTH.md](GOVERNANCE_HEALTH.md)) |

The picker names it, and Level Select marks its card. Any Commonwealth game
can play them, and finishing them unlocks nothing.

Every tier also shares the fourteen steady days in
[VCI_TRACKING.md](VCI_TRACKING.md).

To change a tier's goal, add its level to `level_catalog.gd` and put the
level's id in that tier's `goal` in `TIERS`.

## Modifiers

Three of the design's seven modifiers can be switched on in the picker:

| Modifier | What it does |
|---|---|
| Resource Scarcity | Halves every starting resource |
| Legacy Systems | Half the starting ships of each kind (rounded up) start broken. The Repair Bay fixes them for 5 Steel each |
| Blind Governance | The compliance panel doesn't show Capture Risk, so you have to spot a capture attempt from the record |

The first two do nothing at Tier 0, so the picker greys them out there.

## What happens to a saved game

- Starting a new game replaces the Commonwealth's save, and the picker asks
  first. The old save is kept beside the new one, ending in `.bak`. Only the
  last one is kept.
- Ship designs, the other factions' games and stations, and the day count
  carry on.
- Tier 0 is the start every game had before tiers, so older saves are Tier 0.

## Not built yet

Tier 2's independence from Earth's supply chains, the limits on which parts of
the Code are available, and the other four modifiers: Hostile Start, Internal Dissent,
Accelerated Threats and First Contact. The design only describes the
Commonwealth's rise, so the Combine and the Flotilla have no tiers.

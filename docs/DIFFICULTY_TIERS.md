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

All seven of the design's modifiers can be switched on in the picker:

| Modifier | What it does |
|---|---|
| Resource Scarcity | Halves every starting resource |
| Legacy Systems | Half the starting ships of each kind (rounded up) start broken. The Repair Bay fixes them for 5 Steel each |
| Blind Governance | The compliance panel doesn't show Capture Risk, so you have to spot a capture attempt from the record |
| Hostile Start | The other factions work against you until trust reaches 65 |
| Internal Dissent | Some of your own citizens side with the Combine |
| Accelerated Threats | Threats come sooner or twice as often |
| First Contact | Somebody from beyond Earth turns up, and nobody knows when |

The first two do nothing at Tier 0, so the picker greys them out there. The
next three act inside the levels and the supply cycles, and a level's card and
its opening text say which of them reach it. First Contact comes to Level
Select by itself.

**Hostile Start.** The design says the factions *begin* hostile, so it can
end: trust in the institutions ([LASTING_RESULTS.md](LASTING_RESULTS.md))
starts at 50, and finishing four levels without asking for a shortcut takes it
past 65. Until then:

- every supply cycle loses 0.5 Steel and 1 PGM, as far as there is any
- in Day One, each place that wants to hear the Code read needs one crew day
  more
- in Until It's Over, nobody sells you filters, so the water runs out two days
  sooner

**Internal Dissent.** The sympathizers are citizens, with one vote each like
everybody else.

- trust starts at 40
- in Fourteen Days, 20 of the same 260 citizens vote with the Freight guild
  instead of their own group. Two hearings used to be enough to win, and now
  the growers and the silicon-based citizens alone aren't

**Accelerated Threats.**

| Level | Without | With |
|---|---|---|
| Until It's Over | The relay is cut every 6 days | Every 3 days |
| The Fine Print | The Combine buys your supplier and sends the probe in quarter 3 | In quarter 2 |
| Crossed Signals | The voices lie from shifts 2, 5 and 9, and a technician comes to talk in shift 6 | From shifts 1, 3 and 5, and in shift 3 |
| The Quiet Years | The hidden owner gains 3 points a term | 6 points |

**First Contact.** The design wants it to test the Code's substrate neutrality.
So a voice answers a survey ship, and nobody can say what it's made of. Part 1
of CUR-N covers "beings known only by what they communicate", and this is one.

It comes after 2 to 6 steps, at random. Every supply cycle and every finished
level is a step. Level Select then opens a window with a question, and two more
follow, 1 to 3 steps apart:

| Question | What the Code says |
|---|---|
| What comes first, when nobody knows what it is? | It's protected from the first moment, as anything it might be (CUR-N.1 §1.3, §1.7) |
| Some are afraid. May somebody look into its mind? | No, and it doesn't have to list what it's able to do. Somebody asks it (§1.4, §1.5) |
| It's getting weaker, and nobody knows what it needs | Finding out is part of the duty, with no conditions (§1.4) |

The Court turns every other answer down and the question stays. After the third,
a relay sends the voice the signal it lives on, for 0.5 PGM each cycle. Trust
goes up by 6 if the Court never had to step in, and down by 4 if it did.

The voice has a name, and the game never says it. It isn't the newcomer of The
Quiet Years, which is one mind in a million bodies.

Every level can still be won with all of them on. The tests in
`godot/tests/test_modifiers.gd` play a winning plan for each level they change,
and every order of work in Until It's Over with all three: 10 of 60 win, and 21
do without. The design only names the modifiers, so what they do here and the
numbers are this game's own.

The list is in `godot/scripts/modifiers.gd`, and the numbers are at the top of
each level's own script. First Contact is in `godot/scripts/first_contact.gd`,
and its window in `first_contact_window.gd`.

## What happens to a saved game

- Starting a new game replaces the Commonwealth's save, and the picker asks
  first. The old save is kept beside the new one, ending in `.bak`. Only the
  last one is kept.
- Ship designs, the other factions' games and stations, and the day count
  carry on.
- Tier 0 is the start every game had before tiers, so older saves are Tier 0.

## Not built yet

Tier 2's independence from Earth's supply chains, and the limits on which parts
of the Code are available. Hostile Start, Internal Dissent and Accelerated
Threats don't reach the other levels yet. The design only describes the
Commonwealth's rise, so the Combine and the Flotilla have no tiers.

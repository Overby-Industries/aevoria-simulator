# Changing the constitution, and Tier 2

How the constitution is changed in the game, as built, and the Tier 2 level
about it. The rules come from `cur/pddc-amendment-and-safeguards.md`, called
the Safeguards here.

## The rules

`core/amendment.hpp` holds the whole mechanic. There is no randomness. Every
change has a type, which depends on what it touches, and the type decides what
it has to go through (`AMENDMENT_TRACKS`):

| Type | Touches | Public for | Classes | Debates | First vote | Referendum | Court review |
|---|---|---|---|---|---|---|---|
| A | entrenched rules, like the ban on emergency powers | 90 days | 3 | 3 | 2/3 of a Convention | 3/4, half must vote | yes |
| B | institutions and how power is checked | 60 days | 3 | 2 | 3/4, half must vote | 3/4, 40% must vote | yes |
| C | how one area is run | 60 days | 0 | 1 | 3/4, half must vote | none | no |
| D | housekeeping | 30 days | 0 | 1 | 2/3, 40% must vote | none | no |

- **A wrong filing:** any citizen may challenge a change's type in the first
  10 days. The Court answers in 21. If the type was wrong, the change starts
  over as the right one. If it was right, no time is lost (§2.2).
- **The review:** on day 30 a Type A or B change is void if it creates an
  emergency power, takes a right away, lowers the bar for later changes or
  gives an outsider control (§1.3, §1.4, §3.4). No vote brings it back.
- **In force:** 14 days after it passes (§6.6).

Shortening the public days, a veto, striking voters off and skipping the
referendum have no row in `AMENDMENT_TABLE`, so asking only adds to the count
of refused requests.

## Where it shows up

**Only Housekeeping** (`godot/scripts/housekeeping_level.gd`, on the
Commonwealth's Level Select) is Tier 2's goal. It plays two of that tier's
threats from `docs/difficulty-architecture.md`: the Constitutional Challenge
and the Silicon Rights Challenge. Seven changes are filed together as Type D.
Two are. One is a fair idea filed wrong, and four are attacks, one of them on
the silicon-based citizens' vote.

Reading a change takes 2 of the 10 days, so there's time for five. Three of
them give another one away, and three reads are enough. Of the 21 ways to pick
five, 9 show the player everything. To win, every wrong filing has to be
challenged, the good one included. It then passes as Type B.

Challenging real housekeeping costs nothing, but the Court turns it down and
says so, and the change goes to the vote like it would have.

The seven changes, the reading time and the vote counts are this level's own
puzzle, in the constants at the top of the script.

The level opens with a four-step tutorial (`godot/scripts/level_tutorial.gd`)
that can be skipped and opened again. To give another level one, set `steps`,
add it to the level's canvas, and show the level's panel on `finished`.

## Choices the Code leaves open

- The Court rules on each of the seven changes by itself. The Code only talks
  about a proposal as a whole.
- A change that the Court refiles starts its public days over.

## Where the documents disagree

- The Constitution (§15.2) passes Types B and C with two thirds of the
  Assembly, and B with 60% in a referendum. The Safeguards (§2.1, Part 6) ask
  for three quarters each time. The game uses the Safeguards, because what
  meets them meets both.
- The Constitution lets the Coordinating Council pass Type D, unless the
  Assembly vetoes it. The Safeguards ask for two thirds of the Assembly, and
  the game uses that.
- `docs/cur-integration-spec.md` asks for 80% and an "eternity clause review"
  for changes that restrict rights. In the Code those are void.

## Not built yet

How a Constitutional Convention is called and chosen (Safeguards Part 5), a
second referendum for Type A after a low turnout, a petition for a referendum
on Type C, and the Compliance Officer's capture screening (§7.1). Tier 2's
other threats and its independence from Earth's supply chains aren't built
either.

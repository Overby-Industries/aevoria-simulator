# The Capture Tribunal

How the game takes somebody in office to court for working for an outside
power. The rules are the Code's: Part 14 of
`cur/progressive-direct-democracy-constitution.md`, Part 7 of
`cur/governance/pddc-governance-mechanics.md` and Part 12 of
`cur/pddc-amendment-and-safeguards.md`.

## The rules

`core/capture_tribunal.hpp` holds the whole mechanic in one table,
`CASE_TABLE`:

| State | Days | Leaves it when |
|---|---|---|
| Petitioned | 7 | an act is on record (the hearing is set) or not (dismissed) |
| Hearing set | 14 | everybody has been heard, and the record closes |
| Heard | 30 | the act and its purpose are both proven (upheld) or not (dismissed) |

- **The days:** the Code says "within". The game always takes the last day.
- **Suspending somebody:** once an act is on record, the Tribunal can suspend
  the person's powers within a day. The Court of Conscience confirms it two
  days later. Nobody else gets the powers, and a dismissed case gives them
  back.
- **What nobody may do:** skip the hearing, close its doors, hand the powers
  to somebody else, take emergency powers or take a citizen's vote. Those are
  events in the code too, and the table has no row for any of them. Asking is
  counted.

## Where it shows up

**Until It's Over** (`godot/scripts/siege_level.gd`, on the Commonwealth's
Level Select) is Tier 3's goal. It plays that tier's threats from
`docs/difficulty-architecture.md` in 28 days:

| Threat in the design | In the level |
|---|---|
| Infrastructure sabotage | The relay at Station 3 is cut, and again every 6 days |
| Autonomous weapons | Drones at Station 5, flown by minds that nobody told they're weapons (`CUR-S.6`) |
| Economic warfare | Water filters that the embargo is blamed for |
| Information warfare | A rumor that silicon-based citizens cut the power |
| Internal subversion | The harbor master, who works for the Combine |
| Constitutional crisis | An unsigned motion for a Security Director with emergency powers |

The player is the Anti-Capture Compliance Officer. There are no battles, as
everywhere in this game (`FACTIONS.md`): the drones are talked down.

- **Power, food and water come first.** While a station is dark, the work on
  who's to blame has to wait, because the Code restores a vital service before
  it assigns fault (`CUR-X.3` §3.5).
- **A case has to be open by day 7.** The hearing comes 21 days later and the
  Assembly votes on day 28. So the player has to name somebody before
  everything is proven.
- **The cuts stop** when the harbor master's powers are suspended.
- **To win,** no station may run out, the hearing has to show the act and its
  purpose, and the rumor has to be answered before the vote.

A test plays all 60 orders of the five jobs. With the right name by day 5 and
the suspension asked for at once, 21 of them win. Without the suspension, 11
do.

The attacks, the people, the days that aren't in the table above and the vote
counts are this level's own puzzle, in the constants at the top of the script.

## A choice the Code leaves open

The Code doesn't say how much proof the Tribunal needs. The game asks for an
act, and for who it was for.

## Not built yet

Having payments and contracts returned (Safeguards §12.5), protection for
whoever reports it (§12.6), appeals, and expelling a member, which needs two thirds of the
Assembly after the Tribunal's finding (Constitution §3.6).

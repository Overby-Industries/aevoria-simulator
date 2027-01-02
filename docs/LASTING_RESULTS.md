# Lasting results

What you decide in a level changes the rest of the game: the daily supplies,
how far people trust the institutions, and other levels. The design asks for
it: in `docs/SIMULATION-ARCHITECTURE-AND-CORE-LOOP.md`, a proposal that passes
changes treasury, mining rules and trust (step 6), and then the world responds
(step 7).

## What lasts

Finishing one of these levels on the Commonwealth's Level Select leaves
something behind, and every supply cycle from then on feels it. One cycle is
one real day.

| Level | What you did | Each cycle |
|---|---|---|
| Day One | The company town said yes | +1 Steel |
| | The old capital said yes | +1 Potable Water |
| Seventy-Two Hours | You proposed a second recycler | +1 Potable Water |
| Twenty-Four Hours | You proposed a service calendar | +0.5 Steel |
| Fourteen Days | The tunnel repair is law | +2 PGM |
| | ... with no cost cap | -1 PGM |
| | ... with nothing to keep the greenhouse's power on | -0.5 Food |
| | ... with no rest cycles for the swarms | -0.5 Steel |
| The Fine Print | You built the refinery | +0.5 Steel |
| Crossed Signals | The radar got a relay of its own | +0.5 PGM |
| First Contact (a modifier, not a level) | A relay sends the voice its signal | -0.5 PGM |

For scale, the smallest station uses 2.4 Food, 2.4 Potable Water and 2.8 Steel
in a cycle.

## Trust

The design wants an "institutional trust metric" (Layer 1, "Legitimacy"). Here
it runs from 0 to 100 and starts at 50.

| What you did | Trust |
|---|---|
| Finished a level without asking for a shortcut | +4 |
| Finished a level after asking for one or more | -2 |
| Took back a promise to change the Code, in Day One | -4 |
| Answered all of First Contact as the Code has it, if the game has it on | +6 |
| ... after the Court turned an answer down | -4 |

It goes for the twelve levels where the Code refuses shortcuts. Asking for one
still costs nothing in its own level, but it's on the public record. In
Graceful Decommissioning, a switch-off that the Code refused counts as one.

Trust changes what people believe:

- **Twenty-Four Hours:** how many believe the false reports at the start. 80 at
  a trust of 50, and 5 fewer for every ten points more. Low trust makes it 85
  at most, because from 94 on nobody can win them all back.
- **Until It's Over:** how long people take to believe the relay log over the
  rumor. Three days, two from a trust of 70, and four under 40.

Two of the modifiers a game can start with use it
([DIFFICULTY_TIERS.md](DIFFICULTY_TIERS.md)): with Internal Dissent it starts
at 40, and with Hostile Start the other factions work against you until it
reaches 65.

It never changes what anybody's vote is worth, or who has one.

## From one level to another

| From | What you did | To | What it does there |
|---|---|---|---|
| Day One | The company town said yes | The Price of a Vote | The Combine has 300 credits for seats, not 350 |
| Forty-Eight Hours | You proposed the tunnel repair | Fourteen Days | The Court got it early, so the debate opens on day 3, not day 7. That's time for a fourth hearing |
| The Fine Print | You signed the second supplier | Until It's Over | Spare filters: the water lasts to day 18, not day 15 |

Each of these only makes the later level easier, and playing it first is as it
always was. The level's card and its opening text say what reaches it.

## The rules

- **The last time counts.** Finishing a level again replaces what it left
  behind. Losing one, or leaving it, changes nothing.
- **No result touches a vote,** who has one or how it's counted.
- **Every level can still be won,** whatever came before it. The tests play
  every order of the steps in Twenty-Four Hours at both ends of trust (6 orders
  win at the worst, 32 at the best, 14 to start with) and every mix of hits and
  misses in The Price of a Vote.
- **Nobody can live off their decisions.** All results together bring in less
  than the smallest station uses, and none brings in Food. Otherwise one good
  week of levels would reach the fourteen steady days by waiting
  (`steady_days.gd`). A test holds the table to that.
- **Proposing is a choice.** In the three council levels, the citizens' review
  used to wait until you had sent the proposal. Now it only waits for the
  council's log, so leaving the proposal out is possible.
- **A loss takes what's there** and never leaves a debt.
- What comes in is banked before the cycle's upkeep is paid.

The documents don't say which decision does what, or how trust is counted. The
choice of results and links, the amounts and the rules above are this game's
own.

## Where it shows up

- **Level Select:** each of these levels' cards says what it left behind, or
  that what you decide there lasts, and what other levels change in it.
- **The cycle panel** shows what the decisions bring each cycle, and trust. The
  Solar System Table shows the supplies too.
- **The System Log** names each result when you finish the level.

## In the code

`godot/scripts/lasting_results.gd` holds the tables: `RESULTS`, `CONDUCT` (the
shortcuts) and `LINKS`. A level has a `results()` that names what the player's
decisions leave behind, and passes it to `LevelContext.finish_current_level()`.
The faction's save keeps the names by level, under `results`, and
`SolarSystemState.process_due_cycles()` adds up what they do.

A level that others reach loads the save when it opens (`_past`) and asks
`LastingResults.reaches()` or `trust()`. Its numbers are constants at the top of
its own script.

Because the save keeps names and not amounts, changing a number in the tables
also changes it for games under way. A save from before this has no `results`
and loads as it did, with a trust of 50. Its finished levels left nothing
behind, and finishing one again does.

To add one: a row in `RESULTS`, and its name in the level's `results()`. To let
it reach another level: a row in `LINKS`, and the number in that level.

## Not built yet

- The Quiet Years and Only Housekeeping don't feel what came before them.
- Trust in the other levels where citizens make up their minds.
- Results for the other levels, and for the Combine and the Flotilla.

# Lasting results

What you decide in a level changes the rest of the game. The design asks for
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

For scale, the smallest station uses 2.4 Food, 2.4 Potable Water and 2.8 Steel
in a cycle.

## The rules

- **The last time counts.** Finishing a level again replaces what it left
  behind. Losing one, or leaving it, changes nothing.
- **No result touches a vote,** who has one or how it's counted.
- **Nobody can live off their decisions.** All results together bring in less
  than the smallest station uses, and none brings in Food. Otherwise one good
  week of levels would reach the fourteen steady days by waiting
  (`steady_days.gd`). A test holds the table to that.
- **Proposing is a choice.** In the two council levels, the citizens' review
  used to wait until you had sent the proposal. Now it only waits for the
  council's log, so leaving the proposal out is possible.
- **A loss takes what's there** and never leaves a debt.
- What comes in is banked before the cycle's upkeep is paid.

The documents don't say which decision does what. The choice of results, the
amounts and the rules above are this game's own.

## Where it shows up

- **Level Select:** each of these levels' cards says what it left behind, or
  that what you decide there lasts.
- **The cycle panel and the Solar System Table** show what all of it adds up to.
- **The System Log** names each result when you finish the level.

## In the code

`godot/scripts/lasting_results.gd` holds the table. A level has a `results()`
that names what the player's decisions leave behind, and passes it to
`LevelContext.finish_current_level()`. The faction's save keeps the names by
level, under `results`, and `SolarSystemState.process_due_cycles()` adds up
what they do.

Because the save keeps names and not amounts, changing a number in the table
also changes it for games under way. A save from before this has no `results`
and loads as it did. Its finished levels left nothing behind, and finishing one
again does.

To add one: a row in `RESULTS`, and its name in the level's `results()`.

## Not built yet

- Results that change another level. Forty-Eight Hours proposes the tunnel
  repair, and Fourteen Days votes on it either way.
- Trust in the institutions, which the design tracks for every citizen.
- Results for the other levels, and for the Combine and the Flotilla.

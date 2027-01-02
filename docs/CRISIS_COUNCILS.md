# Crisis councils

How a crisis council works in the game, as built. The design is
`docs/CRISIS-PROTOCOLS-SPEC.md`: a protocol the citizens approved in advance,
a council with a short list of powers, and an end that comes by itself.

## The rules

`core/crisis_protocol.hpp` holds the whole mechanic. A council moves through
one table, `CRISIS_TABLE`:

| State | What it means | Leaves it when |
|---|---|---|
| Standby | No council exists | a new incident reaches the protocol's trigger |
| Active | The council can take the actions its protocol lists | its hours run out, or it stands down early |
| Expired | The council is gone and the citizens' review is owed | the review is held, or a new incident triggers it |

A council can't extend itself, make a rule, suspend a right, cancel a vote or
hide its record. Those five are events in the code too, and the table has no
row for any of them. Asking is counted, so it shows up in the public log.

The same incident can't trigger a protocol twice, so nobody can restart the
clock by reporting it again.

| Protocol | Triggered by | Hours | Actions |
|---|---|---|---|
| PAP-ISRU-01, mining accident | 1 being hurt or trapped | 48 | rescue drones, reroute power, isolate the zone |
| PAP-ECON-02, resource shortage | 50% short | 72 | ration, prioritize life support |
| PAP-INFO-03, misinformation | 1 verified false report | 24 | report facts, open dashboard, alert citizens |

The hours and actions are the spec's. It says "above threshold" for the
triggers without giving numbers, so those three numbers are game balance. To
change them, edit `CRISIS_PROTOCOLS` and rebuild.

## Who sits on it

The spec puts citizens drawn by lot, sector experts and constitutional auditors
on every council, and gives no numbers. Here it's five citizens, two experts
and two auditors, so the citizens drawn by lot are the majority. Every member
has one vote. The numbers are at the top of `core/sortition.hpp`.

That file is the draw. Five witnesses who don't trust each other each bring a
number from 0 to 9999, and the numbers together decide who is drawn. Anybody
with the list and the numbers can run `Sortition::pick()` again and get the
same names. The next three drawn are the reserves.

| State | What can happen |
|---|---|
| Listing | The list of citizens can be corrected, and then published |
| Collecting | Numbers come in, sealed in envelopes or said out loud |
| Opening | Envelopes are opened. It's too late for another number |
| Drawn | A member can step aside, and the first reserve takes the seat |
| Seated | It's final |

Leaving a citizen out, drawing again and choosing a member have no row in the
table. Asking is refused and counted.

Two things can go wrong, and `faults()` finds both afterwards:

- **Numbers said out loud:** whoever goes last can try all 10,000 of them and
  say the one that draws the right people.
- **An envelope that stays shut:** its owner has seen the other numbers, and
  picks between the council with their number and the one without it. Spare keys
  with the other witnesses take that choice away.

What's written outside an envelope comes from a plain bit mixer, which is
enough for a game. A real office would use SHA-256. The Code asks for a
"verified random lottery" too, for the delegates of a Constitutional Convention
(`cur/pddc-amendment-and-safeguards.md` §5.2(b)).

GDScript uses the draw through `CitizenDraw` (`src/citizen_draw.h`). The three
levels below draw their council when they start, and the public log says who was
drawn (`godot/scripts/council_draw.gd`).

## Where it shows up

**Forty-Eight Hours** (`godot/scripts/crisis_level.gd`, on the Commonwealth's
Level Select) runs PAP-ISRU-01. Twelve miners are trapped and the air is
leaking. The player is the mining expert on the council, with six actions of
eight hours each. Four of the possible orders save everyone. After the sunset
the player proposes the repair, publishes the log and holds the review.

The eight hours, the air and the number of miners a drone run brings out are
this level's own puzzle. They're constants at the top of the script, and a
test plays every possible order.

**Seventy-Two Hours** (`godot/scripts/shortage_level.gd`, on the same Level
Select) runs PAP-ECON-02. The water recycler is down for 72 hours and the
water supply is 64% short. The player is the water expert on the council, with
six actions of twelve hours each. Rationing the fuel depot first saves the
most water and leaves the ice hauler docked without fuel, so the order
matters. Seven orders keep life support running.

The council can ration the depot, the foundry and the pools. Air, food and
the cooling for silicon-based citizens are Vital Continuity Services, and the
Code allows no rationing of those at any level of shortage (`CUR-X.4`
§4.11(c)). The spec's "temporary rationing algorithm" doesn't say so, and the
Code wins. Trying it is refused and logged.

The tonnes, the twelve hours and the hauler are this level's own puzzle, in
constants at the top of the script. A test plays every possible order there
too.

**Twenty-Four Hours** (`godot/scripts/misinformation_level.gd`) runs
PAP-INFO-03 after the shortage is over. Two false reports are going round
about the water, and citizens have stopped drinking it. A third report is true
and embarrassing. The player has six steps of four hours each: two records to
open, three reports to answer and one alert. Fourteen of the 360 possible
orders win everyone back. Answering the harmful report first and alerting last
always works, and a test checks that too. That's with trust where it starts:
what you did in other levels can make the day easier or harder
([LASTING_RESULTS.md](LASTING_RESULTS.md)).

The council answers claims. It can't take one down: the Code allows limits on
expression only with a democratic vote and the Constitutional Court's strict
scrutiny (Constitution §10.2(b)). The false posts are still up at the end.

**Drawn by Lot** (`godot/scripts/draw_level.gd`) is the draw itself. The oxygen
plant has stopped, and the player, an auditor, has twelve hours to seat five
citizens. The Combine sells oxygen and tries something at every step: 36 names
on the list that belong to nobody, numbers out loud, a key it can't find, and a
second draw. One of the five also sells oxygen, and has to step aside. A fair
draw takes ten hours.

The Combine's cheating isn't scripted. When it goes last, `steer()` tries every
number in the same `pick()` that everybody uses, and every game has other
numbers. Its
people have a tenth of the names, and going last gets them at least three of
the five seats in every game that the test plays. In a fair draw they may be
drawn by chance, and then they sit. A level in which the player could leave
them out would be about something else.

The story, the hours and the false names are this level's own.

## Where the documents disagree

The Constitution (`cur/progressive-direct-democracy-constitution.md` §12.6)
forbids emergency powers and "any functional equivalent", and voids any
instrument that uses the language of "crisis authority". The game reads a
protocol as an ordinary law passed by the citizens beforehand, so the council
carries out a decision they already made and holds no power of its own. That
reading isn't written in the Code. Whether the spec's wording should change to
match §12.6(e) is still open.

## Not built yet

- Factions pushing for protocols of their own after a crisis, and citizens whose
  trust depends on how one went (spec §6.2 and §6.3).
- What the drawn members think. In the three crisis levels they're named in the
  log, and the council still does what the player picks.

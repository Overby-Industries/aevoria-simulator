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
always works, and a test checks that too.

The council answers claims. It can't take one down: the Code allows limits on
expression only with a democratic vote and the Constitutional Court's strict
scrutiny (Constitution §10.2(b)). The false posts are still up at the end.

## Where the documents disagree

The Constitution (`cur/progressive-direct-democracy-constitution.md` §12.6)
forbids emergency powers and "any functional equivalent", and voids any
instrument that uses the language of "crisis authority". The game reads a
protocol as an ordinary law passed by the citizens beforehand, so the council
carries out a decision they already made and holds no power of its own. That
reading isn't written in the Code. Whether the spec's wording should change to
match §12.6(e) is still open.

## Not built yet

Drawing the council by lot, and factions trying to use a crisis (spec §6.2).

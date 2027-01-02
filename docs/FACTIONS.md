# Factions

Working lore reference for level design. The mechanical distinction between
the three factions (`level_catalog.gd`'s `AEVORIA_COMMONWEALTH` /
`OLIGARCH_COMBINE` / `NOMAD_FLOTILLA`) already encodes most of this; this
document is the reasoning behind it so future levels stay consistent
without re-deriving it each time.

There are no military mechanics anywhere in this game, on purpose. CUR has
no army. Every consequence in this game is one of: a score moving
(VCI/CRI), a violation logged, a sanction from CUR-X.4 §4.9(b)
(restructuring, authorisation suspension/withdrawal), or a loss of
standing -- becoming, functionally, a pariah. That constraint is the whole
design problem these three factions solve differently.

## Where they come from

A world war, like the end of days, left every government in disarray. The Code
was written before it. Afterwards the world was asked to adopt it, and that is
why there are competing factions: whoever adopted it is the Commonwealth, and
whoever didn't went their own way.

**Day One** plays that ([FOUNDING.md](FOUNDING.md)). In it the Combine is the
owners of a company town who wouldn't give up votes by ownership, and the
Flotilla is the caravans who had had enough of governments. Nobody stops either
of them. Those two origins are the level's own.

## Aevoria Commonwealth

The CUR-chartered polity. Citizenship means every operational licence,
every mining charter, every institution runs through the compliance FSM
by default -- not because a soldier makes them, but because standing
inside the Commonwealth *is* being inside CUR's jurisdiction. The existing
levels (First Violation, The Reef's Advocate, The Standing Review, Graceful
Decommissioning, The Price of a Vote, Forty-Eight Hours, Seventy-Two Hours,
Twenty-Four Hours, Fourteen Days, The Fine Print, Only Housekeeping, Until It's Over, The Quiet Years, Day One,
Drawn by Lot) are all
this: what it looks like to operate somewhere CUR's full machinery applies from the start.

## Oligarch Combine

Not Commonwealth citizens. The Combine is a corporate-captured
sovereignty of its own -- a separate Earth-descended government, run the
way concentrated capital runs a government when nothing checks it. They
have their own courts, their own currency, their own laws, and none of
those are CUR's business.

What *is* CUR's business: CUR's jurisdiction is resource-and-conduct
based, not citizenship-based (see `governance_level.gd`'s note that "every
entity that touches shared resources runs through the CUR compliance
FSM"). The moment a Combine charter extracts from a Commonwealth-adjacent
claim, trades into the Commonwealth commons, or otherwise touches shared
resources CUR administers, that conduct is inside CUR's reach even though
the Combine itself never signed on to anything. That's why
`oligarch_boardroom.gd` scores the Combine on Capture Risk (CRI) at all --
CRI's own text is explicit that it applies "on the same basis as
concentration within a governance institution" (CUR-X.4 §4.2(d)), which is
exactly the hook that lets CUR see a corporation the same way it sees a
captured agency.

The Commonwealth would clearly prefer the Combine bind itself to CUR
outright. It has no way to make that happen -- no military, no
extradition, nothing but §4.9(b)'s toolbox: restructuring, authorisation
suspension, authorisation withdrawal. Run the Combine's CRI up far enough
against confirmed determinations and the endpoint is authorisation
withdrawn entirely -- at which point a Combine operator has no standing
left to lose and functionally converges with the Flotilla's condition:
outside CUR, unprotected, a pariah. That's the arc "Boardroom Capture"
sets up for later levels: keep choosing the corrupt option and the place
you end up isn't punishment, it's exile.

"In Good Standing" (`standing_level.gd`) plays that arc over two years. Each
practice that pays leaves a trace, somebody complains, and a hearing that
goes unanswered moves the Combine one measure along §4.9(b): findings
published, audit, license suspended, license withdrawn. The Commonwealth
never touches the people who work there (§4.9(c)). The owners' target can't be
reached honestly, and it can't be reached by squeezing either. What reaches it
is a vote for the crews, one each (§4.7), and the owners decide that by their
shares. The Combine votes that way inside its own company and nowhere else:
every vote in the Commonwealth is equal. The numbers are game balance, and
`test_standing.gd` plays every two years there are.

## Nomad Flotilla

Rejects both governments. Not Commonwealth, not Combine-aligned -- the
Flotilla works the parts of Earth's nomadic regions and deep space that
neither government administers, on purpose, so neither one's jurisdiction
ever attaches. They don't touch Commonwealth-shared resources or Combine
markets in any way CUR or anyone else's courts can see.

That's a harder trade than it looks. Staying outside CUR's reach means
CUR literally cannot see them -- not "won't help," *can't*, the same way
`update_capture_risk` never gets called against an entity that was never
registered. No CRI, no advocate system (CUR-E §1.6 has nothing to
appoint for), no obligation register protecting them the way CUR-H.7
protects a Commonwealth citizen under restriction. Pariah status isn't a
sanction imposed on the Flotilla -- it's what's left when nobody's
jurisdiction reaches you at all: no protection either. `the_long_drift.gd`
is built around that directly -- the only score that exists for a Nomad
run is the Flotilla's own Vital Continuity Index, because nobody else is
keeping a ledger on their behalf.

"Who Would Come" (`favors_level.gd`) asks what that costs over eight legs to a
winter port. Each leg somebody calls: a miners' camp, a Commonwealth convoy, a
tug of the Combine, a mind sold as equipment in a sealed crate. Helping for a
price buys air and parts. Helping for nothing means they come when one of the
five ships breaks down, for two legs, until the Flotilla is out of their reach.
Flying past twice means nobody comes any more. Money alone never gets the
Flotilla there, and neither does giving everything away. The Commonwealth comes
whenever it's called, and that ends the Flotilla, because being found is being
in somebody's jurisdiction. The level never registers anybody with CUR before
that, so the compliance panels stay empty. The callers, the ships' names and
the numbers are this level's, and `test_favors.gd` plays every route there is.

## Using the Commonwealth's supplies

Each faction lives on its own supplies, and nothing draws on another's. A
faction that wants the Commonwealth's food or water buys it, in the Situation
View under "Buy from the Commonwealth" (`supply_trade.gd`).

- **Price:** 1 PGM for a unit of Food or Potable Water, 0.8 for a unit of H2O.
  That's about what it takes to mine and make one yourself. The PGM goes to
  the Commonwealth's Commons.
- **How much:** up to 10 units at a time, as long as the Commonwealth keeps
  its own people's next supply cycle.
- **A faction that can't pay** still gets the Food and Potable Water its
  people lack for their next supply cycle. It pays what it can and owes the
  rest. There is no interest, and it can't buy more than that until it has
  paid. Played as the Commonwealth, the same place shows who owes us.
- **Votes:** paying or owing changes nothing about who votes or how a vote
  counts.

This is trade between institutions, which the Code allows (CUR-X.6 §6.3). What
it rules out is refusing or selling a necessity to a being: CREF §4 guarantees
food and water, and CREF §6 puts refusing or monetizing them among its gravest
violations. CREF speaks for the Commonwealth, and the other factions are
outside it. Supplying their people on account anyway is this game's choice,
and it is why the bill goes to the faction and never stops a meal. Every trade
goes in the system log, since CUR-X.6 §6.6 has larger ones published.

## Why this shape, not a military one

A "the Commonwealth defeats the Combine" story is a war game with CUR
skinning on top. What's actually interesting here -- and the reason CUR
exists as a diagnostic-only, no-gating system throughout this codebase
(`VitalContinuityModel::may_gate_service_access()` and the capture-risk
equivalent both return `false` unconditionally, on purpose) -- is a
world where the only lever against concentrated power is *visibility plus
standing*: sanctions, exile, refusal to recognize a claim. No tanks. That
constraint is what makes the Combine's arc worth building out (how far can
a captured institution go before it loses recognized standing entirely?)
and the Flotilla's arc worth building out (what does staying permanently
unrecognized actually cost, leg after leg?) instead of just being a reskin
of each other.

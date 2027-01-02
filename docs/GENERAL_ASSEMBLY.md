# The General Assembly

How a proposal becomes law in the game, as built. The rules come from the
finished Code: Part 2 of `cur/governance/pddc-governance-mechanics.md`, and
§4.3 and §4.4 of `cur/progressive-direct-democracy-constitution.md`.

## The rules

`core/general_assembly.hpp` holds the whole mechanic. A proposal moves through
one table, `PROPOSAL_TABLE`:

| State | What it means | Leaves it when |
|---|---|---|
| Resting | The Constitutional Court has it | 7 days pass: cleared, or returned with a fault |
| Returned | The Court found a fault | the author fixes the text and sends it back |
| Debate | Published, and anyone can argue or ask for changes | it's amended, or the vote opens after 14 days |
| Voting | Every member can cast one vote | the vote closes after 48 hours or more |
| Rejected | It didn't get enough votes | never. Try again with a new proposal |
| Enacted | Passed and published | 72 hours pass |
| In force | It's law | never. Changing it takes a new proposal |

- **Voting:** one citizen, one vote, and it can't be changed once it's cast. An
  ordinary law needs more than half of the votes, and a new Sector two thirds.
- **Quorum:** a tenth of the members or fifty, whichever is more. Without it
  the vote is deferred, and the debate doesn't start over.
- **Amendments** go back to the Court first, and then the 14 days start again.
  So nobody can slip a fault in late.
- **The Court** returns a text that creates emergency power under any name,
  suspends a right, or puts anyone in a forbidden state.

Skipping the debate, voting for somebody else, weighing votes, striking a voter
off and vetoing the result are events in the code too, and the table has no
row for any of them. Asking is counted, so it shows up in the public log. A
faction under investigation keeps its vote like everybody else.

Every number above is the Code's. The one reading of ours is that an amended
text waits for the Court again. §2.4(a) asks for a new compliance declaration,
and §2.1(c) has the Court review those.

## Where it shows up

**Fourteen Days** (`godot/scripts/general_assembly_level.gd`, on the
Commonwealth's Level Select) picks up the tunnel repair that Forty-Eight Hours
sends to the Assembly. The player wrote the proposal and has to win over enough
of 260 citizens before the session closes on day 42. Each group's reason comes
out in a hearing, and there's time for three hearings before one amendment.

The six groups, their sizes and reasons, the four days a hearing takes and the
42-day session are this level's own puzzle. They're constants at the top of the
script. A test plays every set of hearings there's time for.

The law lasts once the level is finished, and so does what its text leaves out
([LASTING_RESULTS.md](LASTING_RESULTS.md)).

## Where the documents disagree

The game follows the Code in each case:

- `docs/cur-integration-spec.md` §2 has 1 to 30 game days of debate, a 60%
  majority for major proposals, and a 25% turnout below which a vote fails.
- `docs/GOVERNANCE-ENGINE-SPEC.md` §6 lets citizens delegate their vote. The
  Code doesn't permit proxy voting (Mechanics §1.6(d)).

## Not built yet

Petitions, and a unanimous Assembly shortening a debate. Changes to the
constitution have their own rules, in [AMENDMENTS.md](AMENDMENTS.md).

`DirectDemocracyOS`, the older tally, is still registered, and no level uses
it.

# Treasury votes and bribery

How voting, bribery and removal from office work in the game, as built. The
rules come from the finished Code: `cur/pddc-treasury-and-funding.md` for the
Treasury Assembly, and `cur/pddc-amendment-and-safeguards.md` for what
happens when somebody buys it.

## The rules

`core/treasury_assembly.hpp` holds the whole mechanic. There is no randomness,
so the same year played the same way always ends the same. A seat moves
through one table, `SEAT_TABLE`:

| State | What it does | Leaves it when |
|---|---|---|
| Clear | Votes its own view | it takes a benefit, or discloses a conflict |
| Bought | Votes the buyer's way at every meeting | an investigation finds the benefit |
| Standing aside | Doesn't vote on this matter (§11.3(b)) | the next meeting opens |
| Suspended | Doesn't vote, and its vote passes to nobody (§12.4(d)) | never, within the year |

- **Voting:** one seat, one vote. Quorum is a majority of the seats (§2.3(a)).
  Ordinary matters need a majority. Suspending a licence or sending the budget
  to the General Assembly needs two thirds (§2.3(c), (d)).
- **Bribery:** the buyer pays the cheapest opposing seats until it wins, and
  pays nothing for a vote it can't win. A seat costs its integrity score in
  credits, and 80 or more can't be bought.
- **Investigation:** two a meeting. A finding suspends the seat, voids the
  votes it sold in past meetings too, and sends the money to the Commons
  Reserve (§12.3 to §12.5). It also makes every other seat 10 credits dearer.
- **A captured decision** is one that would come out the other way with the
  sold votes struck out.

The prices, the two investigations and the 10 credits are game balance. The
Code doesn't state them. To change them, edit the constants in
`core/treasury_assembly.hpp` and rebuild, or the seats and meetings in
`treasury_vote_level.gd`. Then run the tests, which play all 256 mixes of hits
and misses.

## Where it shows up

**The Price of a Vote** (`godot/scripts/treasury_vote_level.gd`, on the
Commonwealth's Level Select) runs a year of four meetings. The player is the
Anti-Capture Compliance Officer, who has no vote. The level shows what the
Code puts on the record and never says who was bought. Some honest seats look
odd too: one files its disclosures late, and some just change their minds.
Left alone, the Combine buys three seats and wins all four decisions.

## Two places where the documents disagree

- **Weighted votes:** README.md describes quadratic voting and
  reputation-weighted consensus. `docs/GOVERNANCE-ENGINE-SPEC.md` §6 says one
  citizen, one vote and no weighted votes. This follows the spec, which is
  also how the Code counts a Treasury vote.
- **Delegated votes:** the same spec allows citizens to delegate their vote.
  The Code doesn't permit proxy voting in the General Assembly
  (`cur/governance/pddc-governance-mechanics.md` §1.6(d)). Nothing here
  delegates a vote, so the question is still open.

## Not built yet

Citizens voting in the General Assembly, proposals, and deliberation.
`DirectDemocracyOS` is still a simple tally that no level uses.

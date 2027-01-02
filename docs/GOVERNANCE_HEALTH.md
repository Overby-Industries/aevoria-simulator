# The Governance Health Index

How the game notices that the Commonwealth is wearing out while nothing seems
to be wrong. The rules are the Code's: Parts 11, 14 and 15 of
`cur/pddc-amendment-and-safeguards.md` and Part 11 of
`cur/pddc-treasury-and-funding.md`.

## The rules

`core/governance_health.hpp` adds up one index a year, out of 100:

| Score | Points |
|---|---|
| Participation | 20 |
| Transparency | 20 |
| Equity | 20 |
| Capture Resistance | 25 |
| Constitutional Integrity | 15 |

| Index | Status | What the Code asks for |
|---|---|---|
| 80 and up | Ascending | nothing more than publishing it |
| 65 to 79 | Caution | an improvement plan |
| 50 to 64 | Warning | an extraordinary session and a repair plan |
| under 50 | Crisis | the Fault Handler |

- **A steep fall:** more than 10 points in a year goes to the Court of
  Conscience, and the year can't be better than Caution.
- **Risks on record:** a license holder with more than 20%, attendance under
  30% twice in a row, and a steep fall. The Code lists four more that the game
  doesn't track.
- **Reviews:** every 10 years, and after three years in a row under 65.

## Where it shows up

**The Quiet Years** (`godot/scripts/quiet_years_level.gd`, on the
Commonwealth's Level Select) is Tier 4's goal. The player is the Anti-Capture
Compliance Office for 48 years: twelve officers with one four-year term each,
and time for one job per term.

| Threat in the design | In the level |
|---|---|
| Institutional decay | Every score wears down by itself |
| Complacency | Attendance falls faster while the index is 80 or more and nobody teaches a lesson |
| The long arc | Lessons from Athens, Rome, the Comet and Kessler. While one is taught, scores wear down a quarter as fast |
| New power concentrations | Three small license holders with one owner, whom only the register shows |
| First Contact | One mind in about a million bodies, which wants to join |

- **The index only knows what's on record.** While nobody reads the register,
  Capture Resistance falls and no risk explains it. The ten-year review gives
  the hint.
- **The Assembly's questions** have one answer that the Code allows. The others
  are turned down and cost points.
- **To win,** the index has to be 80 or more in year 48, and the newcomer has
  to be a member with one vote.

With these numbers nobody can win without teaching a lesson (the best index is
then 79) or without reading the register (74). That was worked out by trying
every order of work outside the game. The tests play the level's own buttons:
one good order, the obvious wrong ways, and 150 games of chance.

How fast things wear down, what a job gains, the owner and the newcomer are
this level's own puzzle, in the constants at the top of the script. If you
change one, those two limits have to be worked out again.

## Choices the documents leave open

- **The office.** The Code gives the compliance officer one four-year term
  that can't be renewed (§11.1). So the player is the office, and not a person.
- **The newcomer has no name here.** The level says that the register spells it
  the way the newcomer says it.
- **Oklahoma** is on the design's list of lessons, and the level leaves it out,
  because no document here says what happened.
- **Warning:** the Code asks for a session of the Assembly and a repair plan. In
  the level, the office can then only work on the Assembly and the records.

## Not built yet

Whistleblower reports, late disclosures, cooling-off periods and how the
Council votes, which are the other four risks in §11.4. Who sits on the Review
Commission, a third of it drawn by lot (§15.3).

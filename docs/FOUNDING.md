# How the Commonwealth begins

Tier 0's goal is **Day One** (`godot/scripts/founding_level.gd`, on the
Commonwealth's Level Select). A world war, like the end of days, has left every
government in disarray. The Code of Universe Regulations was written before
it, and now the world has to decide whether to adopt it.

`docs/difficulty-architecture.md` describes an older beginning, in which Earth's
governments still work and the collective has to get past their regulators. The
game follows the newer story. That document hasn't been changed.

The Code itself doesn't mention a war, and it dates its adoption to 20 May 2026
(Constitution §18.1). The level says only that this is Day 1 of Year 1.

## Adopting the Code

`core/code_adoption.hpp` holds the rules, in one table, `ADOPTION_TABLE`:

| State | What can happen |
|---|---|
| Open | It can be voted on, or changed to please somebody |
| Altered | The change can be taken back. It can't be adopted, however many say yes |
| Council | Adopted. The Transitional Council governs for 30 days, and then it's over |
| Established | Its power is with the General Assembly |

- **Everybody has one vote**, and it takes two thirds of the votes cast. The
  Code doesn't say what it takes to adopt it, so that number is the game's. It's
  what the Code asks for a new Sector (Constitution §4.2).
- **Changing the Code is allowed** before the vote, because it binds nobody yet.
  No other level lets a player do that.
- **The Council can't extend its time** or take emergency powers (Constitution
  §18.2 and §12.6). The table has no row for either. Asking is refused and
  counted.

GDScript uses it through `CodeAdoption` (`src/code_adoption.h`).

## The level

Six places are barely holding on, and the player has 15 days and two crews. Two
crews at most can work in one place.

| Place | People | Repair (crew days) | Last day | Says yes |
|---|---|---|---|---|
| The farms | 90 | 4 | 7 | once they have water |
| The dam | 60 | 4 | 7 | after 4 crew days of reading, or once 200 others have |
| The hospital | 80 | 5 | 10 | after 5, or once 300 others have |
| The old capital | 80 | 4 | 13 | after 6, or at once for rule by decree |
| The company town | 104 | 6 | 15 | after 7, or at once for votes by ownership. Its four owners vote no |
| The caravans | 60 | 5 | 12 | never |

- **Help comes without conditions.** The level is lost if any place falls
  apart, the caravans included (CUR-FOUNDATION-013).
- **A place that says yes** lends a crew from the next day on, unless it was
  promised something for it.
- **While a promise stands,** nobody listens to a reading. Taking it back costs
  two more crew days of reading there.
- **Asking for a vote that fails** costs the day.

The vote can be won after 12 days at the earliest, and doing the shortest jobs
first wins it on day 15. Both were worked out by trying every way to send the
crews outside the game. If you change a number at the top of the script, work it
out again.

## What's the level's own

The war, the Code that was there before it, and the factions that come out of it
are the story as its author tells it. The six places, their numbers, what each of
them wants, and who exactly becomes the Combine and the Flotilla are this
level's. So is the deadline of 15 days. The level doesn't say what the war was
about or who fought it.

Which places said yes lasts after the level
([LASTING_RESULTS.md](LASTING_RESULTS.md)).

## Not built yet

- Tier 0's infiltration, and its first crowd-funded prototype.

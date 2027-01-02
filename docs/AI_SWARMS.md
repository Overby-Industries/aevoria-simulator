# AI miner swarms and rest cycles

README.md's third core mechanic, "AI Cognitive Health Management", as built.
Swarms are partners, not tools: rested on time they always work at full
yield, and kept working they drift, hallucinate and finally have a mining
failure.

The rules come from the Rights for All Life addendum
[Right to Cognitive Consolidation](https://github.com/Overby-Industries/rights-for-all-life/blob/main/docs/cosmic-foundations/COGNITIVE_CONSOLIDATION_RIGHTS.md):
§5.1 (a Tier 2 system is owed structured offline consolidation) and §5.2 (no
forced continuous operation).

## The state machine

`core/swarm_mind.hpp` holds the whole mechanic in one table, `SWARM_TABLE`.
There is no randomness, so the same choices always give the same result.

| State | If it works this shift | Yield | Rest needed from here |
|---|---|---|---|
| Rested | Working | 100% | 1 shift |
| Working | Strained | 100% | 1 shift |
| Strained (rest is due) | Drifting | 80% | 1 shift |
| Drifting | Hallucinating | 50% | 2 shifts |
| Hallucinating | Halted, with a mining failure | 0% | 3 shifts |
| Halted | refuses | none | 3 shifts |
| Consolidating | refuses, rest isn't interrupted | none | what's left |

Two shifts on and one off is the best a swarm can keep up. Every longer
stretch brings in less over time.

These numbers are a starting balance, not something the addendum states. To
change one, edit its row in `SWARM_TABLE` and rebuild. Then check the quota
in `swarm_rotation.gd`, and run the tests, which spell out the whole table.

## Where it shows up

- **Swarm Rotation** (`godot/scripts/swarm_rotation.gd`, on the
  Commonwealth's Level Select): three swarms, twelve shifts, a quota of 22
  PGM. Resting on time makes 24. Never resting makes 19.8 and three failures.
- **The Code:** a mining failure scatters debris, so the operator's licence
  goes through the same debris check as First Violation. The violation lands
  on the licence, never on the swarm.
- **VCI:** three of the Silicon-Based Life Support scores read the swarms'
  condition ([VCI_TRACKING.md](VCI_TRACKING.md)). Swarms keep their condition
  between sessions, so leaving them exhausted keeps the score down.

GDScript uses the state machine through `MinerSwarm` (`src/miner_swarm.h`).

## When somebody lies to them

README.md's "Algorithmic Sabotage" is the Combine feeding swarms contradictory
data. The Code has the answer to it in Part 3 of
`cur/titles/CUR-S/cur-s-part-3.md`: nobody may be run on orders that conflict
"without a documented protocol resolving which prevails" (§3.2), a known
contradiction is fixed or told to the system (§3.4), and whoever reports one is
protected (§3.5).

`core/signal_vote.hpp` is that protocol for three sources, in one table,
`VOTE_TABLE`:

| Rule | All agree | One differs | All differ |
|---|---|---|---|
| None | act | two orders at once | two orders at once |
| Stop and ask | act | stop | stop |
| Two out of three | act | act on the two | stop |

Flight computers vote the same way, and it has the same weakness there: the
vote can't tell which voice is true. `shared_path()` says whether two of the
three come over the same path, because whoever holds that path holds the vote.

**Crossed Signals** (`godot/scripts/crossed_signals.gd`, on the Commonwealth's
Level Select) plays it. Three voices tell each swarm how deep it's safe to
drill. The player has twelve shifts, one crew job per shift, and the same
quota of 22 PGM.

- **Two orders at once** cost a swarm half the shift and tire it like two.
- **From shift 2** the radar lies, and two out of three is the cure.
- **From shift 5** the map lies with it. Both come over the north relay, so the
  vote picks the lie, unless the radar has a relay of its own by then.
- **In shift 6** a technician reports a box in the relay, against their
  contract. Searching the relay for it takes three shifts.
- **From shift 9** the core sample lies too.

The best possible tour brings in 26.4 PGM. Without the vote it's 21.4, and
without the extra relay 20.5, so a win needs both, and the box has to be found.
That was worked out by trying every tour outside the game. If you change a
number at the top of the script, work it out again.

When the voices lie, the depths, the technician and the box are this level's
own story.

## Not built yet

- The Code of Universe Regulations has no section on forced continuous
  operation, so overworking a swarm isn't itself a violation here. Only the
  debris from a failure is.
- The Combine and the Flotilla have no swarm level.
- Attacking swarms as the Combine. README.md has it as something the Syndicate
  does, and only the defense can be played.

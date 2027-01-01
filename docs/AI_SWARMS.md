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

## Not built yet

- The Code of Universe Regulations has no section on forced continuous
  operation, so overworking a swarm isn't itself a violation here. Only the
  debris from a failure is.
- The Combine and the Flotilla have no swarm level.
- Syndicate attacks on swarms (README's "Algorithmic Sabotage").

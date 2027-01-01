# The Greenhouse Bay

The Greenhouse Bay is the hydroponics bay of
[Aevoria Space Station Farming](https://github.com/Overby-Industries/aevoria-space-station-farming),
brought into the simulator as a room on the faction's station. It replaces the
three racks that turned 10 H2O into 6 Food at the press of a button.

You sow any of 29 crops in four beds of eight slots, keep the beds watered and
fed, and harvest. Every harvest goes to the Commons as Food, and the first one
completes the level.

## Water, food and nutrients

`godot/scripts/greenhouse_supplies.gd` holds the exchange.

- **Water in:** 1 banked H2O is 1 litre in the bay's tank. The tank holds 200
  and starts dry. Beds come part-filled, which is enough to get seeds up. The
  bay recycles 90% of what the plants drink, so a full bay of lettuce costs
  about 9 H2O and one of potatoes about 55.
- **Food out:** 100 kcal of crop is 1 Food, so what you grow matters. A full
  bay of lettuce is about 10 Food, one of potatoes about 75. For the same
  10 H2O, radishes give about 2 Food, carrots about 19, and a typical crop 8.
- **Nutrients:** the station's recycled waste adds 0.2 units a day until the
  stock is back at 20. The farming game has no such source. It doesn't need
  one, because its games end, but every crop uses more than its compost gives
  back, and this farm goes on from visit to visit.

These rates are design values, to be tuned by playing.

## Time

The farm has its own clock, with the farming game's buttons: paused, 1, 4, 16
or 64 farm hours to a second. At 64x a day takes under half a second and
lettuce is ripe in about 12. The clock only runs while you're in the room, and
it has nothing to do with the supply cycles, which follow real days.

## The save file

Each faction has its own farm, under `greenhouse` in its save
(`FarmBay.get_state()`). It is written with every harvest and every draw of
water, every five seconds, and on the way out, always together with the
supplies. A save from before the farm gets a new one on the first visit and
keeps everything else, a completed Greenhouse Bay included.

## Training

The farming game's training came along: six lessons with a coach, a pointer
that shows each step, and "Watch it all". A faction's first visit offers it,
and How to play opens it later. It plays in a practice bay of its own, so it
can't spend supplies, bank Food or complete the level.

## What stayed behind

The farming game is also about keeping a small colony alive. The simulator has
its own factions, population, supply cycles and difficulty tiers, so these
parts aren't here: the colony and its three difficulties, the score and
leaderboard, the endings, and building more greenhouses.

## Where the code came from

Everything in `core/farm/`, `src/farm/`, `godot/scripts/farm/` and
`godot/models/farm/` is from commit `a256ca6` (version 0.1.5, Apache License
2.0). There is no shared library, so a fix in one game has to be carried to
the other by hand.

| Here | What changed |
|---|---|
| `core/farm/` | Nothing. Its C++ tests are in the farming game. |
| `src/farm/` | `FarmBay` gained `get_state()` and `set_state()`. |
| `godot/models/farm/` | Nothing. |
| `godot/scripts/farm/` | The parts listed above were taken out and the training ends at the faction's bay. The HUD shrinks to fit windows smaller than 1600x900, as every screen in the simulator does (`scripts/window_controls.gd`). |

`godot/scripts/greenhouse_bay.gd` extends `farm/greenhouse.gd` with what ties
the farm to the simulator.

The crew's voice is the PC's own text to speech, which is why
`general/text_to_speech` is on in `project.godot`. The Crew voice box turns it
off and leaves the captions.

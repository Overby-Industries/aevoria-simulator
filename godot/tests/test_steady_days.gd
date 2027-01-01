extends RefCounted

## The run of steady days (steady_days.gd), on saves in memory.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SteadyDays = preload("res://scripts/steady_days.gd")
const VCITracker = preload("res://scripts/vci_tracker.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH

var runner

func test_goal_takes_days_in_a_row() -> void:
	var state = DifficultyTier.starting_home(US, 3)
	for day in SteadyDays.GOAL - 1:
		runner.check(not SteadyDays.record(state, true), "day %d isn't the goal" % (day + 1))
	SteadyDays.record(state, false)
	runner.check_equal(state["steady_days"], 0, "an unpaid day starts the run again")

	var reached = 0
	for day in SteadyDays.GOAL * 2:
		if SteadyDays.record(state, true):
			reached += 1
	runner.check_equal(reached, 1, "told once")
	SteadyDays.record(state, false)
	runner.check(state["steady_goal_met"], "a bad day later doesn't take the goal back")

func test_low_vci_doesnt_count() -> void:
	var state = DifficultyTier.starting_home(US, 0)
	runner.check_equal(VCITracker.assess(state)["band"], CURComplianceMonitor.VCB_ELEVATED, "Tier 0 starts at Elevated Risk")
	SteadyDays.record(state, true)
	runner.check_equal(state["steady_days"], 0, "paid for, but not safe")

## Otherwise a well stocked start could reach the goal by waiting.
func test_goal_outlasts_every_start() -> void:
	for start in DifficultyTier.TIERS:
		runner.check(start["cycles_banked"] < SteadyDays.GOAL, "%s starts with fewer days of supplies" % start["name"])

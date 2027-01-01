extends RefCounted

## The Commonwealth's long goal: keep people safe and supplied for days in a
## row, not just on a good one. A day counts when its upkeep was paid and the
## Vital Continuity Index ended it above Elevated Risk. A day that doesn't
## count starts the run again.
##
## Reaching it unlocks nothing and missing it locks nothing. CUR-FOUNDATION-013
## doesn't let a Vital Continuity score gate anything.

const VCITracker = preload("res://scripts/vci_tracker.gd")

## Longer than any tier's starting supplies last (difficulty_tier.gd), so no
## start can wait its way there.
const GOAL = 14

## Records one finished day on the faction's save. True the first time the
## goal is reached.
static func record(state: Dictionary, upkeep_paid: bool) -> bool:
	if not upkeep_paid or not _above_elevated_risk(state):
		state["steady_days"] = 0
		return false
	state["steady_days"] += 1
	if state["steady_days"] < GOAL or state["steady_goal_met"]:
		return false
	state["steady_goal_met"] = true
	return true

static func _above_elevated_risk(state: Dictionary) -> bool:
	return VCITracker.assess(state)["band"] in [CURComplianceMonitor.VCB_STABLE, CURComplianceMonitor.VCB_OBSERVATION]

static func status(state: Dictionary) -> String:
	if state["steady_goal_met"]:
		return "Steady days: %d in a row (goal of %d reached)" % [state["steady_days"], GOAL]
	return "Steady days: %d of %d in a row" % [state["steady_days"], GOAL]

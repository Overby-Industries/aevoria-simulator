extends RefCounted

## What a level leaves behind in the rest of the game. A level hands its
## results to LevelContext.finish_current_level(), the faction's save keeps
## them by level (FactionHomeBase.new_state()'s "results"), and every supply
## cycle from then on feels them. docs/LASTING_RESULTS.md has the reasons.
##
## The save keeps only which results there are. What they do is this table, so
## changing a number here changes it for games already under way.
##
## Nothing here touches a vote. And no result brings in Food: a station that
## could live off its results would reach the fourteen steady days by waiting
## (steady_days.gd).

## level -> result -> its text, and what it changes each supply cycle.
const RESULTS = {
	"governance_day_one": {
		"town": {"text": "The company town joined, and its workshops make spare parts for you.", "daily": {"Steel": 1.0}},
		"capital": {"text": "The old capital joined, and its waterworks run for everybody.", "daily": {"Potable Water": 1.0}},
	},
	"governance_seventy_two_hours": {
		"recycler": {"text": "The Assembly built the second recycler that you proposed.", "daily": {"Potable Water": 1.0}},
	},
	"governance_twenty_four_hours": {
		"calendar": {"text": "The Assembly passed your service calendar. Machines serviced on time use fewer parts.", "daily": {"Steel": 0.5}},
	},
	"governance_fourteen_days": {
		"tunnel": {"text": "The tunnel is open again, and the crews bring in its ore.", "daily": {"PGM": 2.0}},
		"no_cap": {"text": "The repair law has no cost cap, and the bills keep coming.", "daily": {"PGM": -1.0}},
		"no_power": {"text": "The repair law doesn't protect the greenhouse's power, and seedlings die in every cut.", "daily": {"Food": -0.5}},
		"no_rest": {"text": "The repair law gives the swarms no rest, and tired swarms wear out their parts.", "daily": {"Steel": -0.5}},
	},
	"governance_fine_print": {
		"refinery": {"text": "The refinery you built is paid off and running.", "daily": {"Steel": 0.5}},
	},
	"crossed_signals": {
		"own_relay": {"text": "The radar kept its own relay, so the swarms trust what they hear and dig more.", "daily": {"PGM": 0.5}},
	},
}

## Whether anything the player does in this level can last.
static func can_last(level_id: String) -> bool:
	return RESULTS.has(level_id)

## A level finished again replaces what it left behind the last time.
static func record(state: Dictionary, level_id: String, results: Array) -> void:
	if can_last(level_id):
		state["results"][level_id] = results

static func is_recorded(state: Dictionary, level_id: String) -> bool:
	return state["results"].has(level_id)

static func has(state: Dictionary, level_id: String, result: String) -> bool:
	return result in state["results"].get(level_id, [])

## The results one level left behind, as entries of RESULTS. Skips any that
## this version of the game doesn't know.
static func of_level(state: Dictionary, level_id: String) -> Array:
	var known: Dictionary = RESULTS.get(level_id, {})
	return state["results"].get(level_id, []).filter(func(result): return known.has(result)).map(func(result): return known[result])

## What all results together change each supply cycle: {resource: amount}.
static func daily(state: Dictionary) -> Dictionary:
	var total := {}
	for level_id in state["results"]:
		for result in of_level(state, level_id):
			for resource_name in result["daily"]:
				total[resource_name] = total.get(resource_name, 0.0) + result["daily"][resource_name]
	return total

## What the faction will have banked when the next supply cycle asks for its
## upkeep. A loss takes what's there, and never leaves a debt.
static func next_cycle(state: Dictionary) -> Dictionary:
	var resources: Dictionary = state["resources"].duplicate()
	var change = daily(state)
	for resource_name in change:
		if change[resource_name] > 0.0 or resources.has(resource_name):
			resources[resource_name] = maxf(0.0, float(resources.get(resource_name, 0.0)) + change[resource_name])
	return resources

## "+2.0 PGM, -0.5 Food" for the screen, or "" for no change.
static func amounts_text(change: Dictionary) -> String:
	var names = change.keys().filter(func(resource_name): return change[resource_name] != 0.0)
	names.sort()
	return ", ".join(names.map(func(resource_name): return "%+.1f %s" % [change[resource_name], resource_name]))

extends RefCounted

## What a level leaves behind in the rest of the game. A level hands its
## results to LevelContext.finish_current_level(), and the faction's save keeps
## them by level (FactionHomeBase.new_state()'s "results"). From then on they
## change every supply cycle, how far people trust the institutions, and other
## levels. docs/LASTING_RESULTS.md has the reasons.
##
## The save keeps only which results there are. What they do is the tables
## here, so changing a number changes it for games already under way.
##
## Nothing here touches a vote. And no result brings in Food: a station that
## could live off its results would reach the fourteen steady days by waiting
## (steady_days.gd).

const LevelCatalog = preload("res://scripts/level_catalog.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

## level -> result -> its text, what it changes each supply cycle ("daily"),
## and what it does to trust. Both can be left out. A level with no results of
## its own is here because its CONDUCT lasts.
const RESULTS = {
	"governance_day_one": {
		"town": {"text": "The company town joined, and its workshops make spare parts for you.", "daily": {"Steel": 1.0}},
		"capital": {"text": "The old capital joined, and its waterworks run for everybody.", "daily": {"Potable Water": 1.0}},
		"promise": {"text": "You promised to change the Code for somebody, and had to take it back.", "trust": -4},
	},
	"governance_graceful_decommissioning": {},
	"governance_forty_eight_hours": {
		"repair": {"text": "You sent the tunnel repair to the Assembly the day the council ended."},
	},
	"governance_seventy_two_hours": {
		"recycler": {"text": "The Assembly built the second recycler that you proposed.", "daily": {"Potable Water": 1.0}},
	},
	"governance_twenty_four_hours": {
		"calendar": {"text": "The Assembly passed your service calendar. Machines serviced on time use fewer parts.", "daily": {"Steel": 0.5}},
	},
	"governance_drawn_by_lot": {},
	"governance_fourteen_days": {
		"tunnel": {"text": "The tunnel is open again, and the crews bring in its ore.", "daily": {"PGM": 2.0}},
		"no_cap": {"text": "The repair law has no cost cap, and the bills keep coming.", "daily": {"PGM": -1.0}},
		"no_power": {"text": "The repair law doesn't protect the greenhouse's power, and seedlings die in every cut.", "daily": {"Food": -0.5}},
		"no_rest": {"text": "The repair law gives the swarms no rest, and tired swarms wear out their parts.", "daily": {"Steel": -0.5}},
	},
	"governance_fine_print": {
		"refinery": {"text": "The refinery you built is paid off and running.", "daily": {"Steel": 0.5}},
		"supplier": {"text": "The second supplier you signed makes parts that the Combine can't hold back."},
	},
	"governance_only_housekeeping": {},
	"governance_until_its_over": {},
	"governance_quiet_years": {},
	"crossed_signals": {
		"own_relay": {"text": "The radar kept its own relay, so the swarms trust what they hear and dig more.", "daily": {"PGM": 0.5}},
	},
	# Not a level: a modifier's three questions (first_contact.gd).
	"first_contact": {
		"signal": {"text": "A relay sends the voice the signal it lives on.", "daily": {"PGM": -0.5}},
		"welcomed": {"text": "Somebody nobody had imagined was treated like everybody else.", "trust": 6},
		"doubted": {"text": "The Court had to remind you that the Code goes for everybody.", "trust": -4},
	},
}

## Every level above leaves one of these behind too, for the shortcuts that the
## Code refuses. Asking for one costs nothing in its level, but it's on the
## public record.
const CONDUCT = {
	"clean": {"text": "Nobody asked for a shortcut.", "trust": 4},
	"asked": {"text": "The public record shows a shortcut that you asked for.", "trust": -2},
}

const TRUST_AT_START := 50
## With Internal Dissent, because some citizens talk the institutions down.
const TRUST_WITH_DISSENT := 40

## With Hostile Start, the other factions keep the Commonwealth's ships out of
## their ports and mines until trust gets this far.
const TRUST_TO_BE_ACCEPTED := 65
const HOSTILE_DAILY = {"PGM": -1.0, "Steel": -0.5}

## level -> result of another level -> where it's from, and what it does here.
## The numbers are in the level's own script.
const LINKS = {
	"governance_price_of_a_vote": {
		"town": {"from": "governance_day_one", "text": "the company town joined you, so the Combine has less to spend on seats."},
	},
	"governance_fourteen_days": {
		"repair": {"from": "governance_forty_eight_hours", "text": "the Court got the repair early, so the debate opens sooner."},
	},
	"governance_until_its_over": {
		"supplier": {"from": "governance_fine_print", "text": "your second supplier sent spare water filters, and they last some days longer."},
	},
}

## level -> modifier -> what it changes there, if the game was started with it
## (modifiers.gd). The numbers are in the level's own script too.
const MODIFIER_LINKS = {
	"governance_day_one": {
		Modifiers.HOSTILE_START: "it takes a crew day more to win over each place.",
	},
	"governance_fourteen_days": {
		Modifiers.INTERNAL_DISSENT: "more citizens vote with the Freight guild.",
	},
	"governance_fine_print": {
		Modifiers.ACCELERATED_THREATS: "the Combine makes its move sooner.",
	},
	"governance_until_its_over": {
		Modifiers.HOSTILE_START: "nobody else sells you filters, so the water runs out sooner.",
		Modifiers.ACCELERATED_THREATS: "the relay is cut twice as often.",
	},
	"governance_quiet_years": {
		Modifiers.ACCELERATED_THREATS: "somebody buys up licenses twice as fast.",
	},
	"crossed_signals": {
		Modifiers.ACCELERATED_THREATS: "the voices start to lie sooner.",
	},
}

## level -> what trust changes there.
const TRUST_LINKS = {
	"governance_twenty_four_hours": "it sets how many believe the false reports.",
	"governance_until_its_over": "it sets how long people take to believe the log over the rumor.",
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
	if not can_last(level_id):
		return []
	var known: Dictionary = RESULTS[level_id].merged(CONDUCT)
	return state["results"].get(level_id, []).filter(func(result): return known.has(result)).map(func(result): return known[result])

## The result of CONDUCT for this many refused shortcuts.
static func conduct(refused: int) -> Array:
	return ["clean"] if refused == 0 else ["asked"]

## What all results together change each supply cycle: {resource: amount}.
static func from_decisions(state: Dictionary) -> Dictionary:
	var total := {}
	for level_id in state["results"]:
		for result in of_level(state, level_id):
			_add(total, result.get("daily", {}))
	return total

## The same, and what hostile factions cost.
static func daily(state: Dictionary) -> Dictionary:
	var total := from_decisions(state)
	if hostile(state):
		_add(total, HOSTILE_DAILY)
	return total

static func _add(total: Dictionary, change: Dictionary) -> void:
	for resource_name in change:
		total[resource_name] = total.get(resource_name, 0.0) + change[resource_name]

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

## What changes each supply cycle and why, a line each.
static func daily_text(state: Dictionary) -> Array:
	var lines: Array = []
	var decisions = amounts_text(from_decisions(state))
	if decisions != "":
		lines.append("Your decisions each cycle: %s" % decisions)
	if hostile(state):
		lines.append("Hostile factions each cycle: %s, until trust is %d" % [amounts_text(HOSTILE_DAILY), TRUST_TO_BE_ACCEPTED])
	return lines

## What one result does, for the screen.
static func effect_text(result: Dictionary) -> String:
	if result.has("daily"):
		return "%s each cycle" % amounts_text(result["daily"])
	return "%+d trust" % result["trust"] if result.has("trust") else ""

# --- trust ------------------------------------------------------------------------------

## How far people trust the institutions, from 0 to 100. It changes what they
## believe, and never what their vote is worth.
static func trust(state: Dictionary) -> int:
	var points := trust_at_start(state)
	for level_id in state["results"]:
		for result in of_level(state, level_id):
			points += result.get("trust", 0)
	return clampi(points, 0, 100)

static func trust_at_start(state: Dictionary) -> int:
	return TRUST_WITH_DISSENT if Modifiers.on(state, Modifiers.INTERNAL_DISSENT) else TRUST_AT_START

## Whether the other factions still work against the Commonwealth.
static func hostile(state: Dictionary) -> bool:
	return Modifiers.on(state, Modifiers.HOSTILE_START) and trust(state) < TRUST_TO_BE_ACCEPTED

# --- from one level to another ------------------------------------------------------------

## Whether another level's result reaches this one.
static func reaches(state: Dictionary, level_id: String, result: String) -> bool:
	return has(state, LINKS[level_id][result]["from"], result)

## For the end of a level's opening text.
static func opening(state: Dictionary, level_id: String) -> String:
	return "".join(links_text(state, level_id).map(func(text): return " " + text))

## Says what reaches this level, a sentence each: "From Day One: ...", then the
## modifiers and trust.
static func links_text(state: Dictionary, level_id: String) -> Array:
	var links: Dictionary = LINKS.get(level_id, {})
	var texts: Array = links.keys().filter(func(result): return reaches(state, level_id, result)).map(func(result):
		return "From %s: %s" % [LevelCatalog.level_title(links[result]["from"]), links[result]["text"]])
	var changes: Dictionary = MODIFIER_LINKS.get(level_id, {})
	for modifier in changes:
		if Modifiers.on(state, modifier) and (modifier != Modifiers.HOSTILE_START or hostile(state)):
			texts.append("%s: %s" % [Modifiers.ALL[modifier]["name"], changes[modifier]])
	if TRUST_LINKS.has(level_id) and trust(state) != TRUST_AT_START:
		texts.append("Trust is %d of 100, and %s" % [trust(state), TRUST_LINKS[level_id]])
	return texts

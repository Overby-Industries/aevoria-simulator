extends RefCounted

## Shared, cross-faction save for the Situation View's solar-system table:
## which of the fixed sector slots each faction has claimed, each claimed
## station's population, and the shared cycle/day counter. Deliberately
## NOT per-faction like faction_home_base.gd -- territory (and the clock)
## is world state every faction has to see the same view of (you need to
## see the Combine's claims to know which slots are still open, and every
## faction lives on the same calendar), so this lives at its own single
## user://solar_system.json instead of user://factions/<faction_id>.json.
##
## No class_name, matching faction_home_base.gd / part_catalog.gd's
## preload()-only convention.

const LevelCatalog = preload("res://scripts/level_catalog.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const SteadyDays = preload("res://scripts/steady_days.gd")
const InfrastructureCondition = preload("res://scripts/infrastructure_condition.gd")
const FirstContact = preload("res://scripts/first_contact.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")

const PATH = "user://solar_system.json"

const SLOT_COUNT = 12
const SLOT_RADIUS = 14.0

## Population is split into two categories rather than one headcount:
## Biological (needs Food/Potable Water, tracked as VCI's own "Biological
## Life Support") and Silicon-Based (autonomous/AI crews and mining
## drones -- VCI already has a whole "Silicon-Based Life Support"
## category tracking things like electrical power continuity, it just
## had no actual population driving upkeep against it until now). A new
## station leans further toward autonomous crews than a home station
## does -- cheaper to stand up, no life support to build out first.
const STARTING_POPULATION_BIOLOGICAL = 6
const STARTING_POPULATION_SILICON = 14
const NEW_STATION_POPULATION_BIOLOGICAL = 2
const NEW_STATION_POPULATION_SILICON = 5

## Per-cycle upkeep, per resident. Biological crews draw down Food/Potable
## Water like always; Silicon-Based crews don't eat, but autonomous
## hardware still needs spare parts to keep running, so they draw down
## Steel instead -- the same Steel a new station's construction cost also
## spends, on purpose (real tension: growing your autonomous workforce
## competes with your own expansion budget).
const FOOD_PER_BIO_POP = 0.4
const WATER_PER_BIO_POP = 0.4
const STEEL_PER_SILICON_POP = 0.2

## One supply cycle == one real Earth day. Mission-ops clocks in actual
## space operations run on real 24h days regardless of who's watching, so
## the cycle counter advances the same way -- off wall-clock time via
## process_due_cycles() below, not a manual button press. See
## level_chrome.gd (runs on every level load, plus a recheck timer for
## sessions left open) for the only caller.
const SECONDS_PER_CYCLE = 86400.0

## Fixed table positions, same "hand-placed slots" spirit as
## resource_node_catalog.gd's field -- 12 slots, 30 degrees apart, all at
## the same radius (a single claimable ring between the asteroid belt and
## the Oort cloud, not a free-form starfield).
static func sector_slots() -> Array:
	var slots: Array = []
	for i in range(SLOT_COUNT):
		slots.append({"id": "sector_%d" % i, "angle_deg": float(i) * (360.0 / SLOT_COUNT), "radius": SLOT_RADIUS})
	return slots

## Every faction starts with exactly one home station, 120 degrees apart
## (slots 0/4/8 of 12) -- mirrors how FactionHomeBase already gives every
## faction a home base with no build step required.
const HOME_SLOT_BY_FACTION = {
	LevelCatalog.AEVORIA_COMMONWEALTH: "sector_0",
	LevelCatalog.OLIGARCH_COMBINE: "sector_4",
	LevelCatalog.NOMAD_FLOTILLA: "sector_8",
}

static func home_station_name(faction_id: String) -> String:
	return "%s Home Station" % LevelCatalog.faction_label(faction_id)

static func outpost_name(faction_id: String, sector_id: String) -> String:
	return "%s Outpost (%s)" % [LevelCatalog.faction_label(faction_id), sector_id]

static func new_claim(faction_id: String, station_name: String, biological: int, silicon: int) -> Dictionary:
	return {
		"faction_id": faction_id,
		"station_name": station_name,
		"population_biological": biological,
		"population_silicon": silicon,
	}

static func _default_state() -> Dictionary:
	var claims = {}
	for faction_id in HOME_SLOT_BY_FACTION.keys():
		var slot_id = HOME_SLOT_BY_FACTION[faction_id]
		claims[slot_id] = new_claim(faction_id, home_station_name(faction_id),
			STARTING_POPULATION_BIOLOGICAL, STARTING_POPULATION_SILICON)
	return {"claims": claims, "cycle": 0, "last_cycle_time": Time.get_unix_time_from_system()}

static func load_state() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return _default_state()
	var file = FileAccess.open(PATH, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("claims"):
		return _default_state()
	parsed["cycle"] = int(parsed.get("cycle", 0))
	return parsed

static func save_state(state: Dictionary) -> void:
	var file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(state))
	file.close()

## Keeps a copy of the save beside it, replacing the last copy.
static func back_up() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(PATH, PATH + ".bak")

static func get_claims() -> Dictionary:
	return load_state()["claims"]

static func get_current_cycle() -> int:
	return load_state()["cycle"]

## Advances the one shared clock every faction reads (see
## cycle_status_panel.gd, docked on every level like VCI/Commons). Only
## called from process_due_cycles() below -- there's no manual "run a
## cycle" action anymore, the clock is wall-clock-driven.
static func advance_cycle() -> int:
	var state = load_state()
	state["cycle"] = int(state["cycle"]) + 1
	save_state(state)
	return state["cycle"]

## The real-time cycle engine. Compares the shared clock's last-processed
## timestamp against actual wall-clock time and catches up however many
## whole 24h periods have elapsed -- called from level_chrome.gd on every
## level load (so opening the game after being away for a few days catches
## up correctly, "welcome back" idle-game style) plus a recheck timer for
## sessions left open across a day rollover.
##
## Upkeep for each elapsed cycle is charged against faction_id (the
## faction currently being played) the same way the old manual "Run Supply
## Cycle" button charged only the faction viewing the button -- other
## factions' upkeep catches up next time someone plays them. A cycle that
## can't be afforded still advances the clock (a real day always passes
## whether or not the bill got paid) but skips the spend and is reported
## back as a shortfall rather than driving resources negative.
##
## If any of those cycles was short of Steel, one built ship feels it
## (infrastructure_condition.gd) and comes back as missed_upkeep. One per
## catch-up, not one per cycle, so coming back after a month away doesn't
## mean finding everything broken.
##
## A save with no last_cycle_time yet (pre-existing save from before this
## feature existed) is treated as "starting now" rather than retroactively
## charging for however many days-old the save file is.
static func process_due_cycles(faction_id: String) -> Dictionary:
	var state = load_state()
	var now = Time.get_unix_time_from_system()
	if not state.has("last_cycle_time"):
		state["last_cycle_time"] = now
		save_state(state)
		return {"cycles_run": 0, "cycle": int(state["cycle"]), "shortfalls": [], "missed_upkeep": {}, "goal_reached": false}

	var last_cycle_time = float(state["last_cycle_time"])
	var elapsed = int(floor((now - last_cycle_time) / SECONDS_PER_CYCLE))
	if elapsed <= 0:
		return {"cycles_run": 0, "cycle": int(state["cycle"]), "shortfalls": [], "missed_upkeep": {}, "goal_reached": false}

	var cycle_number = int(state["cycle"])
	var shortfalls: Array = []
	var parts_ran_short = false
	var goal_reached = false
	for i in range(elapsed):
		var cost = upkeep_cost(faction_id)
		var home_state = FactionHomeBase.load_state(faction_id)
		# What the faction's decisions bring in comes first, so it can pay.
		home_state["resources"] = LastingResults.next_cycle(home_state)
		FactionHomeBase.save_state(home_state)
		var affordable = true
		for resource_name in cost.keys():
			if not FactionHomeBase.holds(home_state["resources"], resource_name, float(cost[resource_name])):
				affordable = false
				if resource_name == InfrastructureCondition.PARTS:
					parts_ran_short = true
		cycle_number = advance_cycle()
		if affordable:
			for resource_name in cost.keys():
				if cost[resource_name] > 0.0:
					FactionHomeBase.spend_resource(faction_id, resource_name, cost[resource_name])
		else:
			shortfalls.append(cycle_number)
		home_state = FactionHomeBase.load_state(faction_id)
		goal_reached = SteadyDays.record(home_state, affordable) or goal_reached
		FirstContact.advance(home_state)
		FactionHomeBase.save_state(home_state)

	state = load_state()
	state["last_cycle_time"] = last_cycle_time + float(elapsed) * SECONDS_PER_CYCLE
	save_state(state)

	var missed_upkeep = {}
	if parts_ran_short:
		var home_state = FactionHomeBase.load_state(faction_id)
		missed_upkeep = InfrastructureCondition.miss_upkeep(home_state)
		if not missed_upkeep.is_empty():
			FactionHomeBase.save_state(home_state)

	return {"cycles_run": elapsed, "cycle": cycle_number, "shortfalls": shortfalls, "missed_upkeep": missed_upkeep, "goal_reached": goal_reached}

## Reports what process_due_cycles() did to the system log.
static func log_due_cycles(result: Dictionary) -> void:
	if int(result["cycles_run"]) <= 0:
		return
	SystemLog.log("[Solar System] %d supply cycle(s) elapsed in real time -- now at cycle %d." % [result["cycles_run"], result["cycle"]])
	for shortfall_cycle in result["shortfalls"]:
		SystemLog.log("[Solar System] WARNING: cycle %d ran short on upkeep -- resources were not enough to cover it." % shortfall_cycle)
	if result["goal_reached"]:
		SystemLog.log("[Vital Continuity] %d steady days in a row. Everyone has been fed, watered and kept running." % SteadyDays.GOAL)
	var missed: Dictionary = result["missed_upkeep"]
	if missed.is_empty():
		return
	if missed["failed"]:
		SystemLog.log("[Vital Continuity] FAILURE: %s went without spare parts and is down. Repair it in the Repair Bay." % missed["ship_id"])
	else:
		SystemLog.log("[Vital Continuity] %s went without spare parts, but its reinforcement held." % missed["ship_id"])

static func claim_sector(sector_id: String, faction_id: String, station_name: String) -> void:
	var state = load_state()
	state["claims"][sector_id] = new_claim(faction_id, station_name,
		NEW_STATION_POPULATION_BIOLOGICAL, NEW_STATION_POPULATION_SILICON)
	save_state(state)

static func grow_population(sector_id: String, category: String, amount: int) -> void:
	var state = load_state()
	if not state["claims"].has(sector_id):
		return
	var key = "population_%s" % category
	state["claims"][sector_id][key] = int(state["claims"][sector_id].get(key, 0)) + amount
	save_state(state)

## {"biological": int, "silicon": int, "total": int} across every sector
## this faction holds.
static func total_population(faction_id: String) -> Dictionary:
	var biological = 0
	var silicon = 0
	for claim in load_state()["claims"].values():
		if claim["faction_id"] == faction_id:
			biological += int(claim.get("population_biological", 0))
			silicon += int(claim.get("population_silicon", 0))
	return {"biological": biological, "silicon": silicon, "total": biological + silicon}

## Shared math for "what does one supply cycle cost this faction" --
## used by both situation_view.gd's Civil Engineering panel and
## cycle_status_panel.gd's global HUD readout, so the two never drift
## out of sync with each other.
static func upkeep_cost(faction_id: String) -> Dictionary:
	var totals = total_population(faction_id)
	return upkeep_for(totals["biological"], totals["silicon"])

static func upkeep_for(biological: int, silicon: int) -> Dictionary:
	return {
		"Food": float(biological) * FOOD_PER_BIO_POP,
		"Potable Water": float(biological) * WATER_PER_BIO_POP,
		"Steel": float(silicon) * STEEL_PER_SILICON_POP,
	}

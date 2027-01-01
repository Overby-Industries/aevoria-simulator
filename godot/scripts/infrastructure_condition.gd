extends RefCounted

## Which of a faction's built ships are working, failed or repaired. A ship
## saved from the Assembly Bay with a habitat, power, sanitation, medical or
## comms part provides Vital Continuity Services; if a supply cycle runs short of
## Steel (the spare parts in solar_system_state.gd's upkeep), one of those
## ships fails until it's repaired in the Repair Bay. The states and the
## order they go in are decided in C++ (core/vital_service.hpp, through
## VitalServiceUnit).
##
## Everything here works on a faction's save dictionary (faction_home_base.gd)
## and leaves loading and saving to the caller, so tests never touch a
## player's save.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")

const REPAIR_COST = 5.0     # Steel
const REINFORCE_COST = 3.0  # Steel
const PARTS = "Steel"

## Distinct ships across every category: categories in alphabetical order
## (the order the save file keeps them in), then oldest first within each.
static func ship_ids(state: Dictionary) -> Array:
	var built: Dictionary = state.get("built_infrastructure", {})
	var categories := built.keys()
	categories.sort()
	var ids: Array = []
	for category in categories:
		for ship_id in built[category]:
			if not ids.has(ship_id):
				ids.append(ship_id)
	return ids

## What the ship provides, e.g. ["shelter", "power"].
static func categories_of(state: Dictionary, ship_id: String) -> Array:
	var built: Dictionary = state.get("built_infrastructure", {})
	return built.keys().filter(func(category): return built[category].has(ship_id))

static func unit(state: Dictionary, ship_id: String) -> VitalServiceUnit:
	var result := VitalServiceUnit.new()
	var saved: Dictionary = state.get("infrastructure_condition", {}).get(ship_id, {})
	if not saved.is_empty():
		# JSON gives every number back as a float.
		result.restore(int(saved["state"]), int(saved["failures"]))
	return result

static func _store(state: Dictionary, ship_id: String, service: VitalServiceUnit) -> void:
	if not state.has("infrastructure_condition"):
		state["infrastructure_condition"] = {}
	state["infrastructure_condition"][ship_id] = {"state": service.get_state(), "failures": service.get_failures()}

## Ships in the category that are actually providing it today.
static func count_working(state: Dictionary, category: String) -> int:
	return state.get("built_infrastructure", {}).get(category, []).filter(
		func(ship_id): return unit(state, ship_id).provides_service()).size()

## One missed upkeep, felt by one ship: the working one that has failed the
## fewest times, and the first of those in ship_ids(). No dice, so the same
## save always loses the same ship.
## Returns {ship_id, failed}; failed is false when a reinforced ship rode it
## out, and the whole thing is empty when there was nothing left to fail.
static func miss_upkeep(state: Dictionary) -> Dictionary:
	var hit_id := ""
	var hit: VitalServiceUnit = null
	for ship_id in ship_ids(state):
		var service := unit(state, ship_id)
		if service.provides_service() and (hit == null or service.get_failures() < hit.get_failures()):
			hit_id = ship_id
			hit = service
	if hit == null:
		return {}
	hit.miss_upkeep()
	_store(state, hit_id, hit)
	return {"ship_id": hit_id, "failed": not hit.provides_service()}

## For a ship that's already broken when the game starts (difficulty_tier.gd).
static func fail(state: Dictionary, ship_id: String) -> void:
	var service := unit(state, ship_id)
	service.miss_upkeep()
	_store(state, ship_id, service)

static func repair(state: Dictionary, ship_id: String) -> bool:
	return _pay_for(state, ship_id, REPAIR_COST, func(service): return service.repair())

static func reinforce(state: Dictionary, ship_id: String) -> bool:
	return _pay_for(state, ship_id, REINFORCE_COST, func(service): return service.reinforce())

## Spends the Steel only if the step is legal and there's enough of it.
static func _pay_for(state: Dictionary, ship_id: String, cost: float, step: Callable) -> bool:
	var banked := float(state["resources"].get(PARTS, 0.0))
	var service := unit(state, ship_id)
	if not FactionHomeBase.holds(state["resources"], PARTS, cost) or not step.call(service):
		return false
	state["resources"][PARTS] = FactionHomeBase.settle(banked - cost)
	_store(state, ship_id, service)
	return true

## Share of every failure so far that has been recovered from, 0-100, or -1
## if nothing has ever failed and there's nothing to measure.
static func recovery_score(state: Dictionary) -> float:
	var failures := 0
	var still_down := 0
	for ship_id in ship_ids(state):
		var service := unit(state, ship_id)
		failures += service.get_failures()
		if not service.provides_service():
			still_down += 1
	if failures == 0:
		return -1.0
	return float(failures - still_down) / failures * 100.0

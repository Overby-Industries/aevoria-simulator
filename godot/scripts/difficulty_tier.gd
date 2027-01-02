extends RefCounted

## What a new Commonwealth game starts with at each tier of
## docs/difficulty-architecture.md. The names and situations are that
## document's, except that Tier 0 begins after the collapse, as docs/FACTIONS.md
## tells it. The document gives no numbers, so every number here is game
## balance: change TIERS and nothing else needs to know.
##
## Nothing here makes a tier harder by itself. A higher tier starts with more
## people on more stations, and they all need feeding every supply cycle
## (solar_system_state.gd's upkeep). Each tier's own threats and
## victory condition are a level, its goal.
##
## Only the Commonwealth has tiers, because the document describes its rise and
## nobody else's.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const InfrastructureCondition = preload("res://scripts/infrastructure_condition.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")

## stations: sectors held, the home station included.
## biological, silicon: residents on each of those stations.
## cycles_banked: how many supply cycles the food, water and Steel last.
## reserves: units each of O2, H2O and PGM.
## ships: working ships for each service in SHIP_NAMES.
## goal: the level (level_catalog.gd) that plays the tier's victory condition.
## Anyone can play it, and nothing waits for it.
## Tier 0 is the start the game had before tiers, so older saves are Tier 0.
const TIERS = [
	{
		"name": "The Awakening",
		"situation": "A world war has left every government in disarray. A handful of people have a Code that was written before it, a shared workspace and very little else.",
		"stations": 1,
		"biological": SolarSystemState.STARTING_POPULATION_BIOLOGICAL,
		"silicon": SolarSystemState.STARTING_POPULATION_SILICON,
		"cycles_banked": 0, "reserves": 0.0, "ships": 0,
		"goal": "governance_day_one",
	},
	{
		"name": "The Bootstrapper",
		"situation": "Legal recognition, one working platform, and a growing membership that could run out of money.",
		"stations": 1, "biological": 10, "silicon": 20,
		"cycles_banked": 5, "reserves": 15.0, "ships": 1,
		"goal": "governance_fine_print",
	},
	{
		"name": "The Expansion",
		"situation": "Several installations and a mining fleet, and enough weight in the market to make enemies.",
		"stations": 3, "biological": 10, "silicon": 20,
		"cycles_banked": 7, "reserves": 30.0, "ships": 2,
		"goal": "governance_only_housekeeping",
	},
	{
		"name": "The Siege",
		"situation": "A major power with colonies on several worlds. The Combine has decided it has to be stopped.",
		"stations": 5, "biological": 12, "silicon": 24,
		"cycles_banked": 5, "reserves": 50.0, "ships": 4,
		"goal": "governance_until_its_over",
	},
	{
		"name": "The Civilization",
		"situation": "Full sovereignty across the solar system. What's left is making it last.",
		"stations": 8, "biological": 14, "silicon": 28,
		"cycles_banked": 10, "reserves": 100.0, "ships": 6,
		"goal": "governance_quiet_years",
	},
]

## The design document's modifiers that the game can already act on. Its other
## four need things that aren't built: faction disposition, a faction inside
## the Commonwealth, threat events and First Contact.
const RESOURCE_SCARCITY = "resource_scarcity"
const LEGACY_SYSTEMS = "legacy_systems"
const BLIND_GOVERNANCE = "blind_governance"
const MODIFIERS = {
	RESOURCE_SCARCITY: {"name": "Resource Scarcity", "effect": "Half of those supplies"},
	LEGACY_SYSTEMS: {"name": "Legacy Systems", "effect": "Half of those ships start broken"},
	BLIND_GOVERNANCE: {"name": "Blind Governance", "effect": "Capture Risk isn't shown"},
}

const SHIP_NAMES = {
	"shelter": "Founding Habitat",
	"power": "Founding Reactor",
	"sanitation": "Founding Recycler",
	"healthcare": "Founding Clinic",
	"communications": "Founding Relay",
}

static func title(tier: int) -> String:
	return "Tier %d: %s" % [tier, TIERS[tier]["name"]]

## The id of the tier's own level, or "" for a tier without one.
static func goal(tier: int) -> String:
	return TIERS[tier].get("goal", "")

## The situation, and the tier's own level by name if it has one.
static func situation(tier: int) -> String:
	var text: String = TIERS[tier]["situation"]
	for level in LevelCatalog.build_levels():
		if level["id"] == goal(tier):
			text += " Your goal is to finish %s." % level["title"]
	return text

static func summary(tier: int, modifiers: Array = []) -> String:
	var start: Dictionary = TIERS[tier]
	var stations: int = start["stations"]
	var lines = ["%d station%s, %d biological and %d silicon-based residents" % [
		stations, "" if stations == 1 else "s", stations * start["biological"], stations * start["silicon"]]]
	if start["cycles_banked"] > 0:
		lines.append("Food, water and Steel for %d days" % start["cycles_banked"])
		lines.append("%d each of O2, H2O and PGM" % start["reserves"])
	else:
		lines.append("Nothing banked")
	if start["ships"] > 0:
		lines.append("%d working ship%s each for shelter, power, sanitation, healthcare and comms" % [
			start["ships"], "" if start["ships"] == 1 else "s"])
	else:
		lines.append("No ships")
	for modifier in modifiers:
		lines.append("%s: %s" % [MODIFIERS[modifier]["name"], MODIFIERS[modifier]["effect"]])
	return "\n".join(lines)

## Tier 0 has no supplies to halve and no ships to break.
static func modifier_applies(modifier: String, tier: int) -> bool:
	match modifier:
		RESOURCE_SCARCITY:
			return TIERS[tier]["cycles_banked"] > 0
		LEGACY_SYSTEMS:
			return TIERS[tier]["ships"] > 0
	return true

## The faction's save file on its first day.
static func starting_home(faction_id: String, tier: int, modifiers: Array = []) -> Dictionary:
	var start: Dictionary = TIERS[tier]
	var state = FactionHomeBase.new_state(faction_id)
	state["tier"] = tier
	state["modifiers"] = modifiers.duplicate()
	if start["cycles_banked"] > 0:
		var upkeep = SolarSystemState.upkeep_for(start["stations"] * start["biological"], start["stations"] * start["silicon"])
		for resource_name in upkeep:
			state["resources"][resource_name] = upkeep[resource_name] * start["cycles_banked"]
		for resource_name in ["O2", "H2O", "PGM"]:
			state["resources"][resource_name] = start["reserves"]
	for category in SHIP_NAMES:
		for i in start["ships"]:
			var ship_id = "%s %d" % [SHIP_NAMES[category], i + 1]
			state["built_infrastructure"].get_or_add(category, []).append(ship_id)
			# Every other ship, the first one included.
			if modifiers.has(LEGACY_SYSTEMS) and i % 2 == 0:
				InfrastructureCondition.fail(state, ship_id)
	if modifiers.has(RESOURCE_SCARCITY):
		for resource_name in state["resources"]:
			state["resources"][resource_name] *= 0.5
	return state

## The sector table with this faction's stations swapped for the tier's. Every
## other faction keeps what it holds, so a rival that has spread out can leave
## fewer free sectors than the tier asks for.
static func starting_claims(claims: Dictionary, faction_id: String, tier: int) -> Dictionary:
	var start: Dictionary = TIERS[tier]
	var result := {}
	for slot_id in claims:
		if claims[slot_id]["faction_id"] != faction_id:
			result[slot_id] = claims[slot_id]

	var home_slot: String = SolarSystemState.HOME_SLOT_BY_FACTION[faction_id]
	var slots = [home_slot]
	for slot in SolarSystemState.sector_slots():
		# Nobody else's home, even if it isn't in the save.
		if not SolarSystemState.HOME_SLOT_BY_FACTION.values().has(slot["id"]) and not result.has(slot["id"]):
			slots.append(slot["id"])
	for slot_id in slots.slice(0, start["stations"]):
		result[slot_id] = SolarSystemState.new_claim(faction_id,
			SolarSystemState.home_station_name(faction_id) if slot_id == home_slot else SolarSystemState.outpost_name(faction_id, slot_id),
			start["biological"], start["silicon"])
	return result

## Replaces the faction's saved game. The old files are kept beside the new
## ones with a .bak ending, one game back. Ship designs and the shared cycle
## clock carry on.
static func start_new_game(faction_id: String, tier: int, modifiers: Array = []) -> void:
	FactionHomeBase.back_up(faction_id)
	SolarSystemState.back_up()
	FactionHomeBase.save_state(starting_home(faction_id, tier, modifiers))
	var world = SolarSystemState.load_state()
	world["claims"] = starting_claims(world["claims"], faction_id, tier)
	SolarSystemState.save_state(world)
	var names = modifiers.map(func(modifier): return MODIFIERS[modifier]["name"])
	SystemLog.log("New game at %s%s." % [title(tier), "" if names.is_empty() else " with " + ", ".join(names)])

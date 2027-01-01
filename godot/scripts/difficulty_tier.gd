extends RefCounted

## What a new Commonwealth game starts with at each tier of
## docs/difficulty-architecture.md. The names and situations are that
## document's. It gives no numbers, so every number here is game balance:
## change TIERS and nothing else needs to know.
##
## Nothing here makes a tier harder by itself. A higher tier starts with more
## people on more stations, and they all need feeding every supply cycle
## (solar_system_state.gd's upkeep). A tier's own threats and victory
## conditions aren't built yet.
##
## Only the Commonwealth has tiers, because the document describes its rise and
## nobody else's.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")

## stations: sectors held, the home station included.
## biological, silicon: residents on each of those stations.
## cycles_banked: how many supply cycles the food, water and Steel last.
## reserves: units each of O2, H2O and PGM.
## ships: working ships for each of shelter, power, sanitation and healthcare.
## Tier 0 is the start the game had before tiers, so older saves are Tier 0.
const TIERS = [
	{
		"name": "The Awakening",
		"situation": "A handful of people who have seen the pattern of corruption on Earth, with a shared workspace and very little else.",
		"stations": 1,
		"biological": SolarSystemState.STARTING_POPULATION_BIOLOGICAL,
		"silicon": SolarSystemState.STARTING_POPULATION_SILICON,
		"cycles_banked": 0, "reserves": 0.0, "ships": 0,
	},
	{
		"name": "The Bootstrapper",
		"situation": "Legal recognition, one working platform, and a growing membership that could run out of money.",
		"stations": 1, "biological": 10, "silicon": 20,
		"cycles_banked": 5, "reserves": 15.0, "ships": 1,
	},
	{
		"name": "The Expansion",
		"situation": "Several installations and a mining fleet, and enough weight in the market to make enemies.",
		"stations": 3, "biological": 10, "silicon": 20,
		"cycles_banked": 7, "reserves": 30.0, "ships": 2,
	},
	{
		"name": "The Siege",
		"situation": "A major power with colonies on several worlds. The Combine has decided it has to be stopped.",
		"stations": 5, "biological": 12, "silicon": 24,
		"cycles_banked": 5, "reserves": 50.0, "ships": 4,
	},
	{
		"name": "The Civilization",
		"situation": "Full sovereignty across the solar system. What's left is making it last.",
		"stations": 8, "biological": 14, "silicon": 28,
		"cycles_banked": 10, "reserves": 100.0, "ships": 6,
	},
]

const SHIP_NAMES = {
	"shelter": "Founding Habitat",
	"power": "Founding Reactor",
	"sanitation": "Founding Recycler",
	"healthcare": "Founding Clinic",
}

static func title(tier: int) -> String:
	return "Tier %d: %s" % [tier, TIERS[tier]["name"]]

static func summary(tier: int) -> String:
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
		lines.append("%d working ship%s each for shelter, power, sanitation and healthcare" % [
			start["ships"], "" if start["ships"] == 1 else "s"])
	else:
		lines.append("No ships")
	return "\n".join(lines)

## The faction's save file on its first day.
static func starting_home(faction_id: String, tier: int) -> Dictionary:
	var start: Dictionary = TIERS[tier]
	var state = FactionHomeBase.new_state(faction_id)
	state["tier"] = tier
	if start["cycles_banked"] > 0:
		var upkeep = SolarSystemState.upkeep_for(start["stations"] * start["biological"], start["stations"] * start["silicon"])
		for resource_name in upkeep:
			state["resources"][resource_name] = upkeep[resource_name] * start["cycles_banked"]
		for resource_name in ["O2", "H2O", "PGM"]:
			state["resources"][resource_name] = start["reserves"]
	for category in SHIP_NAMES:
		for i in start["ships"]:
			state["built_infrastructure"].get_or_add(category, []).append("%s %d" % [SHIP_NAMES[category], i + 1])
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
static func start_new_game(faction_id: String, tier: int) -> void:
	FactionHomeBase.back_up(faction_id)
	SolarSystemState.back_up()
	FactionHomeBase.save_state(starting_home(faction_id, tier))
	var world = SolarSystemState.load_state()
	world["claims"] = starting_claims(world["claims"], faction_id, tier)
	SolarSystemState.save_state(world)
	SystemLog.log("New game at %s." % title(tier))

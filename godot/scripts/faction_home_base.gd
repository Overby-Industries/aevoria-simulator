extends RefCounted

## Per-faction persistent save: banked commons resources and which levels
## a faction has completed. Lives at user://factions/<faction_id>.json --
## the same "plain JSON to user://" pattern AssemblyBlueprint's save file
## already uses (see assembly_bay.gd's _on_save_pressed), just keyed by
## faction instead of by ship. Only one faction exists today
## (aevoria_commonwealth, see level_catalog.gd) but every call here is
## already keyed by faction_id so more factions are just more callers,
## not a new system.
##
## No class_name, matching part_catalog.gd / theme_builder.gd's
## preload()-only convention.
##
## This stays local-only on purpose even if community voting/multiplayer
## gets built later -- it's personal ship/mining/resource progress, not
## shared Commonwealth state. See docs/MULTIPLAYER_ROADMAP.md for what
## *would* move to a shared Supabase backend (governance/voting) vs. what
## wouldn't (this file).

const DIR = "user://factions"

## The HUD panel that shows what is banked (vci_commons_panel.gd).
const COMMONS_PANEL_GROUP := "vci_commons_panel"

## Amounts closer than this are the same amount. Sums of fractions, 6 people x
## 0.4 Food for one, don't come back from a save file exactly, so without it a
## faction holding just what it needs counts as a hair short.
const ROUNDING := 0.000001

## Whether `resources` holds `amount` of a resource.
static func holds(resources: Dictionary, resource_name: String, amount: float) -> bool:
	return float(resources.get(resource_name, 0.0)) > amount - ROUNDING

## Whether `resources` holds everything `cost` asks for.
static func covers(resources: Dictionary, cost: Dictionary) -> bool:
	for resource_name in cost:
		if not holds(resources, resource_name, float(cost[resource_name])):
			return false
	return true

## What's left after taking one amount from another, with a sliver counted as
## nothing.
static func settle(amount: float) -> float:
	return 0.0 if absf(amount) < ROUNDING else amount

## An amount for the screen: one decimal, but a small amount that is really
## there never reads as "0.0".
static func amount_text(amount: float) -> String:
	amount = settle(amount)
	if amount > 0.0 and amount < 0.05:
		return "%.2f" % maxf(amount, 0.01)
	return "%.1f" % amount

static func _path(faction_id: String) -> String:
	return "%s/%s.json" % [DIR, faction_id]

static func new_state(faction_id: String) -> Dictionary:
	return {"faction_id": faction_id, "tier": 0, "modifiers": [], "resources": {}, "completed_levels": [], "built_infrastructure": {}, "infrastructure_condition": {}, "swarms": {}, "greenhouse": {}, "supply_debt": 0.0, "steady_days": 0, "steady_goal_met": false, "results": {}, "first_contact": {}}

static func has_save(faction_id: String) -> bool:
	return FileAccess.file_exists(_path(faction_id))

## Keeps a copy of the save beside it, replacing the last copy.
static func back_up(faction_id: String) -> void:
	if has_save(faction_id):
		DirAccess.copy_absolute(_path(faction_id), _path(faction_id) + ".bak")

static func load_state(faction_id: String) -> Dictionary:
	var path = _path(faction_id)
	if not FileAccess.file_exists(path):
		return new_state(faction_id)
	var file = FileAccess.open(path, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return new_state(faction_id)
	# Which difficulty tier this game started at (difficulty_tier.gd). JSON
	# gives it back as a float.
	parsed["tier"] = int(parsed.get("tier", 0))
	parsed["modifiers"] = parsed.get("modifiers", [])
	parsed["resources"] = parsed.get("resources", {})
	parsed["completed_levels"] = parsed.get("completed_levels", [])
	parsed["built_infrastructure"] = parsed.get("built_infrastructure", {})
	# {ship_id: {"state": int, "failures": int}} in VitalServiceUnit's terms;
	# a ship with no entry has never failed (infrastructure_condition.gd).
	parsed["infrastructure_condition"] = parsed.get("infrastructure_condition", {})
	parsed["swarms"] = parsed.get("swarms", {})
	# The farm in the Greenhouse Bay, in FarmBay.get_state()'s terms; empty
	# until the faction first goes there (greenhouse_supplies.gd).
	parsed["greenhouse"] = parsed.get("greenhouse", {})
	# PGM owed to the Commonwealth for food and water (supply_trade.gd).
	parsed["supply_debt"] = float(parsed.get("supply_debt", 0.0))
	parsed["steady_days"] = int(parsed.get("steady_days", 0))
	parsed["steady_goal_met"] = parsed.get("steady_goal_met", false)
	# {level_id: [result, ...]} in RESULTS' terms (lasting_results.gd). A save
	# from before that has none, so its finished levels left nothing behind.
	parsed["results"] = parsed.get("results", {})
	# Empty unless the game was started with First Contact (first_contact.gd).
	parsed["first_contact"] = parsed.get("first_contact", {})
	return parsed

static func save_state(state: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file = FileAccess.open(_path(state["faction_id"]), FileAccess.WRITE)
	file.store_string(JSON.stringify(state))
	file.close()
	# At the end of the frame, and once however many saves it had.
	var tree = Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group_flags(SceneTree.GROUP_CALL_DEFERRED | SceneTree.GROUP_CALL_UNIQUE, COMMONS_PANEL_GROUP, "refresh")

## Condition of each AI miner swarm, {name: {"state": int, "rest_remaining":
## int}} in MinerSwarm's terms (swarm_rotation.gd writes it, vci_tracker.gd
## reads it back). Empty until the faction has run a swarm.
static func save_swarms(faction_id: String, swarms: Dictionary) -> void:
	var state = load_state(faction_id)
	state["swarms"] = swarms
	save_state(state)

static func mark_level_complete(faction_id: String, level_id: String) -> void:
	var state = load_state(faction_id)
	if not state["completed_levels"].has(level_id):
		state["completed_levels"].append(level_id)
	save_state(state)

static func is_level_complete(faction_id: String, level_id: String) -> bool:
	return load_state(faction_id)["completed_levels"].has(level_id)

static func add_resource(faction_id: String, resource_name: String, amount: float) -> void:
	var state = load_state(faction_id)
	state["resources"][resource_name] = float(state["resources"].get(resource_name, 0.0)) + amount
	save_state(state)

## Returns false (no state change) if the faction doesn't have enough
## banked -- callers gate their action on this rather than letting the
## commons go negative.
static func spend_resource(faction_id: String, resource_name: String, amount: float) -> bool:
	var state = load_state(faction_id)
	if not holds(state["resources"], resource_name, amount):
		return false
	state["resources"][resource_name] = settle(float(state["resources"].get(resource_name, 0.0)) - amount)
	save_state(state)
	return true

## Records that a distinct ship/structure (identified by ship_id) provides
## a given infrastructure category ("shelter", "power", etc. -- see
## assembly_bay.gd's _on_save_pressed and vci_tracker.gd, which reads this
## back via count_built()). Deduped by ship_id so re-saving the same ship
## repeatedly doesn't inflate the count -- this counts distinct
## constructed units, not save events.
static func mark_infrastructure_built(faction_id: String, category: String, ship_id: String) -> void:
	var state = load_state(faction_id)
	var built: Array = state["built_infrastructure"].get(category, [])
	if not built.has(ship_id):
		built.append(ship_id)
	state["built_infrastructure"][category] = built
	save_state(state)

static func count_built(faction_id: String, category: String) -> int:
	var state = load_state(faction_id)
	var built: Array = state["built_infrastructure"].get(category, [])
	return built.size()

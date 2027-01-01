extends RefCounted

## What each difficulty tier starts with, and the New Game window. Works on
## dictionaries only: start_new_game() is the one thing that writes a save, so
## it isn't called here.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const InfrastructureCondition = preload("res://scripts/infrastructure_condition.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")
const TierPicker = preload("res://scripts/tier_picker.gd")
const VCITracker = preload("res://scripts/vci_tracker.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH

var runner

func _stations(claims: Dictionary, faction_id: String) -> Array:
	return claims.values().filter(func(claim): return claim["faction_id"] == faction_id)

## Games from before tiers have none saved and read as Tier 0, so Tier 0 has to
## be the start they really had.
func test_tier_zero_is_the_old_start() -> void:
	runner.check_equal(DifficultyTier.starting_home(US, 0), FactionHomeBase.new_state(US), "save")
	var claims: Dictionary = SolarSystemState._default_state()["claims"]
	runner.check_equal(DifficultyTier.starting_claims(claims, US, 0), claims, "stations")

func test_each_tier_starts_as_it_says() -> void:
	var claims: Dictionary = SolarSystemState._default_state()["claims"]
	for tier in DifficultyTier.TIERS.size():
		var start: Dictionary = DifficultyTier.TIERS[tier]
		var home = DifficultyTier.starting_home(US, tier)
		runner.check_equal(home["tier"], tier, "tier saved")
		for category in VCITracker.BUILT_TARGETS:
			runner.check_equal(InfrastructureCondition.count_working(home, category), start["ships"], "tier %d %s" % [tier, category])

		var ours = _stations(DifficultyTier.starting_claims(claims, US, tier), US)
		runner.check_equal(ours.size(), start["stations"], "tier %d stations" % tier)
		var biological = 0
		var silicon = 0
		for claim in ours:
			biological += claim["population_biological"]
			silicon += claim["population_silicon"]
		var upkeep = SolarSystemState.upkeep_for(biological, silicon)
		for resource_name in upkeep:
			runner.check(is_equal_approx(home["resources"].get(resource_name, 0.0), upkeep[resource_name] * start["cycles_banked"]),
				"tier %d has %d days of %s" % [tier, start["cycles_banked"], resource_name])

func test_higher_tiers_cost_more_to_run() -> void:
	var last = 0.0
	for start in DifficultyTier.TIERS:
		var steel: float = SolarSystemState.upkeep_for(start["stations"] * start["biological"], start["stations"] * start["silicon"])["Steel"]
		runner.check(steel > last, "%s needs more Steel a day than the tier before" % start["name"])
		last = steel

## A new game swaps our stations and leaves the rivals' alone.
func test_rivals_keep_their_stations() -> void:
	var claims: Dictionary = SolarSystemState._default_state()["claims"]
	claims["sector_1"] = SolarSystemState.new_claim(LevelCatalog.OLIGARCH_COMBINE, "rival", 2, 5)
	claims["sector_7"] = SolarSystemState.new_claim(US, "ours", 2, 5)
	var before = claims.duplicate(true)
	var after = DifficultyTier.starting_claims(claims, US, 4)
	runner.check_equal(claims, before, "the old table isn't touched")
	for slot_id in claims:
		if claims[slot_id]["faction_id"] != US:
			runner.check_equal(after[slot_id], claims[slot_id], "%s stays" % slot_id)
	runner.check_equal(_stations(after, US).size(), 8, "our stations")
	runner.check_equal(_stations(DifficultyTier.starting_claims(claims, US, 0), US).size(), 1, "the old outpost goes")

	for slot in SolarSystemState.sector_slots():
		if slot["id"] != "sector_0":
			claims[slot["id"]] = SolarSystemState.new_claim(LevelCatalog.NOMAD_FLOTILLA, "rival", 2, 5)
	runner.check_equal(_stations(DifficultyTier.starting_claims(claims, US, 4), US).size(), 1, "home is left when every sector is taken")

func _open(replaces_save: bool, picks: Array) -> Node:
	var picker = TierPicker.new()
	picker.replaces_save = replaces_save
	picker.picked.connect(func(tier): picks.append(tier))
	runner.add_child(picker)
	return picker

func test_picker_asks_before_replacing_a_game() -> void:
	var picks: Array = []
	var picker = _open(true, picks)
	picker._tier_buttons[3].pressed.emit()
	picker._start_button.pressed.emit()
	runner.check_equal(picks, [], "one press doesn't replace the game")
	picker._back_button.pressed.emit()
	picker._start_button.pressed.emit()
	runner.check_equal(picks, [], "going back means asking again")
	# Changing the tier while it's asking isn't a yes to the new tier.
	picker._tier_buttons[2].pressed.emit()
	picker._start_button.pressed.emit()
	runner.check_equal(picks, [], "a new tier is asked about again")
	picker._start_button.pressed.emit()
	runner.check_equal(picks, [2], "the second press starts it")
	picker.queue_free()
	await runner.get_tree().process_frame

func test_picker_starts_a_first_game_at_once() -> void:
	var picks: Array = []
	var picker = _open(false, picks)
	picker._tier_buttons[4].pressed.emit()
	picker._start_button.pressed.emit()
	runner.check_equal(picks, [4], "no game to replace")
	picker._back_button.pressed.emit()
	await runner.get_tree().process_frame
	runner.check(not is_instance_valid(picker), "cancel closes it")

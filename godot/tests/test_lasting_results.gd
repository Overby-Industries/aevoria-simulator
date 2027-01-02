extends RefCounted

## What a finished level leaves behind (lasting_results.gd): in the save, on
## the supply cycle and on screen. The levels are played by the presses of
## their own test files. The saves written here are the sandbox's.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH
const ASSEMBLY = "governance_fourteen_days"

var runner

func _suite(path: String) -> RefCounted:
	var suite = load(path).new()
	suite.runner = runner
	return suite

func _state(results: Dictionary, resources: Dictionary = {}) -> Dictionary:
	var state = FactionHomeBase.new_state(US)
	state["results"] = results
	state["resources"] = resources
	return state

# --- the table ------------------------------------------------------------------------

func test_every_result_belongs_to_a_level() -> void:
	var levels = LevelCatalog.build_levels().map(func(level): return level["id"])
	for level_id in LastingResults.RESULTS:
		runner.check(level_id in levels, "%s is a level" % level_id)
		for result in LastingResults.RESULTS[level_id].values():
			runner.check(result["text"].ends_with(".") and not result["daily"].is_empty(), "'%s' does something" % result["text"])

## Otherwise somebody could decide well once and then reach the fourteen steady
## days by waiting.
func test_nobody_can_live_off_their_decisions() -> void:
	var best := {}
	for level in LastingResults.RESULTS.values():
		for result in level.values():
			for resource_name in result["daily"]:
				best[resource_name] = best.get(resource_name, 0.0) + maxf(0.0, result["daily"][resource_name])
	runner.check_equal(best["Food"], 0.0, "nothing brings in Food")
	var upkeep = SolarSystemState.upkeep_for(SolarSystemState.STARTING_POPULATION_BIOLOGICAL, SolarSystemState.STARTING_POPULATION_SILICON)
	for resource_name in upkeep:
		runner.check(best[resource_name] < upkeep[resource_name], "the smallest station still has to make %s" % resource_name)

# --- the save -------------------------------------------------------------------------

func test_an_older_save_still_loads() -> void:
	var old = _state({}, {"PGM": 7.0})
	old["completed_levels"] = [ASSEMBLY]
	old.erase("results")
	FactionHomeBase.save_state(old)
	var state = FactionHomeBase.load_state(US)
	runner.check_equal(state["results"], {}, "no results")
	runner.check_equal([state["completed_levels"], state["resources"]["PGM"]], [[ASSEMBLY], 7.0], "and nothing lost")
	runner.check_equal(LastingResults.daily(state), {}, "nothing changes each cycle")
	runner.check(not LastingResults.is_recorded(state, ASSEMBLY), "the level can still leave something behind")

func test_finishing_again_replaces() -> void:
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))
	for results in [["tunnel", "no_cap"], ["tunnel"]]:
		LevelContext.start_level(ASSEMBLY, US)
		LevelContext.finish_current_level({"CompliancePoints": 10.0}, results)
		var state = FactionHomeBase.load_state(US)
		runner.check_equal(state["results"], {ASSEMBLY: results}, "what the last time left behind")
	var state = FactionHomeBase.load_state(US)
	runner.check_equal([state["completed_levels"], state["resources"]["CompliancePoints"]], [[ASSEMBLY], 20.0], "done once, rewarded twice as before")
	runner.check_equal(LastingResults.daily(state), {"PGM": 2.0}, "the cap took the bills away")

	LevelContext.start_level("governance_first_violation", US)
	LevelContext.finish_current_level({})
	runner.check_equal(FactionHomeBase.load_state(US)["results"].keys(), [ASSEMBLY], "a level with nothing to decide leaves nothing")
	runner.check_equal(DifficultyTier.starting_home(US, 2)["results"], {}, "a new game starts clean")

func test_unknown_results_are_skipped() -> void:
	var state = _state({ASSEMBLY: ["tunnel", "a later version's"], "a later level": ["thing"]})
	runner.check_equal(LastingResults.daily(state), {"PGM": 2.0}, "only the known one counts")

# --- the supply cycle -----------------------------------------------------------------

func test_a_loss_never_leaves_a_debt() -> void:
	var state = _state({ASSEMBLY: ["tunnel", "no_power"]}, {"Food": 0.2, "PGM": 1.0})
	runner.check_equal(LastingResults.next_cycle(state), {"Food": 0.0, "PGM": 3.0}, "down to nothing and no further")
	runner.check_equal(state["resources"], {"Food": 0.2, "PGM": 1.0}, "asking changes nothing")
	state["resources"] = {}
	runner.check_equal(LastingResults.next_cycle(state), {"PGM": 2.0}, "nothing to lose")

func _set_back(days: int) -> void:
	var world = SolarSystemState.load_state()
	world["last_cycle_time"] = Time.get_unix_time_from_system() - (days + 0.5) * SolarSystemState.SECONDS_PER_CYCLE
	SolarSystemState.save_state(world)

func test_the_supply_cycle_feels_them() -> void:
	var upkeep = SolarSystemState.upkeep_cost(US)
	# A Steel short of two cycles' upkeep, which the company town brings in.
	var banked = {"Food": upkeep["Food"] * 2, "Potable Water": upkeep["Potable Water"] * 2, "Steel": upkeep["Steel"] * 2 - 1.0}
	for results in [{}, {"governance_day_one": ["town"]}]:
		FactionHomeBase.save_state(_state(results, banked.duplicate()))
		_set_back(2)
		var done = SolarSystemState.process_due_cycles(US)
		runner.check_equal([done["cycles_run"], done["shortfalls"].size()], [2, 1 if results.is_empty() else 0], "with %s" % results)
	runner.check(absf(FactionHomeBase.load_state(US)["resources"]["Steel"] - 1.0) < 0.001, "two in, two cycles paid, one left")

	# Only who made the decisions gets what they bring.
	FactionHomeBase.save_state(FactionHomeBase.new_state(LevelCatalog.NOMAD_FLOTILLA))
	_set_back(1)
	SolarSystemState.process_due_cycles(LevelCatalog.NOMAD_FLOTILLA)
	runner.check_equal(FactionHomeBase.load_state(LevelCatalog.NOMAD_FLOTILLA)["resources"], {}, "nothing for the Flotilla")

# --- what each level hands over -------------------------------------------------------

func test_day_one() -> void:
	var suite = _suite("res://tests/test_founding.gd")
	var level = await suite._open()
	level._tutorial.close()
	for crews in suite.FASTEST:
		suite._run(level, crews)
	suite._press(level, level._buttons["vote"], "vote")
	suite._press(level, level._buttons["hand_over"], "hand over")
	runner.check_equal(level.results(), ["town"], "only who said yes")
	level._said_yes[level.CAPITAL] = true
	level._said_yes[level.TOWN] = false
	runner.check_equal(level.results(), ["capital"], "the other way round")
	await suite._close(level)

func test_the_councils_proposals() -> void:
	for row in [["res://tests/test_shortage.gd", ["foundry", "route", "depot", "pools", "keep", "keep"], "recycler"],
			["res://tests/test_misinformation.gd", ["poison", "log", "sabotage", "tests", "service", "alert"], "calendar"]]:
		var suite = _suite(row[0])
		var level = await suite._open()
		suite._press(level, row[1] + ["publish", "review"])
		runner.check(suite._can_press(level, "finish"), "'%s' can be left out" % row[2])
		runner.check_equal(level.results(), [], "without the proposal")
		level._start()
		suite._press(level, row[1] + [row[2], "publish", "review"])
		runner.check(suite._can_press(level, "finish"), "'%s' is proposed" % row[2])
		runner.check_equal(level.results(), [row[2]], "with it")
		await suite._close(level)

func test_the_text_of_the_law() -> void:
	var suite = _suite("res://tests/test_general_assembly.gd")
	var both = ["amend", "wait", "wait"]
	for row in [[[suite.SILICON, suite.GROWERS, suite.BUDGET, "rest", "power", "cost"] + both, ["tunnel"]],
			[[suite.SILICON, suite.GROWERS, "rest", "power"] + both, ["tunnel", "no_cap"]],
			[[suite.SILICON, suite.BUDGET, "rest", "cost"] + both, ["tunnel", "no_power"]],
			# Without the swarms' votes it takes the dock's, while the Court reads.
			[[suite.GROWERS, suite.BUDGET, "power", "cost", "amend", suite.DOCK, "survey", "wait"], ["tunnel", "no_rest"]]]:
		var level = await suite._open_level()
		suite._press(level, row[0])
		suite._press(level, ["vote", "effect"])
		runner.check(suite._can_press(level._buttons["finish"]), "it becomes law: %s" % [row[1]])
		runner.check_equal(level.results(), row[1], "what the text leaves out")
		await suite._close(level)

func test_the_loan_and_the_relay() -> void:
	var suite = _suite("res://tests/test_fine_print.gd")
	var level = await suite._open()
	suite._press(level, suite.MEMBERS_LOAN + ["refinery", "close", "supplier", "close", "probe", "close", "members", "close"])
	runner.check_equal(level.results(), ["refinery"], "The Fine Print")
	await suite._close(level)

	suite = _suite("res://tests/test_signals.gd")
	level = await suite._open()
	level._tutorial.close()
	runner.check_equal(level.results(), [], "the radar still shares a relay")
	suite._play(level, suite.GOOD_TOUR)
	runner.check(level.won(), "a tour that wins")
	runner.check_equal(level.results(), ["own_relay"], "Crossed Signals")
	await suite._close(level)

# --- the screen -------------------------------------------------------------------------

func _all_text(node: Node) -> String:
	var text := ""
	for label in node.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			text += label.text + "\n"
	return text

func test_it_shows() -> void:
	var state = _state({ASSEMBLY: ["tunnel", "no_power"], "governance_seventy_two_hours": []}, {"PGM": 5.0})
	FactionHomeBase.save_state(state)
	var hub = load("res://scenes/LevelSelect.tscn").instantiate()
	runner.add_child(hub)
	await runner.get_tree().process_frame
	var text = _all_text(hub)
	for line in ["The tunnel is open again, and the crews bring in its ore. (+2.0 PGM each cycle)", "(-0.5 Food each cycle)",
			"You decided nothing here that lasts.", "What you decide here lasts.", "Your decisions each cycle: -0.5 Food, +2.0 PGM"]:
		runner.check(text.contains(line), "'%s' is on Level Select" % line)
	hub.queue_free()
	await runner.get_tree().process_frame
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))

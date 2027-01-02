extends RefCounted

## What a finished level leaves behind (lasting_results.gd): in the save, on
## the supply cycle and on screen. The levels are played by the presses of
## their own test files. The saves written here are the sandbox's.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const FirstContact = preload("res://scripts/first_contact.gd")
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
		runner.check(level_id in levels or level_id == FirstContact.ID, "%s is a level, or the modifier that asks questions" % level_id)
		for result in LastingResults.RESULTS[level_id]:
			var entry: Dictionary = LastingResults.RESULTS[level_id][result]
			var linked = LastingResults.LINKS.values().any(func(links): return links.has(result) and links[result]["from"] == level_id)
			runner.check(entry["text"].ends_with(".") and (linked or entry.has("daily") or entry.has("trust")), "'%s' does something" % entry["text"])
	for level_id in LastingResults.LINKS:
		runner.check(level_id in levels, "%s is a level" % level_id)
		for result in LastingResults.LINKS[level_id]:
			var from: String = LastingResults.LINKS[level_id][result]["from"]
			runner.check(LastingResults.RESULTS[from].has(result), "%s leaves '%s' behind" % [from, result])

## Otherwise somebody could decide well once and then reach the fourteen steady
## days by waiting.
func test_nobody_can_live_off_their_decisions() -> void:
	var best := {}
	for level in LastingResults.RESULTS.values():
		for result in level.values():
			for resource_name in result.get("daily", {}):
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
	runner.check_equal(level.results(), ["town", "clean"], "only who said yes")
	level._said_yes[level.CAPITAL] = true
	level._said_yes[level.TOWN] = false
	runner.check_equal(level.results(), ["capital", "clean"], "the other way round")
	await suite._close(level)

func test_the_councils_proposals() -> void:
	for row in [["res://tests/test_shortage.gd", ["foundry", "route", "depot", "pools", "keep", "keep"], "recycler"],
			["res://tests/test_crisis.gd", ["isolate", "power", "drones", "drones", "drones", "stand_down"], "repair"],
			["res://tests/test_misinformation.gd", ["poison", "log", "sabotage", "tests", "service", "alert"], "calendar"]]:
		var suite = _suite(row[0])
		var level = await suite._open()
		suite._press(level, row[1] + ["publish", "review"])
		runner.check(suite._can_press(level, "finish"), "'%s' can be left out" % row[2])
		runner.check_equal(level.results(), ["clean"], "without the proposal")
		level._start()
		suite._press(level, row[1] + [row[2], "publish", "review"])
		runner.check(suite._can_press(level, "finish"), "'%s' is proposed" % row[2])
		runner.check_equal(level.results(), [row[2], "clean"], "with it")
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
		runner.check_equal(level.results(), row[1] + ["clean"], "what the text leaves out")
		await suite._close(level)

func test_the_loan_and_the_relay() -> void:
	var suite = _suite("res://tests/test_fine_print.gd")
	var level = await suite._open()
	suite._press(level, suite.MEMBERS_LOAN + ["refinery", "close", "supplier", "close", "probe", "close", "members", "close"])
	runner.check_equal(level.results(), ["refinery", "supplier", "clean"], "The Fine Print")
	await suite._close(level)

	suite = _suite("res://tests/test_signals.gd")
	level = await suite._open()
	level._tutorial.close()
	runner.check_equal(level.results(), ["clean"], "the radar still shares a relay")
	suite._play(level, suite.GOOD_TOUR)
	runner.check(level.won(), "a tour that wins")
	runner.check_equal(level.results(), ["own_relay", "clean"], "Crossed Signals")
	await suite._close(level)

func test_conduct() -> void:
	for row in [["DecommissionLevel", "governance_graceful_decommissioning"], ["DrawLevel", "governance_drawn_by_lot"],
			["HousekeepingLevel", "governance_only_housekeeping"], ["SiegeLevel", "governance_until_its_over"], ["QuietYearsLevel", "governance_quiet_years"]]:
		runner.check(LastingResults.can_last(row[1]), "%s leaves something behind" % row[1])
		var level = load("res://scenes/%s.tscn" % row[0]).instantiate()
		runner.add_child(level)
		await runner.get_tree().process_frame
		runner.check_equal(level.results(), ["clean"], "%s, nothing asked" % row[0])
		level.queue_free()
		await runner.get_tree().process_frame
	var suite = _suite("res://tests/test_shortage.gd")
	var level = await suite._open()
	suite._press(level, ["vote"])
	runner.check_equal(level.results(), ["asked"], "asked for one")
	await suite._close(level)

# --- trust --------------------------------------------------------------------------------

func _levels() -> Array:
	return LastingResults.RESULTS.keys().filter(func(id): return id != FirstContact.ID)

## The first `count` levels, all finished with this conduct.
func _conduct(count: int, conduct: String) -> Dictionary:
	var results := {}
	for level_id in _levels().slice(0, count):
		results[level_id] = [conduct]
	return results

func test_trust() -> void:
	runner.check_equal(LastingResults.trust(_state({})), 50, "where it starts, and where an older save is")
	runner.check_equal(LastingResults.trust(_state(_conduct(2, "clean"))), 58, "two levels without a shortcut")
	runner.check_equal(LastingResults.trust(_state({"governance_day_one": ["town", "promise", "asked"]})), 44, "a promise taken back, and a shortcut")
	for conduct in ["clean", "asked"]:
		var all = LastingResults.trust(_state(_conduct(_levels().size(), conduct)))
		runner.check(all > 0 and all < 100, "no level is without effect, even the last: %d" % all)

# --- from one level to another -----------------------------------------------------------

func _start_with(level: Node, results: Dictionary) -> void:
	level._past = _state(results)
	level._start()

## How many orders of the six steps win everybody back.
func _orders_that_work(suite: RefCounted, level: Node) -> int:
	var wins := 0
	var orders: Array = [""]
	while not orders.is_empty():
		var order: String = orders.pop_back()
		level._start()
		for letter in order:
			level._buttons[suite.STEPS[letter]].pressed.emit()
		if level._sitting():
			for letter in suite.STEPS:
				if suite._can_press(level, suite.STEPS[letter]):
					orders.append(order + letter)
		elif level.everyone_drinks():
			wins += 1
	return wins

func test_trust_decides_who_believes_what() -> void:
	var suite = _suite("res://tests/test_misinformation.gd")
	var level = await suite._open()
	# Trust of 38, 50, 62 and 98.
	for row in [[6, "asked", 85, 6], [0, "", 80, 14], [3, "clean", 75, 18], [12, "clean", 55, 32]]:
		_start_with(level, _conduct(row[0], row[1]))
		runner.check_equal(level._refusing, row[2], "citizens who believe the reports after %d %s levels" % [row[0], row[1]])
		runner.check_equal(_orders_that_work(suite, level), row[3], "orders that work then")
	await suite._close(level)

	suite = _suite("res://tests/test_siege.gd")
	level = await suite._open()
	for row in [[6, "asked", 4], [0, "", 3], [4, "clean", 3], [5, "clean", 2]]:
		_start_with(level, _conduct(row[0], row[1]))
		runner.check_equal(level._work_days("rumor"), row[2], "days for the rumor after %d %s levels" % [row[0], row[1]])
	runner.check_equal(level._work_days("key"), 2, "nothing else changes")
	await suite._close(level)

## The Assembly has time for a fourth hearing if the Court got the repair early.
func test_the_head_start() -> void:
	var suite = _suite("res://tests/test_general_assembly.gd")
	for row in [[{}, "too late"], [{"governance_forty_eight_hours": ["repair"]}, "vote on day 40)"]]:
		var level = await suite._open_level()
		_start_with(level, row[0])
		suite._press(level, [suite.GROWERS, suite.SILICON, suite.BUDGET, suite.DOCK, "rest", "power", "cost"])
		runner.check(level._buttons["amend"].text.contains(row[1]), "four hearings: %s" % level._buttons["amend"].text)
		if not row[0].is_empty():
			suite._press(level, ["amend", "survey", "wait", "wait", "vote"])
			runner.check_equal(level._assembly.get_tally()["yes"], 225, "everybody but the guild")
			runner.check(level._status_label.text.contains("day 42 of 42"), "in the last days: %s" % level._status_label.text)
		await suite._close(level)

func test_the_spare_filters() -> void:
	var suite = _suite("res://tests/test_siege.gd")
	var level = await suite._open()
	level._tutorial.close()
	for row in [[{}, 15], [{"governance_fine_print": ["supplier"]}, 18]]:
		_start_with(level, row[0])
		runner.check(level._work_buttons["filters"].text.contains("Water to day %d" % row[1]), "the button: %s" % level._work_buttons["filters"].text)
		suite._press(level, ["name harbor", "power", "drones"])
		while not level._lost:
			suite._press(level, ["power" if level._dark() else ("key" if not "key" in level._done else "wait")])
		suite._says(level, "gives out on day %d" % row[1])
	await suite._close(level)

## Same checks as test_every_way_through_the_year(), with less money about.
func test_the_towns_money() -> void:
	var suite = _suite("res://tests/test_treasury_vote.gd")
	runner.check_equal(suite.Level.COMBINE_FUNDS, 350, "what it has by itself")
	suite.funds = suite.Level.FUNDS_WITHOUT_TOWN
	runner.check_equal(suite.ways_to_win(), 129, "patterns that win, and it was 109")
	var level = await suite._open_level()
	level._past = _state({})
	runner.check_equal(level._combine_funds(), 350, "before Day One")
	level._past = _state({"governance_day_one": ["capital"]})
	runner.check_equal(level._combine_funds(), 350, "without the town")
	level._past = _state({"governance_day_one": ["town"]})
	runner.check_equal(level._combine_funds(), 300, "with it")
	await suite._close(level)

## The longest opening text has to fit above the system log in the smallest
## window.
func test_the_openings_fit() -> void:
	var all = {"governance_day_one": ["town"], "governance_forty_eight_hours": ["repair"], "governance_fine_print": ["supplier", "clean"]}
	FactionHomeBase.save_state(_state(all))
	LevelContext.start_level("any", US)
	for scene in ["TreasuryVoteLevel", "GeneralAssemblyLevel", "SiegeLevel", "MisinformationLevel"]:
		var level = load("res://scenes/%s.tscn" % scene).instantiate()
		runner.add_child(level)
		if "_tutorial" in level:
			level._tutorial.close()
		for i in 3:
			await runner.get_tree().process_frame
		var label: Label = level._result_label
		runner.check(label.text.contains("From ") or label.text.contains("Trust is"), "%s says so: %s" % [scene, label.text])
		var panel: Control = label
		while not (panel is PanelContainer):
			panel = panel.get_parent()
		var bottom: float = panel.get_global_rect().position.y + panel.get_combined_minimum_size().y
		runner.check(bottom <= 675.0, "%s ends at %d" % [scene, bottom])
		level.queue_free()
		await runner.get_tree().process_frame
	LevelContext.start_level("", "")
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))

# --- the screen -------------------------------------------------------------------------

func _all_text(node: Node) -> String:
	var text := ""
	for label in node.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			text += label.text + "\n"
	return text

func test_it_shows() -> void:
	var state = _state({ASSEMBLY: ["tunnel", "no_power"], "governance_forty_eight_hours": ["repair", "asked"]}, {"PGM": 5.0})
	FactionHomeBase.save_state(state)
	var hub = load("res://scenes/LevelSelect.tscn").instantiate()
	runner.add_child(hub)
	await runner.get_tree().process_frame
	var text = _all_text(hub)
	for line in ["The tunnel is open again, and the crews bring in its ore. (+2.0 PGM each cycle)", "(-0.5 Food each cycle)",
			"The public record shows a shortcut that you asked for. (-2 trust)", "What you decide here lasts.",
			"From Forty-Eight Hours: the Court got the repair early", "Trust is 48 of 100, and it sets how many believe",
			"Your decisions each cycle: -0.5 Food, +2.0 PGM", "Trust in the institutions: 48 of 100"]:
		runner.check(text.contains(line), "'%s' is on Level Select" % line)
	hub.queue_free()
	await runner.get_tree().process_frame
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))

extends RefCounted

## The modifiers that change how levels play (modifiers.gd): each does what the
## New Game window says, and every level can still be won with it. The ones that
## only change the start are in test_difficulty_tiers.gd. The levels are played
## by the presses of their own test files.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const Modifiers = preload("res://scripts/modifiers.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH
const HARDER = [Modifiers.HOSTILE_START, Modifiers.INTERNAL_DISSENT, Modifiers.ACCELERATED_THREATS]

var runner

func _suite(path: String) -> RefCounted:
	var suite = load(path).new()
	suite.runner = runner
	return suite

func _game(modifiers: Array, results: Dictionary = {}) -> Dictionary:
	var state = DifficultyTier.starting_home(US, 0, modifiers)
	state["results"] = results
	return state

func _start_with(level: Node, modifiers: Array) -> void:
	level._past = _game(modifiers)
	level._start()

## The first `count` levels, finished without a shortcut.
func _clean(count: int) -> Dictionary:
	var results := {}
	for level_id in LastingResults.RESULTS.keys().slice(0, count):
		results[level_id] = ["clean"]
	return results

func test_every_link_names_a_level_and_a_modifier() -> void:
	var levels = LevelCatalog.build_levels().map(func(level): return level["id"])
	for level_id in LastingResults.MODIFIER_LINKS:
		runner.check(level_id in levels, "%s is a level" % level_id)
		for modifier in LastingResults.MODIFIER_LINKS[level_id]:
			runner.check(Modifiers.ALL.has(modifier), "%s is a modifier" % modifier)
	for modifier in HARDER:
		runner.check(LastingResults.MODIFIER_LINKS.values().any(func(links): return links.has(modifier)), "%s changes a level" % modifier)

# --- hostile start -----------------------------------------------------------------------

func test_hostile_until_trusted() -> void:
	var state = _game([Modifiers.HOSTILE_START])
	runner.check(LastingResults.hostile(state), "from the start")
	runner.check(not LastingResults.hostile(_game([])), "only with the modifier")
	runner.check_equal(LastingResults.daily(state), {"PGM": -1.0, "Steel": -0.5}, "what it costs each cycle")
	runner.check_equal(LastingResults.next_cycle(state), {}, "and it takes nothing from nobody")
	runner.check(LastingResults.daily_text(state)[0].contains("until trust is %d" % LastingResults.TRUST_TO_BE_ACCEPTED), "the panel says until when")
	runner.check(Modifiers.ALL[Modifiers.HOSTILE_START]["effect"].contains("reaches %d" % LastingResults.TRUST_TO_BE_ACCEPTED), "and so does the New Game window")
	state["results"] = _clean(3)
	runner.check(LastingResults.hostile(state), "a trust of 62 isn't enough")
	state["results"] = _clean(4)
	runner.check(not LastingResults.hostile(state), "66 is")
	runner.check_equal(LastingResults.daily(state), {}, "and the ports open")
	runner.check_equal(LastingResults.links_text(state, "governance_day_one"), [], "nothing left to say on the card")
	# Even the worst start can get there.
	runner.check(not LastingResults.hostile(_game(HARDER, _clean(LastingResults.RESULTS.size()))), "with Internal Dissent too")

func test_hostile_day_one() -> void:
	var suite = _suite("res://tests/test_founding.gd")
	var level = await suite._open()
	level._tutorial.close()
	_start_with(level, [Modifiers.HOSTILE_START])
	runner.check_equal(level._reading, [0, 5, 6, 7, 8, 0], "one more crew day for each place that wants to hear the Code")
	suite._says(level, "Hostile Start")
	for crews in HOSTILE_DAYS:
		suite._run(level, crews)
	suite._press(level, level._buttons["vote"], "vote")
	runner.check(level._governing(), "it can be won: %s" % level._result_label.text)
	level._start()
	runner.check_equal(level._reading, [0, 5, 6, 7, 8, 0], "the same on another try")
	await suite._close(level)

const HOSTILE_DAYS = ["000101", "200000", "200000", "010200", "010200", "010200", "010200", "001200", "002002", "002002", "002020", "002020", "002020"]

# --- internal dissent ----------------------------------------------------------------------

func test_dissent_moves_people_and_not_votes() -> void:
	runner.check_equal(LastingResults.trust(_game([Modifiers.INTERNAL_DISSENT])), 40, "trust starts lower")
	var suite = _suite("res://tests/test_general_assembly.gd")
	var level = await suite._open_level()
	runner.check_equal(level.MEMBERS_WITH_DISSENT.reduce(func(sum, count): return sum + count, 0), level.member_count(), "the same 260 citizens")
	_start_with(level, [Modifiers.INTERNAL_DISSENT])
	suite._press(level, [suite.GROWERS, suite.SILICON, suite.BUDGET, "power", "rest", "cost", "amend", "wait", "wait", "vote"])
	runner.check_equal(level._assembly.get_tally()["yes"], 170, "three hearings win, one vote each")
	runner.check_equal(level._assembly.get_tally()["no"], 90, "20 more against")
	await suite._close(level)

	# Two groups used to be enough.
	for row in [[[], GeneralAssembly.PROPOSAL_ENACTED], [[Modifiers.INTERNAL_DISSENT], GeneralAssembly.PROPOSAL_REJECTED]]:
		level = await suite._open_level()
		_start_with(level, row[0])
		suite._press(level, [suite.GROWERS, suite.SILICON, "power", "rest", "amend", "wait", "wait", "vote"])
		runner.check_equal(level._assembly.get_state(), row[1], "the growers and the silicon-based citizens, with %s" % [row[0]])
		await suite._close(level)

# --- accelerated threats ---------------------------------------------------------------------

func test_the_combine_moves_sooner() -> void:
	var suite = _suite("res://tests/test_fine_print.gd")
	var level = await suite._open()
	_start_with(level, [Modifiers.ACCELERATED_THREATS])
	suite._press(level, suite.MEMBERS_LOAN + ["refinery", "supplier", "close"])
	runner.check(level._result_label.text.contains("The Combine buys your parts supplier"), "in quarter 2: %s" % level._result_label.text)
	suite._press(level, ["close", "probe", "close", "members", "close"])
	runner.check(level.independent(), "and it can be won: %s" % level._result_label.text)
	# The Combine's loan and the refinery, and the second supplier only in the
	# third quarter. In the letters of test_every_year(): CR, nothing, Sp, P.
	for row in [[[], true], [[Modifiers.ACCELERATED_THREATS], false]]:
		level._past = _game(row[0])
		var played = suite._play(level, [1 + 4, 0, 8 + 32, 16])
		runner.check_equal(played and level.independent(), row[1], "waiting half a year with the supplier, with %s" % [row[0]])
	await suite._close(level)

const FAST_TOUR = [["majority", "111"], ["own_relay", "000"], ["search", "111"], ["search", "111"], ["search", "000"],
	["", "111"], ["", "111"], ["", "000"], ["", "111"], ["", "111"], ["", "111"], ["", "111"]]

func test_the_voices_lie_sooner() -> void:
	var suite = _suite("res://tests/test_signals.gd")
	var level = await suite._open()
	level._tutorial.close()
	_start_with(level, [Modifiers.ACCELERATED_THREATS])
	runner.check(level._lies(level.RADAR) and not level._lies(level.MAP), "the radar lies from the first shift")
	suite._play(level, FAST_TOUR)
	runner.check(level.won(), "it can be won, with %.1f: %s" % [level._ore, level._result_label.text])
	_start_with(level, [Modifiers.ACCELERATED_THREATS])
	suite._play(level, suite.GOOD_TOUR)
	runner.check(not level.won(), "the plan that used to work doesn't")
	await suite._close(level)

func test_the_owner_grows_faster() -> void:
	var suite = _suite("res://tests/test_quiet_years.gd")
	var level = await suite._open()
	level._tutorial.close()
	level._past = _game([Modifiers.ACCELERATED_THREATS])
	SystemLog.set_block_signals(true)
	runner.check(await suite._play(level, "everything"), "it can be won")
	runner.check(not await suite._play(level, "no register"), "not without reading the register")
	SystemLog.set_block_signals(false)
	level._start()
	suite._press(level, ["records"])
	runner.check_equal(level._owner, level.OWNER_START + level.OWNER_GROWS_FAST, "twice as fast")
	await suite._close(level)

# --- all of them in one level ------------------------------------------------------------------

## Every order of work, like test_every_order_of_work() in test_siege.gd.
func test_the_siege_can_be_won_with_all_of_them() -> void:
	var suite = _suite("res://tests/test_siege.gd")
	FactionHomeBase.save_state(_game(HARDER))
	LevelContext.start_level("any", US)
	var level = await suite._open()
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))
	LevelContext.start_level("", "")
	runner.check(level._tutorial.steps[1].contains("every 3 days"), "the tutorial knows: %s" % level._tutorial.steps[1])
	level._tutorial.close()
	await runner.get_tree().process_frame
	var bottom: float = level._panel.position.y + level._panel.get_combined_minimum_size().y
	runner.check(bottom <= 675.0, "the opening ends at %d" % bottom)
	runner.check_equal([level._water_day(), level._cut_every(), level._work_days("rumor")], [13, 3, 3], "water, cuts, the rumor")
	var orders = suite._orders(["drones", "filters", "key", "rumor", "motion"]).filter(
		func(order): return order.find("key") < order.find("rumor"))
	SystemLog.set_block_signals(true)
	var wins := 0
	for order in orders:
		if await suite._play(level, order, true):
			wins += 1
	SystemLog.set_block_signals(false)
	runner.check_equal(wins, 10, "orders that win, of %d" % orders.size())
	await suite._close(level)

# --- the screen -----------------------------------------------------------------------------------

## The System Log starts at 687.
func test_the_openings_fit() -> void:
	FactionHomeBase.save_state(_game(HARDER))
	LevelContext.start_level("any", US)
	for listed in LevelCatalog.build_levels():
		if not LastingResults.MODIFIER_LINKS.has(listed["id"]):
			continue
		var level = load(listed["scene_path"]).instantiate()
		runner.add_child(level)
		await runner.get_tree().process_frame
		if "_tutorial" in level:
			level._tutorial.close()
		for i in 2:
			await runner.get_tree().process_frame
		for modifier in LastingResults.MODIFIER_LINKS[listed["id"]]:
			runner.check(level._result_label.text.contains(Modifiers.ALL[modifier]["name"]), "%s names %s" % [listed["id"], modifier])
		var panel: Control = level._result_label
		while not panel is PanelContainer:
			panel = panel.get_parent()
		var bottom: float = panel.position.y + panel.get_combined_minimum_size().y
		runner.check(bottom <= 675.0, "%s ends at %d" % [listed["id"], bottom])
		level.queue_free()
		await runner.get_tree().process_frame
	LevelContext.start_level("", "")
	FactionHomeBase.save_state(FactionHomeBase.new_state(US))

func test_the_window_fits() -> void:
	var picker = load("res://scripts/tier_picker.gd").new()
	runner.add_child(picker)
	for button in picker._modifier_buttons.values():
		button.button_pressed = true
	for tier in DifficultyTier.TIERS.size():
		picker._tier_buttons[tier].pressed.emit()
		for i in 3:
			await runner.get_tree().process_frame
		var panel: Control = picker._detail.get_parent().get_parent()
		runner.check(panel.size.y <= 700.0, "tier %d with everything is %d high" % [tier, panel.size.y])
		runner.check(picker._detail.text.contains("Hostile Start: "), "and says what it does")
	picker.queue_free()
	await runner.get_tree().process_frame

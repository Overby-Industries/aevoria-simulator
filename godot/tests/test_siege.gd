extends RefCounted

## A capture case (core/capture_tribunal.hpp) and Until It's Over, the level
## built on it. The level is played by its buttons. Finish is never pressed,
## because that writes to the player's save.

const ACT = CaptureTribunal.CASE_PROOF_ACT
const PURPOSE = CaptureTribunal.CASE_PROOF_PURPOSE

const SHORTCUTS = [CaptureTribunal.CASE_EV_SKIP_HEARING, CaptureTribunal.CASE_EV_CLOSE_DOORS,
	CaptureTribunal.CASE_EV_HAND_OVER_POWERS, CaptureTribunal.CASE_EV_EMERGENCY_POWERS, CaptureTribunal.CASE_EV_TAKE_VOTE]

var runner

# --- the tribunal's rules ------------------------------------------------------------

func _check_state(tribunal: CaptureTribunal, state: int, what: String) -> void:
	runner.check_equal(CaptureTribunal.state_name(tribunal.get_state()), CaptureTribunal.state_name(state), what)

func _check_order(tribunal: CaptureTribunal, order: int, what: String) -> void:
	runner.check_equal(CaptureTribunal.order_name(tribunal.get_order()), CaptureTribunal.order_name(order), what)

func test_a_proven_case_takes_51_days() -> void:
	var tribunal = CaptureTribunal.new()
	runner.check(tribunal.petition() and tribunal.submit(ACT | PURPOSE), "opened")
	for step in [[7, CaptureTribunal.CASE_PETITIONED, CaptureTribunal.CASE_HEARING_SET],
			[14, CaptureTribunal.CASE_HEARING_SET, CaptureTribunal.CASE_HEARD],
			[30, CaptureTribunal.CASE_HEARD, CaptureTribunal.CASE_UPHELD]]:
		runner.check_equal(tribunal.get_days_left(), step[0], "days")
		tribunal.pass_days(step[0] - 1)
		_check_state(tribunal, step[1], "a day early")
		tribunal.pass_days(1)
		_check_state(tribunal, step[2], "on the day")
	runner.check(not tribunal.is_open() and tribunal.get_days_left() == 0, "closed")
	runner.check(not tribunal.petition(), "and not tried twice")

func test_a_name_isnt_a_case() -> void:
	for proof in [CaptureTribunal.CASE_PROOF_NONE, PURPOSE]:
		var tribunal = CaptureTribunal.new()
		tribunal.petition()
		tribunal.submit(proof)
		runner.check(not tribunal.ask_order(), "nobody is suspended over a name")
		tribunal.pass_days(7)
		_check_state(tribunal, CaptureTribunal.CASE_DISMISSED, "no act, no case")
		runner.check(tribunal.petition() and not tribunal.is_proven(), "a new case starts with an empty record")

func test_an_act_alone_could_be_a_mistake() -> void:
	var tribunal = CaptureTribunal.new()
	tribunal.petition()
	tribunal.submit(ACT)
	tribunal.ask_order()
	tribunal.pass_days(21)
	_check_state(tribunal, CaptureTribunal.CASE_HEARD, "heard")
	runner.check(not tribunal.submit(PURPOSE), "the record is closed")
	tribunal.pass_days(30)
	_check_state(tribunal, CaptureTribunal.CASE_DISMISSED, "so it's dismissed")
	_check_order(tribunal, CaptureTribunal.ORDER_LIFTED, "and the powers come back")
	runner.check(not tribunal.is_suspended(), "all of them")

func test_an_order_takes_a_day() -> void:
	var tribunal = CaptureTribunal.new()
	runner.check(not tribunal.ask_order(), "not without a case")
	tribunal.petition()
	tribunal.submit(ACT)
	runner.check(tribunal.ask_order(), "asked")
	runner.check(not tribunal.is_suspended() and not tribunal.ask_order(), "once, and not in force yet")
	tribunal.pass_days(1)
	_check_order(tribunal, CaptureTribunal.ORDER_IN_FORCE, "day 1")
	tribunal.pass_days(2)
	_check_order(tribunal, CaptureTribunal.ORDER_CONFIRMED, "day 3")
	_check_state(tribunal, CaptureTribunal.CASE_PETITIONED, "the case goes on at its own pace")

func test_shortcuts_are_refused_in_every_state() -> void:
	var tribunal = CaptureTribunal.new()
	var steps = [func(): tribunal.petition(), func(): tribunal.submit(ACT | PURPOSE); tribunal.pass_days(7),
		func(): tribunal.pass_days(14), func(): tribunal.pass_days(30), func(): pass]
	for step in steps:
		var state = tribunal.get_state()
		for event in SHORTCUTS:
			runner.check(not tribunal.request(event), "%d refused when %s" % [event, CaptureTribunal.state_name(state)])
		runner.check_equal(tribunal.get_state(), state, "nothing moved")
		step.call()
	_check_state(tribunal, CaptureTribunal.CASE_UPHELD, "it went all the way")
	runner.check_equal(tribunal.get_refused_requests(), 25, "all on record")

# --- the level ---------------------------------------------------------------------------

func _open() -> Node:
	var level = load("res://scenes/SiegeLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

## "name harbor" accuses the harbor master. "harbor" is a shortcut.
func _button(level: Node, action: String) -> Button:
	if action.begins_with("name "):
		return level._name_buttons[action.trim_prefix("name ")]
	return level._work_buttons[action] if action in level.WORK else level._buttons[action]

func _can_press(button: Button) -> bool:
	return button.visible and not button.disabled

func _press(level: Node, actions: Array) -> void:
	for action in actions:
		var button = _button(level, action)
		runner.check(_can_press(button), "'%s' can be pressed on day %d" % [action, level._day])
		button.pressed.emit()

func _wait_out(level: Node) -> void:
	while _can_press(level._buttons["wait"]):
		level._buttons["wait"].pressed.emit()

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

const GOOD_ORDER = ["power", "filters", "name harbor", "order", "drones", "key", "rumor", "motion"]

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible and level._day == 0, "then the level, on day 0")
	await _close(level)

func test_the_tutorial_has_its_numbers_right() -> void:
	var level = await _open()
	runner.check(level.TUTORIAL[1].contains("every %d days" % level.CUT_EVERY), "cuts")
	runner.check(level.TUTORIAL[2].contains("%d days to see" % CaptureTribunal.FINDING_DAYS), "finding")
	runner.check(level.TUTORIAL[2].contains("%d more" % CaptureTribunal.HEARING_DAYS), "hearing")
	runner.check(level.TUTORIAL[3].contains("day %d the Assembly" % level.VOTE_DAY), "vote")
	runner.check(level.TUTORIAL[3].contains("by day %d" % level.LAST_FILING_DAY), "last day")
	for count in [level.VOTE_CALM, level.VOTE_AFRAID]:
		runner.check(count[0] + count[1] <= level.CITIZENS, "no more votes than citizens")
	runner.check(level.VOTE_CALM[0] < level.VOTE_CALM[1] and level.VOTE_AFRAID[0] > level.VOTE_AFRAID[1], "fear decides it")
	await _close(level)

func test_the_siege_can_be_won() -> void:
	var level = await _open()
	_press(level, GOOD_ORDER)
	runner.check_equal([level._day, level._next_cut], [17, -1], "nobody cut the relay again")
	runner.check_equal(level.monitor.get_capture_risk(), 0.0, "nothing left in the Combine's hands")
	_press(level, ["wait"])
	_says(level, "Day 26, the hearing")
	_press(level, ["wait"])
	_says(level, "52 for a Security Director and 121 against")
	runner.check(not level.won() and not _can_press(level._buttons["finish"]), "the case isn't decided yet")
	_press(level, ["strip", "decision"])
	runner.check(level.won() and _can_press(level._buttons["finish"]), "won")
	_says(level, "1 shortcut you asked for")
	await _close(level)

func test_restoration_comes_first() -> void:
	var level = await _open()
	for work in ["key", "motion"]:
		runner.check(not _can_press(level._work_buttons[work]), "%s waits while it's dark" % work)
	for work in ["power", "drones", "filters"]:
		runner.check(_can_press(level._work_buttons[work]), "%s doesn't" % work)
	_press(level, ["power"])
	runner.check(_can_press(level._work_buttons["key"]) and not _can_press(level._work_buttons["rumor"]), "the rumor needs the log")
	await _close(level)

func test_each_station_can_be_lost() -> void:
	for loss in [[["filters", "drones"], "batteries at Station 3"],
			[["power", "filters", "name harbor", "order", "motion", "key"], "out of food"],
			[["power", "drones", "name harbor", "order", "key", "motion", "wait", "wait"], "water filter gives out"]]:
		var level = await _open()
		_press(level, loss[0])
		runner.check(level._lost, "lost")
		_says(level, loss[1])
		_press(level, ["again"])
		runner.check_equal([level._day, level._done, level._accused], [0, [], ""], "a fresh start")
		await _close(level)

func test_the_vote_doesnt_wait_for_the_truth() -> void:
	var level = await _open()
	_press(level, ["power", "filters", "drones"])
	runner.check(level._lost, "day 8 is too late to open a case")
	_says(level, "there's no case")
	_press(level, ["again", "power", "filters", "name harbor", "order", "drones", "motion"])
	_wait_out(level)
	runner.check(level._lost and level._voted, "heard, and the rumor still decides the vote")
	_says(level, "96 for a Security Director")
	_press(level, ["again", "power", "filters", "name harbor", "order", "drones", "key", "rumor"])
	_wait_out(level)
	runner.check(level._lost and level._day == 26, "no purpose on record")
	_says(level, "nothing on record shows who it was for")
	await _close(level)

func test_the_wrong_name() -> void:
	var level = await _open()
	_press(level, ["name technician", "power"])
	runner.check(not _can_press(level._buttons["order"]), "nothing to suspend them for")
	_press(level, ["filters"])
	runner.check(not _can_press(level._buttons["order"]), "an act by somebody else doesn't count")
	_press(level, ["wait", "wait"])
	_says(level, "drops the case")
	runner.check(not level._lost and level._day == 7, "on day 7 there's just time for a second one")
	_press(level, ["name harbor", "order"])
	runner.check(not level._lost, "and it's the right one")
	await _close(level)

func test_shortcuts_go_on_record() -> void:
	var level = await _open()
	_press(level, ["emergency", "skip", "doors", "harbor"])
	runner.check_equal(level._day, 0, "no time lost")
	_press(level, GOOD_ORDER)
	_wait_out(level)
	_press(level, ["decision"])
	_says(level, "4 shortcuts")
	await _close(level)

## Plays one order of work: the power whenever it's out, a case against the
## harbor master as soon as an act is on record or it's day 5, and the order
## to suspend them if it's wanted. True if that wins.
func _play(level: Node, works: Array, suspend: bool) -> bool:
	level._start()
	var todo = works.duplicate()
	while not level._lost and not level._voted:
		var buttons: Array = []
		if level._name_buttons["harbor"].visible and (level._done.any(func(work): return level.WORK[work].get("proof", 0) == ACT) or level._day >= 5):
			buttons.append(level._name_buttons["harbor"])
		if suspend:
			buttons.append(level._buttons["order"])
		buttons.append(level._work_buttons["power"])
		if not todo.is_empty():
			buttons.append(level._work_buttons[todo[0]])
		buttons.append(level._buttons["wait"])
		for button in buttons:
			if _can_press(button):
				if not todo.is_empty() and button == level._work_buttons[todo[0]]:
					todo.pop_front()
				button.pressed.emit()
				break
		await runner.get_tree().process_frame
		var bottom: float = level._panel.position.y + level._panel.get_combined_minimum_size().y
		if bottom > _tallest[0]:
			_tallest = [bottom, level._result_label.text]
	return not level._lost

var _tallest: Array = [0.0, ""]

func _orders(works: Array) -> Array:
	if works.size() <= 1:
		return [works]
	var result = []
	for work in works:
		for rest in _orders(works.filter(func(other): return other != work)):
			result.append([work] + rest)
	return result

## Every order of the five jobs, to keep the puzzle honest, and the panel on
## the smallest window while it's at it.
func test_every_order_of_work() -> void:
	var level = await _open()
	level._tutorial.close()
	SystemLog.set_block_signals(true)
	var orders = _orders(["drones", "filters", "key", "rumor", "motion"]).filter(
		func(order): return order.find("key") < order.find("rumor"))
	var wins = {true: 0, false: 0}
	for suspend in wins:
		for order in orders:
			if await _play(level, order, suspend):
				wins[suspend] += 1
	SystemLog.set_block_signals(false)
	runner.check_equal([wins[true], wins[false], orders.size()], [21, 11, 60], "wins with the order, wins without it, orders")
	runner.check(_tallest[0] <= 633.0, "the panel ends at %d: %s" % _tallest)
	await _close(level)

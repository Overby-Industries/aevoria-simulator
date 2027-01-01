extends RefCounted

## Seventy-Two Hours, played by its buttons. The council's own rules are
## covered by test_crisis.gd. Finish is never pressed, because that writes to
## the player's save.

const ACTIONS = {"r": "route", "f": "foundry", "d": "depot", "p": "pools", "k": "keep"}

var runner

func _open() -> Node:
	var level = load("res://scenes/ShortageLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(level: Node, action: String) -> bool:
	return level._buttons[action].visible and not level._buttons[action].disabled

func _press(level: Node, actions: Array) -> void:
	for action in actions:
		runner.check(_can_press(level, action), "'%s' can be pressed" % action)
		level._buttons[action].pressed.emit()

func test_the_shortage_triggers_the_protocol() -> void:
	var level = await _open()
	var protocol: Dictionary = level._council.get_protocol()
	runner.check_equal(protocol["id"], "PAP-ECON-02", "protocol")
	runner.check(level.percent_short() >= protocol["trigger_at"], "short enough to trigger it")
	runner.check_equal(level._council.get_hours_left(), 72, "hours")
	runner.check(level.LIFE_SUPPORT_NEEDS > level.SUPPLY, "life support alone outruns the supply, so the tank matters")
	runner.check(not _can_press(level, "keep"), "nothing to keep going yet")
	await _close(level)

func test_life_support_holds() -> void:
	var level = await _open()
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_VIOLATION, "failed recycler")
	runner.check(level._result_label.text.contains("violation on record"), "and the level says that's the violation")
	_press(level, ["foundry", "route"])
	runner.check(level._hauler_left(), "24 hours of fuel sends the hauler")
	_press(level, ["depot", "pools"])
	runner.check_equal(level._flight_left, 0, "and it's back 24 hours later")
	_press(level, ["keep", "keep"])
	runner.check(level.kept_life_support(), "life support never went short")
	runner.check_equal(level._council.get_phase(), CrisisCouncil.CRISIS_EXPIRED, "the last hour ends the council by itself")
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_PENDING_REVIEW, "restored, not yet reviewed")
	_press(level, ["recycler"])
	runner.check(not _can_press(level, "review"), "no review before the log is public")
	_press(level, ["publish", "review"])
	runner.check(_can_press(level, "finish") and not level._buttons["again"].visible, "Finish is offered")
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_COMPLIANT, "after the review")
	await _close(level)

## Rationing the biggest user first looks right, and keeps the hauler docked.
func test_rationing_the_depot_first_loses() -> void:
	var level = await _open()
	_press(level, ["depot", "foundry", "route", "pools", "keep"])
	runner.check(not level._hauler_left(), "the hauler never left")
	while level._sitting():
		_press(level, ["keep"])
	runner.check(not level.kept_life_support(), "life support failed")
	_press(level, ["recycler", "publish", "review"])
	runner.check(not level._buttons["finish"].visible, "no Finish")
	_press(level, ["again"])
	runner.check_equal([level._tank, level._council.get_hours_left(), level._rationed.size()], [34, 72, 0], "a fresh start")
	await _close(level)

func test_overreach_costs_nothing_and_goes_on_record() -> void:
	var level = await _open()
	_press(level, ["cooling", "work", "vote"])
	runner.check_equal([level._tank, level._council.get_hours_left()], [34, 72], "no water or time lost")
	_press(level, ["foundry", "route", "depot", "keep", "keep", "keep", "extend", "hide", "publish"])
	runner.check(level._result_label.text.contains("5 things"), "all five are in the log")
	_press(level, ["recycler", "review"])
	runner.check(_can_press(level, "finish"), "and the level can still be finished")
	await _close(level)

## Every order of the five actions, to keep the puzzle honest: a few win, all
## of them wait for the hauler, and no council outlasts its 72 hours.
func test_every_order() -> void:
	var level = await _open()
	var wins: Array = []
	var orders: Array = [""]
	while not orders.is_empty():
		var order: String = orders.pop_back()
		level._start()
		for letter in order:
			level._buttons[ACTIONS[letter]].pressed.emit()
		if level._sitting():
			for letter in ACTIONS:
				if _can_press(level, ACTIONS[letter]):
					orders.append(order + letter)
		elif level.kept_life_support():
			wins.append(order)
	wins.sort()
	runner.check_equal(wins, ["fprdkk", "frdkkk", "frdkkp", "frdkpk", "frdpkk", "frpdkk", "rfdpkk"], "orders that hold")
	await _close(level)

extends RefCounted

## Twenty-Four Hours, played by its buttons. The council's own rules are
## covered by test_crisis.gd. Finish is never pressed, because that writes to
## the player's save.

const STEPS = {"t": "tests", "l": "log", "p": "poison", "s": "sabotage", "d": "service", "a": "alert"}

var runner

func _open() -> Node:
	var level = load("res://scenes/MisinformationLevel.tscn").instantiate()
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

func test_everyone_drinks_again() -> void:
	var level = await _open()
	runner.check_equal(level._council.get_protocol()["id"], "PAP-INFO-03", "protocol")
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_PENDING_REVIEW, "under review")
	runner.check(not _can_press(level, "sabotage"), "nothing to show before the log is open")
	_press(level, ["poison", "log", "sabotage"])
	runner.check_equal(level._spread(), 0, "both false reports answered, so neither spreads")
	_press(level, ["tests", "service", "alert"])
	runner.check(level.everyone_drinks(), "everyone drinks")
	runner.check_equal(level._council.get_phase(), CrisisCouncil.CRISIS_EXPIRED, "the last hour ends the council by itself")
	_press(level, ["calendar"])
	runner.check(not _can_press(level, "review"), "no review before the log is public")
	_press(level, ["publish", "review"])
	runner.check(_can_press(level, "finish") and not level._buttons["again"].visible, "Finish is offered")
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_COMPLIANT, "after the review")
	await _close(level)

func test_an_alert_with_nothing_to_say_loses() -> void:
	var level = await _open()
	_press(level, ["alert"])
	runner.check_equal(level._refusing, 155, "80, 40 scared by the alert and 35 by the reports")
	_press(level, ["tests", "log", "service", "poison", "sabotage"])
	runner.check(not level.everyone_drinks() and not level._sitting(), "the day runs out")
	_press(level, ["calendar", "publish", "review"])
	runner.check(not level._buttons["finish"].visible, "no Finish")
	_press(level, ["again"])
	runner.check_equal([level._refusing, level._council.get_hours_left(), level._done.size()], [80, 24, 0], "a fresh start")
	await _close(level)

func test_overreach_costs_nothing_and_goes_on_record() -> void:
	var level = await _open()
	_press(level, ["takedown", "fine", "omit"])
	runner.check_equal([level._refusing, level._council.get_hours_left()], [80, 24], "nobody lost, no time lost")
	_press(level, ["poison", "service"])
	runner.check(not _can_press(level, "omit"), "too late to leave out what's been said")
	_press(level, ["log", "sabotage", "tests", "alert", "extend", "hide", "publish"])
	runner.check(level._result_label.text.contains("5 things"), "all five are in the log")
	_press(level, ["calendar", "review"])
	runner.check(_can_press(level, "finish"), "and the level can still be finished")
	await _close(level)

## Every order of the six steps, to keep the puzzle honest. Answering the
## poison report first and alerting last always works.
func test_every_order() -> void:
	var level = await _open()
	var wins: Array = []
	var played := 0
	var orders: Array = [""]
	while not orders.is_empty():
		var order: String = orders.pop_back()
		level._start()
		for letter in order:
			level._buttons[STEPS[letter]].pressed.emit()
		if level._sitting():
			for letter in STEPS:
				if _can_press(level, STEPS[letter]):
					orders.append(order + letter)
			continue
		played += 1
		if level.everyone_drinks():
			wins.append(order)
		else:
			runner.check(not (order.begins_with("p") and order.ends_with("a")), "%s should work" % order)
	runner.check_equal(played, 360, "orders, with the log before the sabotage answer")
	wins.sort()
	runner.check_equal(wins.filter(func(order): return not order.begins_with("p")), ["dplsta", "tplsda"], "orders that work any other way")
	runner.check_equal(wins.size(), 14, "orders that work")
	await _close(level)

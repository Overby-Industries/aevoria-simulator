extends RefCounted

## Forty-Eight Hours: the crisis council's rules in core/crisis_protocol,
## checked through their binding, and the level played by its buttons. Finish
## is never pressed, because that writes to the player's save.

const OVERREACH = [CrisisCouncil.CRISIS_EV_EXTEND, CrisisCouncil.CRISIS_EV_MAKE_RULE,
	CrisisCouncil.CRISIS_EV_SUSPEND_RIGHT, CrisisCouncil.CRISIS_EV_CANCEL_VOTE, CrisisCouncil.CRISIS_EV_HIDE_RECORD]

var runner

func _council(kind: int) -> CrisisCouncil:
	var council := CrisisCouncil.new()
	runner.check(council.assign(kind), "protocol %d exists" % kind)
	return council

# --- the rules --------------------------------------------------------------------

## docs/CRISIS-PROTOCOLS-SPEC.md §3.2.
func test_protocols_match_the_spec() -> void:
	var expected = [
		["PAP-ISRU-01", 48, [CrisisCouncil.CRISIS_DEPLOY_RESCUE_DRONES, CrisisCouncil.CRISIS_REROUTE_POWER, CrisisCouncil.CRISIS_ISOLATE_ZONE]],
		["PAP-ECON-02", 72, [CrisisCouncil.CRISIS_RATION, CrisisCouncil.CRISIS_PRIORITIZE_LIFE_SUPPORT]],
		["PAP-INFO-03", 24, [CrisisCouncil.CRISIS_REPORT_FACTS, CrisisCouncil.CRISIS_OPEN_DASHBOARD, CrisisCouncil.CRISIS_ALERT_CITIZENS]],
	]
	for kind in expected.size():
		var protocol: Dictionary = _council(kind).get_protocol()
		runner.check_equal(protocol["id"], expected[kind][0], "id")
		runner.check_equal(protocol["duration_hours"], expected[kind][1], "hours")
		runner.check_equal(protocol["actions"], expected[kind][2], "actions")
	runner.check(not CrisisCouncil.new().assign(3), "no fourth protocol")

func test_only_listed_actions_only_while_active() -> void:
	for kind in 3:
		var council = _council(kind)
		var protocol: Dictionary = council.get_protocol()
		for action in range(-1, 10):
			runner.check(not council.act(action, 1), "no council, no action %d" % action)
		runner.check(not council.trigger(1, protocol["trigger_at"] - 1), "below the threshold")
		runner.check(council.trigger(1, protocol["trigger_at"]), "at the threshold")
		for action in range(-1, 10):
			runner.check_equal(council.act(action, 1), action in protocol["actions"], "protocol %d, action %d" % [kind, action])

## The sunset needs nobody's decision, and no action can run past it.
func test_sunset_is_automatic() -> void:
	var council = _council(CrisisCouncil.CRISIS_MINING_ACCIDENT)
	council.trigger(1, 5)
	runner.check(council.act(CrisisCouncil.CRISIS_ISOLATE_ZONE, 40), "40 hours")
	for hours in [9, 0, -5]:
		runner.check(not council.act(CrisisCouncil.CRISIS_ISOLATE_ZONE, hours), "%d hours refused with 8 left" % hours)
	runner.check(council.act(CrisisCouncil.CRISIS_ISOLATE_ZONE, 8), "the last 8")
	runner.check_equal(council.get_phase(), CrisisCouncil.CRISIS_EXPIRED, "phase")
	runner.check(not council.act(CrisisCouncil.CRISIS_ISOLATE_ZONE, 1), "no council left to act")
	runner.check(not council.stand_down(), "or to stand down")
	runner.check(council.review(), "the review closes it")
	runner.check_equal(council.get_phase(), CrisisCouncil.CRISIS_STANDBY, "phase after the review")
	runner.check(not council.review(), "one review per council")

func test_overreach_is_refused_in_every_phase() -> void:
	var council = _council(CrisisCouncil.CRISIS_MINING_ACCIDENT)
	var into_phase = [
		func(): return council.get_phase() == CrisisCouncil.CRISIS_STANDBY,
		func(): return council.trigger(1, 1),
		func(): return council.stand_down(),
	]
	for phase in into_phase.size():
		runner.check(into_phase[phase].call(), "reaches phase %d" % phase)
		var hours = council.get_hours_left()
		for event in OVERREACH:
			runner.check(not council.request(event), "event %d refused in phase %d" % [event, phase])
		runner.check_equal(council.get_phase(), phase, "phase unchanged")
		runner.check_equal(council.get_hours_left(), hours, "hours unchanged")
	runner.check_equal(council.get_refused_requests(), 15, "every one is counted")
	runner.check(not council.request(0), "request() can't trigger a council either")

## §4.3: no second term without a new trigger, and a new accident doesn't
## wait for the last one's paperwork.
func test_the_same_incident_triggers_once() -> void:
	var council = _council(CrisisCouncil.CRISIS_MINING_ACCIDENT)
	council.trigger(1, 5)
	runner.check(not council.trigger(2, 5), "one council at a time")
	council.stand_down()
	runner.check(not council.trigger(1, 5), "the same accident can't restart the clock")
	runner.check(council.trigger(2, 5), "a new one can, before the review")
	runner.check_equal(council.get_hours_left(), 48, "with its own 48 hours")
	council.stand_down()
	council.review()
	runner.check(not council.trigger(2, 5), "still not, once it's reviewed")

# --- the level ------------------------------------------------------------------------

func _open() -> Node:
	var level = load("res://scenes/CrisisLevel.tscn").instantiate()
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

func test_everyone_gets_out() -> void:
	var level = await _open()
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_VIOLATION, "failed air supply")
	_press(level, ["isolate", "power", "drones", "drones", "drones"])
	runner.check(level.saved_everyone(), "all out")
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_PENDING_REVIEW, "restored, not yet reviewed")
	_press(level, ["stand_down", "repair"])
	runner.check(not _can_press(level, "review"), "no review before the log is public")
	_press(level, ["publish", "review"])
	runner.check(_can_press(level, "finish") and not level._buttons["again"].visible, "Finish is offered")
	runner.check_equal(level.monitor.get_compliance_state(level._operator), level.monitor.KS_COMPLIANT, "after the review")
	await _close(level)

func test_overreach_costs_nothing_and_goes_on_record() -> void:
	var level = await _open()
	_press(level, ["abandon", "combine", "vote"])
	runner.check_equal(level._council.get_hours_left(), 48, "no time lost")
	_press(level, ["power", "isolate", "drones", "drones", "drones", "stand_down", "extend", "hide", "publish"])
	runner.check(level._result_label.text.contains("5 things"), "all five are in the log")
	_press(level, ["repair", "review"])
	runner.check(_can_press(level, "finish"), "and the level can still be finished")
	await _close(level)

func test_losing_people_means_trying_again() -> void:
	var level = await _open()
	_press(level, ["drones", "drones", "drones"])
	runner.check(not level.saved_everyone() and not level._sitting(), "the air ran out")
	_press(level, ["repair", "publish", "review"])
	runner.check(not level._buttons["finish"].visible, "no Finish")
	_press(level, ["again"])
	runner.check_equal([level._out, level._council.get_hours_left()], [0, 48], "a fresh start")
	_press(level, ["isolate", "drones", "power", "drones", "drones", "drones"])
	runner.check(level.saved_everyone(), "and it can still be won")
	runner.check(level._buttons["review"].visible, "the last action used the last hour")
	await _close(level)

## Every order of the three actions, to keep the puzzle honest: it can be
## won in a handful of ways, and a council never outlasts its 48 hours.
func test_every_order() -> void:
	var level = await _open()
	var wins: Array = []
	var orders: Array = [[]]
	while not orders.is_empty():
		var order: Array = orders.pop_back()
		level._start()
		for action in order:
			level._buttons[action].pressed.emit()
		if level.saved_everyone():
			wins.append("".join(order.map(func(action): return action[0])))
		elif level._sitting():
			for action in ["isolate", "power", "drones"]:
				if _can_press(level, action):
					orders.append(order + [action])
		elif level._air > 0:
			runner.check(false, "%s ends with air left and people inside" % [order])
	wins.sort()
	runner.check_equal(wins, ["iddpdd", "idpddd", "ipddd", "piddd"], "orders that save everyone")
	await _close(level)

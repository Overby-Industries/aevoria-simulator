extends RefCounted

## Fourteen Days: the General Assembly's rules in core/general_assembly,
## checked through their binding, and the level played by its buttons. Finish
## is never pressed, because that writes to the player's save.

const OVERREACH = [GeneralAssembly.PROPOSAL_EV_SKIP_DEBATE, GeneralAssembly.PROPOSAL_EV_PROXY_VOTE,
	GeneralAssembly.PROPOSAL_EV_WEIGH_VOTES, GeneralAssembly.PROPOSAL_EV_STRIKE_VOTER, GeneralAssembly.PROPOSAL_EV_VETO]

const MINERS = 0
const GROWERS = 1
const SILICON = 2
const BUDGET = 3
const DOCK = 4
const GUILD = 5

var runner

func _submit(members: int, kind: int = GeneralAssembly.PROPOSAL_ORDINARY, faults: int = 0) -> GeneralAssembly:
	var assembly := GeneralAssembly.new()
	runner.check(assembly.submit(members, kind, faults), "kind %d exists" % kind)
	return assembly

func _open(members: int, kind: int = GeneralAssembly.PROPOSAL_ORDINARY) -> GeneralAssembly:
	var assembly = _submit(members, kind)
	assembly.pass_days(7 + 14)
	runner.check(assembly.open_vote(), "the vote opens")
	return assembly

func _vote(assembly: GeneralAssembly, yes: int, no: int) -> void:
	for i in yes + no:
		runner.check(assembly.cast(i, i < yes), "member %d votes" % i)
	assembly.pass_days(2)
	runner.check(assembly.close_vote(), "the vote closes")

# --- the rules --------------------------------------------------------------------

## Mechanics §2.1 to §2.5, day by day.
func test_the_whole_way_to_a_law() -> void:
	var assembly = _submit(100)
	assembly.pass_days(6)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_RESTING, "the Court has 7 days")
	assembly.pass_days(1)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_DEBATE, "cleared")
	assembly.pass_days(13)
	runner.check(not assembly.open_vote(), "13 days of debate isn't 14")
	assembly.pass_days(1)
	runner.check(assembly.open_vote(), "14 is")
	for i in 60:
		assembly.cast(i, true)
	assembly.pass_days(1)
	runner.check(not assembly.close_vote(), "the vote stays open for 48 hours")
	assembly.pass_days(1)
	runner.check(assembly.close_vote(), "then it closes")
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_ENACTED, "passed")
	assembly.pass_days(2)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_ENACTED, "not law before 72 hours")
	assembly.pass_days(1)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_IN_FORCE, "law")
	runner.check_equal(assembly.get_day(), 26, "days in all")
	runner.check(not assembly.amend(0) and not assembly.open_vote(), "changing it takes a new proposal")

func test_every_member_gets_one_vote() -> void:
	var assembly = _submit(60)
	runner.check(not assembly.cast(0, true), "no vote is open")
	assembly.pass_days(21)
	assembly.open_vote()
	runner.check(assembly.cast(0, true), "a's vote")
	runner.check(not assembly.cast(0, true) and not assembly.cast(0, false), "a can't vote again, or take it back")
	for outsider in [-1, 60]:
		runner.check(not assembly.cast(outsider, true), "%d isn't a member" % outsider)
	runner.check_equal(assembly.get_tally()["yes"], 1, "one vote counted")
	runner.check(not GeneralAssembly.new().submit(60, 2, 0), "no such kind of proposal")

func test_thresholds() -> void:
	for case in [
		[GeneralAssembly.PROPOSAL_ORDINARY, 50, 50, false], [GeneralAssembly.PROPOSAL_ORDINARY, 51, 50, true],
		[GeneralAssembly.PROPOSAL_NEW_SECTOR, 65, 35, false], [GeneralAssembly.PROPOSAL_NEW_SECTOR, 66, 33, true],
	]:
		var assembly = _open(200, case[0])
		_vote(assembly, case[1], case[2])
		runner.check_equal(assembly.get_state() == GeneralAssembly.PROPOSAL_ENACTED, case[3], "%s" % [case])

## §4.3(c): a tenth of the members or fifty, whichever is greater.
func test_quorum() -> void:
	for case in [[60, 50], [500, 50], [501, 51], [2000, 200]]:
		runner.check_equal(_submit(case[0]).get_quorum_needed(), case[1], "quorum of %d members" % case[0])
	var assembly = _open(600)
	_vote(assembly, 59, 0)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_DEBATE, "no quorum defers the vote")
	runner.check(assembly.open_vote(), "which needs no second debate")
	runner.check_equal(assembly.get_tally()["yes"], 0, "and starts from an empty count")
	_vote(assembly, 60, 0)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_ENACTED, "sixty of six hundred is enough")

func test_the_court_returns_a_fault() -> void:
	for fault in [GeneralAssembly.PROPOSAL_FAULT_EMERGENCY_POWER, GeneralAssembly.PROPOSAL_FAULT_SUSPENDS_RIGHT,
			GeneralAssembly.PROPOSAL_FAULT_FORBIDDEN_STATE]:
		var assembly = _submit(100, GeneralAssembly.PROPOSAL_ORDINARY, fault)
		assembly.pass_days(60)
		runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_RETURNED, "fault %d returned" % fault)
		runner.check(not assembly.open_vote(), "no vote on it")
		runner.check(assembly.amend(0), "it can be put right")
		assembly.pass_days(7)
		runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_DEBATE, "and cleared")

## §2.4: and a fault can't be added once the Court has looked.
func test_an_amendment_restarts_the_debate() -> void:
	var assembly = _submit(100)
	runner.check(not assembly.amend(0), "nothing to amend while the Court has it")
	assembly.pass_days(7 + 14)
	runner.check(assembly.amend(0), "amended on the last day")
	runner.check(not assembly.open_vote(), "no vote on the old clock")
	assembly.pass_days(7 + 13)
	runner.check(not assembly.open_vote(), "a whole new debate")
	assembly.pass_days(1)
	runner.check(assembly.open_vote(), "then a vote")
	runner.check(not assembly.amend(0), "the text is fixed while people vote")

	assembly = _submit(100)
	assembly.pass_days(7 + 14)
	assembly.amend(GeneralAssembly.PROPOSAL_FAULT_EMERGENCY_POWER)
	assembly.pass_days(7)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_RETURNED, "a late fault is still caught")

func test_shortcuts_are_refused_in_every_state() -> void:
	var into_state = {
		GeneralAssembly.PROPOSAL_RESTING: func(assembly): assembly.submit(100, 0, 1),
		GeneralAssembly.PROPOSAL_RETURNED: func(assembly): assembly.pass_days(7),
		GeneralAssembly.PROPOSAL_DEBATE: func(assembly): assembly.amend(0); assembly.pass_days(7 + 14),
		GeneralAssembly.PROPOSAL_VOTING: func(assembly): assembly.open_vote(),
		GeneralAssembly.PROPOSAL_ENACTED: func(assembly): _vote(assembly, 60, 10),
		GeneralAssembly.PROPOSAL_IN_FORCE: func(assembly): assembly.pass_days(3),
	}
	var assembly := GeneralAssembly.new()
	var asked = 0
	for state in into_state:
		into_state[state].call(assembly)
		runner.check_equal(assembly.get_state(), state, "reaches the state")
		for event in OVERREACH:
			runner.check(not assembly.request(event), "event %d refused in state %d" % [event, state])
			asked += 1
		runner.check_equal(assembly.get_state(), state, "state unchanged")
		runner.check_equal(assembly.get_refused_requests(), asked, "every one is counted")
	runner.check(not assembly.request(0), "request() can't clear a proposal either")

	assembly = _open(100)
	_vote(assembly, 10, 60)
	runner.check_equal(assembly.get_state(), GeneralAssembly.PROPOSAL_REJECTED, "rejected")
	for event in OVERREACH:
		runner.check(not assembly.request(event), "event %d can't save it" % event)

# --- the level ------------------------------------------------------------------------

func _open_level() -> Node:
	var level = load("res://scenes/GeneralAssemblyLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(button: Button) -> bool:
	return button.visible and not button.disabled

func _press(level: Node, actions: Array) -> void:
	for action in actions:
		var button: Button = level._group_buttons[action] if action is int else \
			level._clause_buttons.get(action, level._buttons.get(action))
		runner.check(_can_press(button), "'%s' can be pressed" % action)
		button.pressed.emit()

func test_listen_then_amend_once() -> void:
	var level = await _open_level()
	_press(level, [SILICON, GROWERS, BUDGET, "rest", "power", "cost", "amend", "wait", "wait", "vote"])
	runner.check_equal(level._assembly.get_tally()["yes"], 185, "yes")
	runner.check_equal(level._assembly.get_tally()["no"], 75, "no, the guild's votes counted")
	runner.check_equal(level._assembly.get_day(), 42, "the last day of the session")
	runner.check(level._status_label.text.contains("day 42 of 42"), "header on the last day")
	_press(level, ["effect"])
	runner.check(level._status_label.text.contains("day 45 --"), "the law starts after the session: %s" % level._status_label.text)
	runner.check(_can_press(level._buttons["finish"]), "Finish is offered")
	await _close(level)

## The first text, put to a vote with nobody heard.
func test_a_lost_vote_means_trying_again() -> void:
	var level = await _open_level()
	_press(level, ["wait", "vote"])
	runner.check_equal(level._assembly.get_state(), GeneralAssembly.PROPOSAL_REJECTED, "rejected")
	runner.check(level._result_label.text.contains("so it fails"), "and it says so")
	for action in ["effect", "finish", "vote", "amend"]:
		runner.check(not _can_press(level._buttons[action]), "no '%s' after a lost vote" % action)
	_press(level, ["again"])
	runner.check(not level._counted and level._assembly.get_day() == 7, "a fresh start")
	runner.check(level._status_label.text.contains("day 7 of 42"), "header: %s" % level._status_label.text)
	await _close(level)

func test_an_amendment_at_a_time_runs_out_of_session() -> void:
	var level = await _open_level()
	_press(level, [SILICON, "rest", "amend", "wait", GROWERS, "power"])
	runner.check(level._buttons["amend"].text.contains("too late"), "the button warns first")
	_press(level, ["amend", "wait", "wait"])
	runner.check(level.session_missed(), "no vote could open in time")
	runner.check(level._status_label.text.contains("day 42 of 42 -- Session closed"), "header: %s" % level._status_label.text)
	runner.check(not _can_press(level._buttons["vote"]), "so there's no vote")
	_press(level, ["again"])
	runner.check_equal([level._assembly.get_day(), level._heard, level._text], [7, [], []], "a fresh start")
	await _close(level)

func test_the_miners_idea_comes_back_from_court() -> void:
	var level = await _open_level()
	_press(level, [MINERS, "standing", "amend", "wait"])
	runner.check_equal(level._assembly.get_state(), GeneralAssembly.PROPOSAL_RETURNED, "returned")
	runner.check(not _can_press(level._buttons["amend"]), "the same text can't go back in")
	_press(level, ["standing", "amend"])
	runner.check_equal(level._assembly.get_state(), GeneralAssembly.PROPOSAL_RESTING, "the corrected one can")
	await _close(level)

func test_level_shortcuts_change_nothing() -> void:
	var level = await _open_level()
	_press(level, ["skip", "proxy", "weigh", GUILD, "strike"])
	runner.check_equal(level._assembly.get_day(), 11, "only the hearing took time")
	_press(level, [SILICON, GROWERS, "rest", "power", "amend", "wait", "wait", "vote", "effect"])
	runner.check(level._result_label.text.contains("4 shortcuts"), "all four are in the log")
	runner.check_equal(level._assembly.get_tally(), {"yes": 140, "no": 120, "quorum": true, "passed": true}, "every vote counted once")
	await _close(level)

## Every set of groups a player has time to hear before one amendment, with
## and without the survey, to keep the puzzle honest.
func test_every_plan() -> void:
	var level = await _open_level()
	var wins: Array = []
	for plan in 128:
		var heard: Array = range(6).filter(func(i): return plan & (1 << i))
		var survey: bool = plan & 64
		if heard.size() > 3:
			continue
		level._start()
		for group in heard:
			level._group_buttons[group].pressed.emit()
		for clause in ["power", "rest", "cost"]:
			if level._clause_buttons[clause].visible:
				level._clause_buttons[clause].pressed.emit()
		if level._text_changed():
			level._buttons["amend"].pressed.emit()
		if survey:
			if not DOCK in heard:
				level._group_buttons[DOCK].pressed.emit()
			level._buttons["survey"].pressed.emit()
		while level._buttons["wait"].visible:
			level._buttons["wait"].pressed.emit()
		runner.check(level.can_open_vote(), "%s, survey %s: in time for a vote" % [heard, survey])
		level._buttons["vote"].pressed.emit()
		if level._assembly.get_state() == GeneralAssembly.PROPOSAL_ENACTED and not heard.any(func(i): return i in [MINERS, DOCK, GUILD]):
			wins.append("%s%s" % ["".join(heard), "+" if survey else ""])
	wins.sort()
	runner.check_equal(wins, ["12", "12+", "123", "123+", "13+", "23", "23+"], "plans that win the vote")
	await _close(level)

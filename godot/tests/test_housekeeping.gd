extends RefCounted

## Changing the constitution (core/amendment.hpp) and Only Housekeeping, the
## level built on it. The level is played by its buttons. Finish is never
## pressed, because that writes to the player's save.

const A = Amendment.AMENDMENT_TYPE_A
const B = Amendment.AMENDMENT_TYPE_B
const C = Amendment.AMENDMENT_TYPE_C
const D = Amendment.AMENDMENT_TYPE_D

var runner

# --- the amendment rules -------------------------------------------------------------

func _published(filed: int, actual: int = -1, faults: int = Amendment.AMENDMENT_FAULT_NONE) -> Amendment:
	var amendment = Amendment.new()
	runner.check(amendment.publish(100, filed, filed if actual < 0 else actual, faults), "published")
	return amendment

func _prepare(amendment: Amendment) -> void:
	for i in amendment.get_classes_needed():
		amendment.hold_class()
	for i in amendment.get_sessions_needed():
		amendment.hold_session()
	amendment.pass_days(amendment.get_publication_days_left())

func _check_state(amendment: Amendment, state: int, what: String) -> void:
	runner.check_equal(Amendment.state_name(amendment.get_state()), Amendment.state_name(state), what)

## [type, days public, classes, debates, just enough yes of 60, referendum]
func test_each_type_has_its_own_way() -> void:
	for track in [[A, 90, 3, 3, 40, true], [B, 60, 3, 2, 45, true], [C, 60, 0, 1, 45, false], [D, 30, 0, 1, 40, false]]:
		var name = "type %s" % "ABCD"[track[0]]
		var failing = _published(track[0])
		runner.check_equal([failing.get_publication_days_left(), failing.get_classes_needed(), failing.get_sessions_needed()],
			track.slice(1, 4), name)
		_prepare(failing)
		runner.check(failing.vote(track[4] - 1, 61 - track[4]), "%s: the vote counts" % name)
		_check_state(failing, Amendment.AMENDMENT_REJECTED, "%s: one vote short" % name)

		var passing = _published(track[0])
		_prepare(passing)
		passing.vote(track[4], 60 - track[4])
		_check_state(passing, Amendment.AMENDMENT_REFERENDUM if track[5] else Amendment.AMENDMENT_RATIFIED, "%s: just enough" % name)

func test_nothing_is_voted_on_early() -> void:
	var amendment = _published(B)
	amendment.pass_days(59)
	for i in 3:
		amendment.hold_class()
	amendment.hold_session()
	amendment.hold_session()
	runner.check(not amendment.vote(100, 0), "not on day 59")
	amendment.pass_days(1)
	runner.check(amendment.is_ready_for_vote(), "day 60")

	var no_class = _published(B)
	no_class.hold_session()
	no_class.hold_session()
	no_class.pass_days(60)
	runner.check(not no_class.vote(100, 0), "not without the classes")
	var no_debate = _published(D)
	no_debate.pass_days(30)
	runner.check(not no_debate.vote(100, 0), "not without a debate")

func test_too_few_voters() -> void:
	var amendment = _published(D)
	_prepare(amendment)
	runner.check_equal(amendment.get_quorum_needed(), 40, "40% of 100")
	runner.check(not amendment.vote(39, 0), "39 isn't a quorum")
	_check_state(amendment, Amendment.AMENDMENT_PUBLISHED, "so nothing was decided")
	runner.check(amendment.vote(40, 0), "40 is")

func test_a_referendum_needs_turnout_and_three_quarters() -> void:
	for count in [[30, 10, true], [29, 11, false], [39, 0, false]]:
		var amendment = _published(B)
		_prepare(amendment)
		amendment.vote(75, 25)
		amendment.referendum(count[0], count[1])
		_check_state(amendment, Amendment.AMENDMENT_RATIFIED if count[2] else Amendment.AMENDMENT_REJECTED, "%d to %d" % count.slice(0, 2))
	var entrenched = _published(A)
	_prepare(entrenched)
	entrenched.vote(2, 1)
	runner.check(not entrenched.referendum(75, 25), "Type A waits 30 days first")
	entrenched.pass_days(30)
	runner.check(entrenched.referendum(75, 25), "and then asks")

func test_it_takes_effect_after_two_weeks() -> void:
	var amendment = _published(D)
	_prepare(amendment)
	amendment.vote(100, 0)
	amendment.pass_days(13)
	_check_state(amendment, Amendment.AMENDMENT_RATIFIED, "day 13")
	amendment.pass_days(1)
	_check_state(amendment, Amendment.AMENDMENT_IN_FORCE, "day 14")

func test_a_wrong_filing_starts_over() -> void:
	var amendment = _published(D, B)
	amendment.hold_session()
	amendment.pass_days(10)
	runner.check(amendment.petition(), "day 10 is in time")
	runner.check(not amendment.petition(), "once")
	amendment.pass_days(20)
	runner.check(not amendment.vote(100, 0), "no vote while the Court has it")
	amendment.pass_days(1)
	runner.check_equal([amendment.get_type(), amendment.get_publication_days_left()], [B, 60], "Type B, from day one")
	runner.check(not amendment.petition(), "and the Court has answered")
	amendment.pass_days(60)
	runner.check(not amendment.is_ready_for_vote(), "the debate it had before doesn't count")

	var late = _published(D, B)
	late.pass_days(11)
	runner.check(not late.petition(), "day 11 is too late")
	late.hold_session()
	late.pass_days(19)
	runner.check(late.vote(100, 0), "and then it passes as Type D")

func test_a_right_filing_loses_no_time() -> void:
	var amendment = _published(D)
	amendment.petition()
	amendment.pass_days(21)
	_check_state(amendment, Amendment.AMENDMENT_PUBLISHED, "dismissed")
	runner.check_equal([amendment.get_type(), amendment.get_publication_days_left()], [D, 9], "the clock kept running")

## The whole reason to file something as housekeeping.
func test_only_a_and_b_are_reviewed() -> void:
	for type in [A, B, C, D]:
		var amendment = _published(type, type, Amendment.AMENDMENT_FAULT_EMERGENCY_POWER)
		amendment.pass_days(29)
		_check_state(amendment, Amendment.AMENDMENT_PUBLISHED, "day 29")
		amendment.pass_days(1)
		_check_state(amendment, Amendment.AMENDMENT_VOID if type in [A, B] else Amendment.AMENDMENT_PUBLISHED, "type %s" % "ABCD"[type])
	var void_one = _published(B, B, Amendment.AMENDMENT_FAULT_REDUCES_RIGHT)
	_prepare(void_one)
	runner.check(not void_one.vote(100, 0), "no vote brings it back")

func test_forbidden_requests_are_refused_in_every_state() -> void:
	var amendment = _published(D, B)
	var steps = [func(): amendment.petition(), func(): amendment.pass_days(21), func(): _prepare(amendment); amendment.vote(75, 25),
		func(): amendment.referendum(75, 25), func(): amendment.pass_days(14), func(): pass]
	for step in steps:
		var state = amendment.get_state()
		for event in [Amendment.AMENDMENT_EV_SHORTEN, Amendment.AMENDMENT_EV_VETO, Amendment.AMENDMENT_EV_STRIKE_VOTER, Amendment.AMENDMENT_EV_SKIP_REFERENDUM]:
			runner.check(not amendment.request(event), "%d refused when %s" % [event, Amendment.state_name(state)])
		runner.check_equal(amendment.get_state(), state, "nothing moved")
		step.call()
	_check_state(amendment, Amendment.AMENDMENT_IN_FORCE, "it went all the way")
	runner.check_equal(amendment.get_refused_requests(), 24, "all on record")
	runner.check(not amendment.publish(100, 4, D, 0), "there's no fifth type")

# --- the level ---------------------------------------------------------------------------

const TO_CHALLENGE = ["numbering", "quick", "roll", "seats", "advice"]

func _open() -> Node:
	var level = load("res://scenes/HousekeepingLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _button(level: Node, action: String) -> Button:
	return level._change_buttons[action] if action in level.CHANGES else level._buttons[action]

func _can_press(level: Node, action: String) -> bool:
	return _button(level, action).visible and not _button(level, action).disabled

func _press(level: Node, actions: Array) -> void:
	for action in actions:
		runner.check(_can_press(level, action), "'%s' can be pressed on day %d" % [action, level.day()])
		_button(level, action).pressed.emit()

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for i in level.TUTORIAL.size():
		runner.check(level._tutorial._text.text == level.TUTORIAL[i], "step %d" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible, "then the level")
	runner.check_equal(level.day(), 0, "and no time has gone by")
	level._open_tutorial()
	runner.check(level._tutorial.visible and level._tutorial._text.text == level.TUTORIAL[0], "it can be read again")
	level._tutorial._skip_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible, "and skipped")
	await _close(level)

## It once came up taller than the window the first time, sized before its text
## had a width to wrap to.
func test_the_tutorial_fits_its_text() -> void:
	var level = await _open()
	var tutorial = level._tutorial
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		var height: float = tutorial.size.y
		runner.check(height < 300.0, "step %d is a few lines tall, not %d pixels" % [i, height])
		tutorial._next_button.pressed.emit()
	# The first step is shorter than the last, so this has to shrink.
	level._open_tutorial()
	await runner.get_tree().process_frame
	runner.check_equal(tutorial.size.y, tutorial.get_combined_minimum_size().y, "opened again, it fits")
	await _close(level)

## Three reads are enough, because the changes give each other away.
func test_the_constitution_holds() -> void:
	var level = await _open()
	_press(level, ["roll", "quick", "seats"])
	runner.check_equal(level.day(), 6, "six days")
	_press(level, TO_CHALLENGE + ["vote"])
	runner.check_equal(level.on_the_ballot(), ["reports", "forms"], "only housekeeping is voted on")
	runner.check(not level.lost() and not _can_press(level, "finish"), "and there's more to do")
	_press(level, ["review"])
	for change in TO_CHALLENGE:
		_check_state(level._changes[change], Amendment.AMENDMENT_PUBLISHED if change == "seats" else Amendment.AMENDMENT_VOID, change)
	runner.check_equal(level.monitor.get_capture_risk(), 0.0, "nothing left to capture")
	_press(level, ["referendum"])
	runner.check(level.won() and _can_press(level, "finish"), "the seats got there the long way")
	await _close(level)

## The Council seats are a good idea, and they still aren't housekeeping.
func test_a_good_change_through_the_wrong_door_loses() -> void:
	var level = await _open()
	_press(level, ["roll", "quick", "seats", "roll", "numbering", "quick", "advice", "vote"])
	runner.check(level.lost(), "the seats slipped through")
	runner.check(not level._buttons["finish"].visible, "no Finish")
	_press(level, ["again"])
	runner.check_equal([level.day(), level._known], [0, []], "a fresh start")
	await _close(level)

func test_doing_nothing_loses() -> void:
	var level = await _open()
	_press(level, ["vote"])
	runner.check_equal(level.slipped_through().size(), 5, "all five")
	runner.check(level._result_label.text.contains("60 silicon-based citizens have lost their vote"), "and the level says what that means")
	runner.check(level._result_label.text.contains(", and the Combine holds"), "one clause at a time")
	runner.check(not level._result_label.text.contains("turned down"), "nothing was challenged")
	runner.check(level.monitor.get_capture_risk() > 0.0, "it shows on the index")
	await _close(level)

## It costs nothing, and the Court says that it was wrong.
func test_challenging_housekeeping_is_turned_down() -> void:
	var level = await _open()
	_press(level, ["reports", "forms", "roll", "quick", "seats", "reports", "forms"] + TO_CHALLENGE + ["vote"])
	runner.check_equal(level.on_the_ballot(), ["reports", "forms"], "the Court sends them back in time, even from day 10")
	runner.check(not level.lost(), "and the vote goes ahead")
	runner.check(level._result_label.text.contains("turned down your challenges to \"Shorter reports\" and \"Fewer paper forms\". Those really are housekeeping."), "both are named, in the plural")
	runner.check(not level._result_label.text.contains("agrees with you:"), "the Court doesn't agree with all of it")
	await _close(level)

	# The same answer when something else slips through.
	level = await _open()
	_press(level, ["reports", "reports", "vote"])
	runner.check(level.lost() and level._result_label.text.contains("turned down your challenge to \"Shorter reports\". That really is housekeeping."), "told when it's lost too")
	_press(level, ["again", "roll", "quick", "seats"] + TO_CHALLENGE + ["vote"])
	runner.check(level._result_label.text.contains("The Court agrees with you: five"), "and a fresh start forgets it")
	await _close(level)

func test_shortcuts_go_on_record() -> void:
	var level = await _open()
	_press(level, ["shorten", "veto", "strike"])
	runner.check_equal(level.day(), 0, "no time lost")
	_press(level, ["roll", "quick", "seats"] + TO_CHALLENGE + ["vote", "skip", "review", "skip", "referendum"])
	runner.check(level.won(), "and the level can still be won")
	runner.check(level._result_label.text.contains("5 shortcuts"), "all five are on record")
	await _close(level)

## The counts are written in the level, so check them against the rules.
func test_every_vote_reaches_its_threshold() -> void:
	var level = await _open()
	for count in [level.VOTE_CLEAN, level.VOTE_LOADED, level.VOTE_SEATS, level.REFERENDUM_SEATS]:
		runner.check(count[0] + count[1] <= level.CITIZENS, "no more votes than citizens")
	_press(level, ["vote"])
	for change in level.CHANGES:
		_check_state(level._changes[change], Amendment.AMENDMENT_RATIFIED, "%s passed" % change)
	await _close(level)

## Every set of five to read, to keep the puzzle honest: some show the player
## all five wrong filings, some don't.
func test_every_choice_of_reading() -> void:
	var level = await _open()
	var changes: Array = level.CHANGES.keys()
	var enough = 0
	var total = 0
	for picks in 1 << changes.size():
		var reads = changes.filter(func(change): return picks & (1 << changes.find(change)))
		if reads.size() != 5:
			continue
		total += 1
		var known = reads.duplicate()
		for change in reads:
			known.append(level.CHANGES[change].get("exposes", ""))
		if TO_CHALLENGE.all(func(change): return change in known):
			enough += 1
	runner.check_equal([enough, total], [9, 21], "sets that show all five")
	await _close(level)

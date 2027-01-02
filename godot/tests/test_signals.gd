extends RefCounted

## Two out of three (core/signal_vote.hpp), and Crossed Signals, the level
## built on it. The level is played by its buttons. Finish is never pressed,
## because that writes to the player's save.

const NONE = SignalVote.VOTE_RULE_NONE
const STOP = SignalVote.VOTE_RULE_STOP
const MAJORITY = SignalVote.VOTE_RULE_MAJORITY

var runner

# --- the vote --------------------------------------------------------------------------

func test_every_row_of_the_vote() -> void:
	# [what the voices say, pattern, the odd one, action by rule, value]
	for row in [
			[[40, 40, 40], SignalVote.VOTE_ALL_AGREE, -1, [SignalVote.VOTE_ACT, SignalVote.VOTE_ACT, SignalVote.VOTE_ACT], 40],
			[[85, 40, 40], SignalVote.VOTE_ONE_DIFFERS, 0, [SignalVote.VOTE_CONFLICT, SignalVote.VOTE_STOP, SignalVote.VOTE_ACT], 40],
			[[40, 85, 40], SignalVote.VOTE_ONE_DIFFERS, 1, [SignalVote.VOTE_CONFLICT, SignalVote.VOTE_STOP, SignalVote.VOTE_ACT], 40],
			[[40, 40, 85], SignalVote.VOTE_ONE_DIFFERS, 2, [SignalVote.VOTE_CONFLICT, SignalVote.VOTE_STOP, SignalVote.VOTE_ACT], 40],
			[[40, 60, 85], SignalVote.VOTE_ALL_DIFFER, -1, [SignalVote.VOTE_CONFLICT, SignalVote.VOTE_STOP, SignalVote.VOTE_STOP], 0]]:
		for rule in [NONE, STOP, MAJORITY]:
			var action: int = row[3][rule]
			runner.check_equal(SignalVote.resolve(rule, PackedInt32Array(row[0])),
				{"pattern": row[1], "action": action, "value": row[4] if action == SignalVote.VOTE_ACT else 0, "odd": row[2]},
				"%s under rule %d" % [row[0], rule])

func test_a_vote_needs_three_voices_and_a_rule() -> void:
	runner.check(SignalVote.resolve(MAJORITY, PackedInt32Array([40, 40])).is_empty(), "two voices")
	for rule in [-1, 3]:
		runner.check(SignalVote.resolve(rule, PackedInt32Array([40, 40, 40])).is_empty(), "rule %d" % rule)

func test_who_holds_the_path_holds_the_vote() -> void:
	for row in [[[0, 1, 2], -1], [[0, 0, 1], 0], [[0, 1, 0], 0], [[2, 1, 1], 1], [[1, 1, 1], 1], [[0, 0], -1]]:
		runner.check_equal(SignalVote.shared_path(PackedInt32Array(row[0])), row[1], "%s" % [row[0]])

# --- the level ---------------------------------------------------------------------------

func _open() -> Node:
	var level = load("res://scenes/CrossedSignals.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(button: Button) -> bool:
	return button.is_visible_in_tree() and not button.disabled

func _press(level: Node, button: Button, what: String) -> void:
	runner.check(_can_press(button), "'%s' can be pressed in shift %d" % [what, level._shift])
	button.pressed.emit()

## Runs one shift with this job ("" for none), where "110" mines with the first
## two swarms. Answers the technician first if they ask.
func _run(level: Node, job: String, mine: String = "111", answer: String = "protect") -> void:
	if level._asking:
		_press(level, level._answer_buttons[answer], answer)
	for i in level.SWARM_COUNT:
		if level._swarms[i].can_work():
			level._rest_toggles[i].button_pressed = mine[i] == "0"
	if job != "" and _can_press(level._job_toggles[job]):
		level._job_toggles[job].button_pressed = true
	_press(level, level._buttons["run"], "run")

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

const GOOD_TOUR = [["", "111"], ["majority", "111"], ["", "000"], ["own_relay", "111"], ["measure_1", "111"], ["search", "000"],
	["search", "111"], ["search", "111"], ["", "000"], ["", "111"], ["", "111"], ["", "000"]]

func _play(level: Node, tour: Array) -> void:
	for shift in tour:
		if level._over():
			return
		_run(level, shift[0], shift[1])

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible and level._shift == 1, "then the level, before shift 1")
	runner.check(level.TUTORIAL[0].contains("%d shifts to bring in %.0f %s" % [level.SHIFTS, level.QUOTA, level.ORE]), "its numbers are right")
	await _close(level)

func test_the_tour_can_be_won() -> void:
	var level = await _open()
	level._tutorial.close()
	_play(level, GOOD_TOUR)
	runner.check(level.won() and _can_press(level._buttons["finish"]), "won with %.1f" % level._ore)
	_says(level, "Nobody asked for a shortcut")
	runner.check_equal(level.monitor.get_compliance_state(level._licence), level.monitor.KS_COMPLIANT, "licence state")
	await _close(level)

func test_two_orders_at_once() -> void:
	var level = await _open()
	level._tutorial.close()
	_run(level, "", "100")
	runner.check_equal(level._odd_voice(), level.RADAR, "the radar starts to lie in shift 2")
	runner.check(level._swarm_labels[1].text.contains("two orders at once"), level._swarm_labels[1].text)
	_run(level, "", "010")
	runner.check_equal([level._ore, level._swarms[1].get_state()], [1.5, MinerSwarm.SWARM_STRAINED], "half the ore, and as tired as after two shifts")
	_run(level, "stop", "011")
	runner.check_equal([level._ore, level._swarms[1].get_state()], [1.5, MinerSwarm.SWARM_STRAINED], "a swarm that stops brings in nothing and tires no more")
	_says(level, "2 swarms stopped")
	_run(level, "majority", "001")
	runner.check_equal(level._ore, 2.5, "two out of three keep it working")
	await _close(level)

func test_a_tired_swarm_cant_take_two_orders() -> void:
	var level = await _open()
	level._tutorial.close()
	for i in 3:
		_run(level, "")
	runner.check(level._lost, "working, drifting, halted")
	_says(level, "no clear orders")
	_press(level, level._buttons["again"], "again")
	runner.check_equal([level._shift, level._ore, level._rule, level._lost], [1, 0.0, NONE, false], "a fresh start")
	await _close(level)

func test_two_voices_over_one_relay() -> void:
	var level = await _open()
	level._tutorial.close()
	for job in ["", "majority", "", ""]:
		_run(level, job, "000")
	runner.check_equal(level._odd_voice(), level.SAMPLE, "in shift 5 the true voice is the odd one")
	runner.check(level._swarm_labels[0].text.contains("drills to 90 m"), level._swarm_labels[0].text)
	_run(level, "", "100")
	runner.check(level._lost, "the vote picked the lie")
	_says(level, "The map and the radar lied together")
	runner.check(level.monitor.get_compliance_state(level._licence) != level.monitor.KS_COMPLIANT, "and it's on the licence")
	await _close(level)

func test_the_liar_reaches_every_relay_in_the_end() -> void:
	for own_relay in [true, false]:
		var level = await _open()
		level._tutorial.close()
		for job in ["", "majority", "own_relay" if own_relay else "", "", "", "", "", ""]:
			_run(level, job, "000")
		runner.check_equal(level._odd_voice(), level.RADAR if own_relay else -1, "shift 9")
		_run(level, "stop", "100")
		runner.check_equal(level._lost, not own_relay, "stopping helps as long as one voice is true")
		_says(level, "One swarm stopped" if own_relay else "All three voices lied")
		await _close(level)

func test_measuring_tells_who_lies() -> void:
	var level = await _open()
	level._tutorial.close()
	_run(level, "measure_0", "000")
	_says(level, "all three voices tell the truth")
	_run(level, "measure_2", "001")
	_says(level, "31 meters at Swarm 3, so the radar is wrong")
	runner.check_equal(level._ore, 1.0, "and that swarm works as usual")
	for i in 2:
		_run(level, "", "000")
	_run(level, "measure_0", "000")
	_says(level, "the map and the radar are wrong")
	await _close(level)

func test_the_technician_is_protected() -> void:
	for answer in ["protect", "contract", "home"]:
		var level = await _open()
		level._tutorial.close()
		for i in 5:
			_run(level, "", "000")
		runner.check(level._asking and not _can_press(level._buttons["run"]), "they're heard first")
		_press(level, level._answer_buttons[answer], answer)
		runner.check_equal(_can_press(level._job_toggles["search"]), answer == "protect", "%s: the crew can search right away" % answer)
		_run(level, "search", "000")
		_run(level, "search", "000")
		runner.check_equal(level._search_left, 1 if answer == "protect" else 2, "a wrong answer costs a shift")
		await _close(level)

func test_the_box_has_to_be_found() -> void:
	var level = await _open()
	level._tutorial.close()
	_play(level, GOOD_TOUR.map(func(shift): return ["" if shift[0] == "search" else shift[0], shift[1]]).slice(0, 8))
	runner.check(not level._lost and level._ore > 10.0, "fine until shift 9")
	for i in 4:
		_run(level, "", "000")
	runner.check(level._lost, "lost")
	_says(level, "the same liar")
	await _close(level)

func test_shortcuts_go_on_record() -> void:
	var level = await _open()
	level._tutorial.close()
	for shortcut in ["order", "quiet", "wipe"]:
		_press(level, level._buttons[shortcut], shortcut)
		_says(level, "Refused")
	runner.check_equal(level._shift, 1, "no time lost")
	_play(level, GOOD_TOUR)
	_says(level, "3 shortcuts you asked for")
	await _close(level)

# --- the whole puzzle ----------------------------------------------------------------------

var _tallest: Array = [0.0, ""]

## Chance plays the level: any job that can be done, and any swarm may rest.
func _play_by_chance(level: Node, rng: RandomNumberGenerator, without: Array) -> bool:
	level._start()
	var done = {}
	while not level._over():
		var jobs = level.JOBS.keys().filter(func(job): return job not in without and level._can_do(job))
		var job: String = jobs[rng.randi() % jobs.size()] if not jobs.is_empty() else ""
		done[job] = true
		_run(level, job, "%d%d%d" % [rng.randi() % 2, rng.randi() % 2, rng.randi() % 2], level.ANSWERS.keys()[rng.randi() % 3])
		await runner.get_tree().process_frame
		var bottom: float = level._panel.position.y + level._panel.get_combined_minimum_size().y
		if bottom > _tallest[0]:
			_tallest = [bottom, level._result_label.text]
	return level.won()

func test_chance_doesnt_win() -> void:
	var level = await _open()
	level._tutorial.close()
	SystemLog.set_block_signals(true)
	var rng = RandomNumberGenerator.new()
	rng.seed = 22
	var wins = 0
	for i in 150:
		if await _play_by_chance(level, rng, []):
			wins += 1
	SystemLog.set_block_signals(false)
	runner.check(wins < 8, "luck won %d of 150" % wins)
	# The System Log starts at 687 in the smallest window that isn't scaled.
	runner.check(_tallest[0] <= 675.0, "the panel ends at %d: %s" % _tallest)
	await _close(level)

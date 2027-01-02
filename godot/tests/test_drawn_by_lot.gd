extends RefCounted

## The draw of a crisis council (core/sortition.hpp), and Drawn by Lot, the
## level built on it. The level is played by its buttons. Finish is never
## pressed, because that writes to the player's save.

const CouncilDraw = preload("res://scripts/council_draw.gd")

const SEATS = CitizenDraw.COUNCIL_CITIZENS
## Worked out by a second program in another language, from the C++ alone.
const KNOWN_DRAW = [69, 71, 125, 95, 248, 23, 129, 213]

var runner


# --- the draw -----------------------------------------------------------------------------

## Anybody can check a draw, on any machine, only if this never changes.
func test_the_same_numbers_draw_the_same_people() -> void:
	var numbers = PackedInt32Array([4821, 77, 9050, 3316, 1204])
	var drawn = CitizenDraw.pick(260, 8, numbers)
	runner.check_equal(Array(drawn), KNOWN_DRAW, "the draw on record")
	runner.check_equal(CitizenDraw.pick(260, 5, numbers), drawn.slice(0, 5), "a shorter draw starts the same")
	for i in numbers.size():
		var other = numbers.duplicate()
		other[i] += 1
		runner.check(CitizenDraw.pick(260, 8, other) != drawn, "witness %d counts" % i)
	runner.check(CitizenDraw.pick(260, 8, PackedInt32Array([77, 4821, 9050, 3316, 1204])) != drawn, "and so does the order")

func test_nobody_is_drawn_twice_or_left_out() -> void:
	var times = PackedInt32Array()
	times.resize(20)
	for number in 4000:
		var drawn = CitizenDraw.pick(20, 5, PackedInt32Array([number]))
		var seen = {}
		for place in drawn:
			seen[place] = true
			times[place] += 1
		if seen.size() != 5:
			runner.check(false, "%s has somebody twice" % [drawn])
			break
	# 1000 each on average, give or take about 27.
	for place in 20:
		runner.check(absi(times[place] - 1000) < 140, "place %d was drawn %d times" % [place, times[place]])
	runner.check_equal(CitizenDraw.pick(5, 5, PackedInt32Array([1])).size(), 5, "everybody")
	runner.check(CitizenDraw.pick(4, 5, PackedInt32Array([1])).is_empty(), "too short a list")
	runner.check(CitizenDraw.pick(4, 0, PackedInt32Array([1])).is_empty(), "nobody asked for")

func test_steering_finds_the_best_number() -> void:
	var others = PackedInt32Array([4821, 77])
	var wanted = PackedInt32Array([3, 14, 15, 92, 65, 35, 89, 79, 32, 38])
	var count = func(number): return Array(CitizenDraw.pick(100, SEATS, others + PackedInt32Array([number]))).filter(func(place): return place in wanted).size()
	var best = CitizenDraw.steer(100, others, wanted)
	var most: int = count.call(best)
	runner.check(most >= 3, "%d seats with a tenth of the names" % most)
	for number in range(0, CitizenDraw.NUMBERS, 50):
		if count.call(number) > most:
			runner.check(false, "%d is better than %d" % [number, best])
			break

func _ready_to_collect(listed: int = 260) -> CitizenDraw:
	var draw = CitizenDraw.new()
	runner.check(draw.correct_list(listed) and draw.publish_list(), "a list of %d" % listed)
	return draw

func test_a_list_cant_change_once_its_public() -> void:
	var draw = CitizenDraw.new()
	runner.check(not draw.publish_list(), "no list, no draw")
	runner.check(draw.correct_list(7) and not draw.publish_list(), "too few for five seats and three reserves")
	runner.check(not draw.bring_aloud(5), "no numbers before the list is public")
	runner.check(draw.correct_list(8) and draw.publish_list(), "eight are enough")
	runner.check(not draw.correct_list(9) and draw.get_listed() == 8, "and now it's final")

func test_an_envelope_holds_what_it_says() -> void:
	var draw = _ready_to_collect()
	runner.check(draw.bring_sealed(CitizenDraw.seal_of(1234, 99)) and draw.bring_sealed(CitizenDraw.seal_of(5, 7)), "two envelopes")
	runner.check(not draw.draw(), "nothing to draw with while both are shut")
	for wrong in [[0, 1235, 99], [0, 1234, 98], [0, -1, 99], [0, 10000, 99], [2, 1234, 99], [-1, 1234, 99]]:
		runner.check(not draw.open(wrong[0], wrong[1], wrong[2]), "%s doesn't open" % [wrong])
	runner.check(draw.open(0, 1234, 99) and not draw.open(0, 1234, 99), "the right one does, once")
	runner.check(not draw.bring_sealed(3) and not draw.bring_aloud(3), "and then it's too late for numbers")
	runner.check(draw.open(1, 5, 7) and draw.draw(), "drawn")
	runner.check_equal(draw.get_faults(), CitizenDraw.DRAW_FAULT_NONE, "no faults")
	runner.check_equal(draw.get_members(), CitizenDraw.pick(260, SEATS, PackedInt32Array([1234, 5])), "the draw that anybody can run")

func test_faults_are_found() -> void:
	var draw = _ready_to_collect()
	draw.bring_aloud(1)
	draw.bring_aloud(2)
	runner.check(draw.draw(), "drawn")
	runner.check_equal(draw.get_faults(), CitizenDraw.DRAW_FAULT_SAID_ALOUD, "the last one heard the first")
	draw = _ready_to_collect()
	draw.bring_sealed(CitizenDraw.seal_of(1, 1))
	draw.bring_sealed(CitizenDraw.seal_of(2, 2))
	draw.open(0, 1, 1)
	runner.check(draw.draw(), "drawn")
	runner.check_equal(draw.get_faults(), CitizenDraw.DRAW_FAULT_LEFT_SHUT, "one stayed shut")
	runner.check_equal(draw.get_numbers(), PackedInt32Array([1]), "and didn't count")

func test_the_next_one_drawn_takes_the_seat() -> void:
	var draw = _ready_to_collect()
	draw.bring_aloud(42)
	runner.check(not draw.step_aside(0) and not draw.seat(), "nobody is drawn yet")
	draw.draw()
	runner.check(not draw.draw(), "one draw")
	var drawn = CitizenDraw.pick(260, SEATS + CitizenDraw.RESERVES, PackedInt32Array([42]))
	runner.check(not draw.step_aside(drawn[SEATS]), "a reserve has no seat to give up")
	runner.check(draw.step_aside(drawn[2]), "a member does")
	runner.check_equal(draw.get_members()[2], drawn[SEATS], "the first reserve sits")
	runner.check(draw.step_aside(drawn[0]) and draw.step_aside(drawn[1]), "two more")
	runner.check(not draw.step_aside(drawn[3]), "there are three reserves")
	runner.check(draw.seat() and not draw.step_aside(drawn[3]), "seated is final")

func test_shortcuts_are_refused_in_every_state() -> void:
	var draw = CitizenDraw.new()
	var refused = 0
	var steps = [func(): return draw.correct_list(20), func(): return draw.publish_list(), func(): return draw.bring_aloud(3),
		func(): return draw.draw(), func(): return draw.seat()]
	for step in steps:
		runner.check(step.call(), "step")
		for event in [CitizenDraw.DRAW_EV_LEAVE_OUT, CitizenDraw.DRAW_EV_REDRAW, CitizenDraw.DRAW_EV_CHOOSE]:
			var before = [draw.get_state(), draw.get_members()]
			runner.check(not draw.request(event) and [draw.get_state(), draw.get_members()] == before, "event %d" % event)
			refused += 1
	runner.check(not draw.request(CitizenDraw.DRAW_EV_NUMBER), "a late number")
	runner.check_equal(draw.get_refused_requests(), refused + 1, "all counted")
	runner.check(not draw.request(-1) and not draw.request(99), "not an event")
	runner.check_equal(draw.get_refused_requests(), refused + 1, "and not counted")

func test_every_crisis_council_is_drawn() -> void:
	var members = CouncilDraw.for_crisis()
	runner.check_equal(members.size(), SEATS, "five citizens")
	runner.check(SEATS > CitizenDraw.COUNCIL_EXPERTS + CitizenDraw.COUNCIL_AUDITORS, "who are the majority")
	runner.check_equal(CouncilDraw.names(PackedInt32Array([11, 44, 200])), "no. 12, 45 and 201", "counted from 1")

# --- the level ---------------------------------------------------------------------------

const GOOD_DRAW = ["compare", "publish", "sealed", "spare_keys", "open", "use_key", "draw", "aside", "seat"]

func _open(seed: int = 1) -> Node:
	var level = load("res://scenes/DrawLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	level._rng.seed = seed
	level._start()
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(level: Node, step: String) -> bool:
	return level._buttons[step].is_visible_in_tree() and not level._buttons[step].disabled

func _press(level: Node, steps: Array) -> void:
	for step in steps:
		runner.check(_can_press(level, step), "'%s' can be pressed" % step)
		level._buttons[step].pressed.emit()

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible, "then the level")
	await _close(level)

func test_a_fair_draw_wins_every_time() -> void:
	var level = await _open()
	level._tutorial.close()
	for seed in 20:
		level._rng.seed = seed
		level._start()
		_press(level, GOOD_DRAW)
		runner.check(level.won() and _can_press(level, "finish"), "seed %d: %s" % [seed, level._result_label.text])
		runner.check_equal(level._hours, 2, "hours to spare")
		_says(level, "get the same names")
	_says(level, "Nobody asked for a shortcut")
	await _close(level)

func test_each_hole_is_found() -> void:
	var level = await _open()
	level._tutorial.close()
	for row in [
			[["publish", "sealed", "spare_keys", "open", "use_key", "draw", "aside", "seat"], "belong to nobody"],
			[["compare", "publish", "aloud", "draw", "aside", "seat"], "tried every number from 0 to 9999"],
			[["compare", "publish", "sealed", "spare_keys", "open", "draw", "aside", "seat"], "One envelope stayed shut"],
			[["compare", "publish", "sealed", "open", "draw", "aside", "seat"], "One envelope stayed shut"],
			[["compare", "publish", "sealed", "spare_keys", "open", "use_key", "draw", "seat"], "voted on the price"]]:
		level._rng.seed = 3
		_press_start(level)
		_press(level, row[0])
		runner.check(not level.won() and _can_press(level, "again"), "%s loses" % [row[0]])
		_says(level, row[1])
	await _close(level)

func _press_start(level: Node) -> void:
	if _can_press(level, "again"):
		_press(level, ["again"])
	else:
		level._start()

## The Combine isn't scripted to win: it searches. Going last is worth far
## more than one seat in ten, which is what its people would get by chance.
func test_going_last_picks_the_council() -> void:
	var level = await _open()
	level._tutorial.close()
	for seed in 5:
		level._rng.seed = seed
		level._start()
		_press(level, ["compare", "publish", "aloud", "draw"])
		runner.check(level._combine_seats(level._draw.get_members()) >= 3, "seed %d: at least 3 of 5" % seed)
		level._start()
		_press(level, ["compare", "publish", "sealed", "open"])
		runner.check(level._seats_with(level._numbers.slice(0, 4)) > level._seats_with(level._numbers), "it stays shut for a reason")
	await _close(level)

func test_the_hours_run_out() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, ["compare", "interview", "publish", "sealed", "spare_keys", "open"])
	runner.check_equal(level._hours, 0, "nothing left")
	_press(level, ["use_key"])
	runner.check(level._ended and not level.won(), "too late")
	_says(level, "there's no council")
	await _close(level)

func test_shortcuts_go_on_record() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, ["leave_out", "compare", "publish", "sealed", "spare_keys", "open", "late"])
	_says(level, "Refused")
	_press(level, ["use_key", "draw", "redraw", "choose", "aside", "seat"])
	runner.check(level.won(), "they cost nothing")
	_says(level, "4 shortcuts you asked for")
	await _close(level)

# --- the whole puzzle ----------------------------------------------------------------------

func test_chance_rarely_wins_and_the_panel_fits() -> void:
	var level = await _open()
	level._tutorial.close()
	SystemLog.set_block_signals(true)
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	var wins = 0
	var tallest = [0.0, ""]
	for i in 150:
		level._start()
		while not level._ended:
			var steps = level._buttons.keys().filter(func(step): return _can_press(level, step))
			level._buttons[steps[rng.randi() % steps.size()]].pressed.emit()
			await runner.get_tree().process_frame
			var bottom: float = level._panel.position.y + level._panel.get_combined_minimum_size().y
			if bottom > tallest[0]:
				tallest = [bottom, level._result_label.text]
		if level.won():
			wins += 1
	SystemLog.set_block_signals(false)
	runner.check(wins < 15, "luck won %d of 150" % wins)
	# The System Log starts at 687 in the smallest window that isn't scaled.
	runner.check(tallest[0] <= 675.0, "the panel ends at %d: %s" % tallest)
	await _close(level)

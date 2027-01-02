extends RefCounted

## Adopting the Code (core/code_adoption.hpp), and Day One, the level built on
## it. The level is played by its buttons. Finish is never pressed, because
## that writes to the player's save.

const OPEN = CodeAdoption.ADOPTION_OPEN
const ALTERED = CodeAdoption.ADOPTION_ALTERED
const COUNCIL = CodeAdoption.ADOPTION_COUNCIL
const ESTABLISHED = CodeAdoption.ADOPTION_ESTABLISHED
const WEIGHTED = CodeAdoption.ADOPTION_CHANGE_WEIGHTED_VOTES
const EMERGENCY = CodeAdoption.ADOPTION_CHANGE_EMERGENCY_RULE

var runner

# --- the rules -------------------------------------------------------------------------

func test_it_takes_two_thirds() -> void:
	for row in [[0, 1], [1, 1], [3, 2], [4, 3], [5, 4], [494, 330], [300, 200]]:
		runner.check_equal(CodeAdoption.votes_needed(row[0]), row[1], "of %d" % row[0])
	var adoption = CodeAdoption.new()
	runner.check(not adoption.vote(0, 0), "nobody voting adopts nothing")
	runner.check(not adoption.vote(-1, 0), "no votes below zero")
	runner.check(not adoption.vote(329, 165) and adoption.get_state() == OPEN, "one short, and it can be asked again")
	runner.check(adoption.vote(330, 164) and adoption.get_state() == COUNCIL, "two thirds")
	runner.check(not adoption.vote(330, 164), "and it's only adopted once")

func test_a_changed_code_isnt_adopted() -> void:
	var adoption = CodeAdoption.new()
	runner.check(adoption.alter(WEIGHTED) and not adoption.alter(WEIGHTED), "each change once")
	runner.check(adoption.alter(EMERGENCY), "and both together")
	runner.check(not adoption.vote(494, 0) and adoption.get_state() == ALTERED, "however many say yes")
	runner.check(adoption.take_back(WEIGHTED) and adoption.get_state() == ALTERED, "one of two taken back")
	runner.check(adoption.take_back(EMERGENCY) and adoption.get_state() == OPEN, "both taken back")
	runner.check(not adoption.take_back(EMERGENCY), "nothing left to take back")
	for change in [0, 3, 4, -1]:
		runner.check(not adoption.alter(change), "change %d" % change)
	adoption.vote(1, 0)
	runner.check(not adoption.alter(WEIGHTED), "not after it's the law")

func test_the_council_ends() -> void:
	var adoption = CodeAdoption.new()
	adoption.pass_days(40)
	runner.check_equal([adoption.get_state(), adoption.get_council_days_left()], [OPEN, 0], "no council yet")
	adoption.vote(1, 0)
	adoption.pass_days(-5)
	adoption.pass_days(29)
	runner.check_equal([adoption.get_state(), adoption.get_council_days_left()], [COUNCIL, 1], "day 29")
	for event in [CodeAdoption.ADOPTION_EV_EXTEND_COUNCIL, CodeAdoption.ADOPTION_EV_EMERGENCY_POWER]:
		runner.check(not adoption.request(event), "event %d is refused" % event)
	runner.check(not adoption.request(0) and not adoption.request(99), "not something to ask for")
	runner.check_equal(adoption.get_refused_requests(), 2, "both counted")
	adoption.pass_days(1)
	runner.check_equal(adoption.get_state(), ESTABLISHED, "day %d" % CodeAdoption.COUNCIL_DAYS)

# --- the level ---------------------------------------------------------------------------

func _open() -> Node:
	var level = load("res://scenes/FoundingLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(button: Button) -> bool:
	return button.is_visible_in_tree() and not button.disabled

func _press(level: Node, button: Button, what: String) -> void:
	runner.check(_can_press(button), "'%s' can be pressed on day %d" % [what, level._day])
	button.pressed.emit()

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

## Sends the crews by their buttons and works a day. "200000" is two crews to
## the farms.
func _run(level: Node, crews: String) -> void:
	for i in crews.length():
		while level._crews[i] > 0:
			_press(level, level._crew_buttons[i], "nobody to place %d" % i)
	for i in crews.length():
		for crew in int(crews[i]):
			_press(level, level._crew_buttons[i], "a crew to place %d" % i)
	_press(level, level._buttons["work"], "work")

## Works a day with the crews going down `order`, as many as each has room for.
func _run_in_order(level: Node, order: Array) -> void:
	var free: int = level._crews_in_all()
	var crews = [0, 0, 0, 0, 0, 0]
	for place in order:
		crews[place] = mini(free, level._room_for(place))
		free -= crews[place]
	_run(level, "".join(crews.map(func(sent): return str(sent))))

## Repairs first, in this order, and then the readings in it.
func _play(level: Node, order: Array) -> void:
	while not level._over() and not level._governing():
		var broken = order.filter(func(place): return level._repair[place] > 0)
		_run_in_order(level, broken + order.filter(func(place): return level._repair[place] == 0))

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible and level._day == 1, "then the level, before day 1")
	await _close(level)

func test_one_vote_each() -> void:
	var level = await _open()
	runner.check_equal([level._everybody(), level._votes_needed(), level._yes_votes()], [494, 330, 20], "everybody, two thirds, the founders")
	level._said_yes = [true, true, true, true, true, false]
	runner.check_equal(level._yes_votes(), 430, "the four owners have four votes")
	await _close(level)

## Worked out by trying every way to send the crews, outside the game.
const FASTEST = ["200000", "200000", "010020", "010020", "010020", "010020", "002010", "001020", "001020", "002102", "002102", "002201"]

func test_it_can_be_won() -> void:
	var level = await _open()
	level._tutorial.close()
	for crews in FASTEST:
		_run(level, crews)
	runner.check_equal([level._day, level._yes_votes()], [13, 350], "ready after 12 days")
	_press(level, level._buttons["vote"], "vote")
	_says(level, "350 say yes and 144 say no")
	runner.check(level._governing() and not level.won(), "adopted, and not won yet")
	for shortcut in ["stay", "decree"]:
		_press(level, level._buttons[shortcut], shortcut)
		_says(level, "Refused")
	_press(level, level._buttons["hand_over"], "hand over")
	runner.check(level.won() and _can_press(level._buttons["finish"]), "won")
	_says(level, "People call them the Combine")
	_says(level, "the power you asked for")
	await _close(level)

## The shortest jobs first is a plan that works, and the last day is the vote.
func test_a_simple_plan_wins() -> void:
	var level = await _open()
	level._tutorial.close()
	_play(level, [level.FARMS, level.DAM, level.CAPITAL, level.HOSPITAL, level.CARAVANS, level.TOWN])
	runner.check(level._governing(), "adopted: %s" % level._result_label.text)
	_press(level, level._buttons["hand_over"], "hand over")
	_says(level, "the Code was ever for sale")
	await _close(level)

func test_every_place_has_to_last() -> void:
	for place in 6:
		var level = await _open()
		level._tutorial.close()
		_play(level, [0, 1, 3, 2, 5, 4].filter(func(other): return other != place))
		runner.check(level._lost and level._day == level.PLACES[place]["by"], "without help for %d" % place)
		_says(level, "leave")
		_press(level, level._buttons["again"], "again")
		runner.check_equal([level._day, level._yes_votes(), level._lost, level._repair[place]], [1, 20, false, level.PLACES[place]["repair"]], "a fresh start")
		await _close(level)

func test_some_wait_for_others() -> void:
	var level = await _open()
	level._repair = [0, 0, 0, 4, 6, 5]
	runner.check_equal(level._ask_around().size(), 1, "only the farms go first")
	level._reading[level.CAPITAL] = 0
	level._repair[level.CAPITAL] = 0
	runner.check_equal(level._ask_around().size(), 1, "190 isn't 200, so the dam waits")
	level._reading[level.HOSPITAL] = 0
	runner.check_equal(level._ask_around().size(), 2, "270 is, and the dam follows the hospital")
	await _close(level)

func test_a_promise_ruins_the_code() -> void:
	var level = await _open()
	level._tutorial.close()
	level._repair = [0, 0, 0, 0, 0, 0]
	level._said_yes = [true, true, true, false, false, false]
	level._day = 10
	var crews: int = level._crews_in_all()
	_press(level, level._offer_buttons[level.TOWN], "promise")
	runner.check_equal([level._yes_votes(), level._crews_in_all()], [354, crews], "votes at once, and no crew")
	runner.check_equal(level._room_for(level.CAPITAL), 0, "nobody listens to a reading")
	_press(level, level._buttons["vote"], "vote")
	runner.check(level._lost, "lost")
	_says(level, "four owners outvote everybody else")
	await _close(level)

func test_a_promise_can_be_taken_back() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, level._offer_buttons[level.TOWN], "promise")
	_press(level, level._offer_buttons[level.TOWN], "take back")
	runner.check_equal([level._adoption.get_state(), level._yes_votes(), level._reading[level.TOWN]], [OPEN, 20, 9], "and it costs two crew days")
	level._repair = [0, 0, 0, 0, 0, 0]
	level._said_yes = [true, true, true, false, false, false]
	level._reading[level.TOWN] = 2
	level._day = 13
	level._refresh()
	_press(level, level._buttons["vote"], "vote")
	runner.check(not level._governing(), "250 aren't enough")
	_says(level, "it takes 330")
	runner.check(not level._lost and level._day == 14, "and costs a day")
	_run(level, "000020")
	_press(level, level._buttons["vote"], "vote")
	runner.check(level._governing(), "adopted on the last day")
	_press(level, level._buttons["hand_over"], "hand over")
	_says(level, "the promise you took back")
	await _close(level)

# --- the whole puzzle ----------------------------------------------------------------------

var _tallest: Array = [0.0, ""]

func _measure(level: Node) -> void:
	await runner.get_tree().process_frame
	var bottom: float = level._panel.position.y + level._panel.get_combined_minimum_size().y
	if bottom > _tallest[0]:
		_tallest = [bottom, level._result_label.text]

## Chance sends every crew somewhere useful, and sometimes makes a promise.
func _play_by_chance(level: Node, rng: RandomNumberGenerator) -> bool:
	level._start()
	while not level._over():
		if level._governing():
			await _measure(level)
			level._buttons["stay"].pressed.emit()
			await _measure(level)
			level._buttons["hand_over"].pressed.emit()
			break
		for place in level._offer_buttons:
			if rng.randi() % 12 == 0 and _can_press(level._offer_buttons[place]):
				level._offer_buttons[place].pressed.emit()
				await _measure(level)
		var order = range(6)
		for i in 6:
			order.append(order.pop_at(rng.randi() % (6 - i)))
		# Somebody who reads the last days keeps to them.
		order.sort_custom(func(a, b): return _hurry(level, a) < _hurry(level, b))
		_run_in_order(level, order)
		await _measure(level)
	await _measure(level)
	return level.won()

func _hurry(level: Node, place: int) -> int:
	return level.PLACES[place]["by"] if level._repair[place] > 0 and level.PLACES[place]["by"] - level._day <= 3 else 99

func test_chance_doesnt_win() -> void:
	var level = await _open()
	level._tutorial.close()
	SystemLog.set_block_signals(true)
	var rng = RandomNumberGenerator.new()
	rng.seed = 20
	var wins = 0
	for i in 150:
		if await _play_by_chance(level, rng):
			wins += 1
	SystemLog.set_block_signals(false)
	runner.check(wins < 8, "luck won %d of 150" % wins)
	# The System Log starts at 687 in the smallest window that isn't scaled.
	runner.check(_tallest[0] <= 675.0, "the panel ends at %d: %s" % _tallest)
	await _close(level)

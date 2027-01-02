extends RefCounted

## Who Would Come (favors_level.gd), the Flotilla's level after The Long Drift.
## It's played by its buttons. Finish is never pressed, because that writes to
## the player's save.

var runner

func _open() -> Node:
	var level = load("res://scenes/FavorsLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	level._tutorial.close()
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(level: Node, action: String) -> bool:
	var button: Button = level._buttons[action]
	return button.is_visible_in_tree() and not button.disabled

## Buys the air that helping or flying on takes, if there's too little.
func _press(level: Node, actions: Array) -> void:
	for action in actions:
		for i in 5:
			if action in ["give", "sell", "fly"] and not _can_press(level, action) and _can_press(level, "air"):
				level._buttons["air"].pressed.emit()
		runner.check(_can_press(level, action), "'%s' can be pressed on leg %d" % [action, level._leg])
		level._buttons[action].pressed.emit()

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

func test_the_tutorial_comes_first() -> void:
	var level = load("res://scenes/FavorsLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for leg in level.BREAKDOWNS:
		runner.check(level.TUTORIAL[2].contains(str(leg)), "it knows about leg %d" % leg)
	runner.check(level.TUTORIAL[2].contains("%d parts" % level.PARTS_PER_REPAIR) and level.TUTORIAL[3].contains("%d air" % level.AIR_PER_LEG), "its numbers are the level's")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible and level._leg == 1, "then the level, on leg 1")
	await _close(level)

func test_a_route_that_makes_it() -> void:
	var level = await _open()
	_press(level, ["give", "fly", "pass", "fly"])
	runner.check(level._broken and not _can_press(level, "fly"), "the Magpie is down on leg 3")
	_press(level, ["friend"])
	_says(level, "the miners' camp")
	runner.check(level._friends.is_empty(), "and now they're even")
	_press(level, ["sell", "fly", "give"])
	runner.check_equal(level.air_per_leg(), 10, "the mind from the crate knows a shorter way")
	_press(level, ["fly", "friend", "give", "fly", "sell", "fly", "friend", "sell", "fly"])
	runner.check(not level.won(), "leg 8 is left")
	_press(level, ["sell", "fly"])
	runner.check(level.won() and _can_press(level, "finish"), "won: %s" % level._result_label.text)
	_says(level, "all five ships")
	_says(level, "picks a name")
	await _close(level)

func test_nobody_comes_for_money() -> void:
	var level = await _open()
	for i in 100:
		if level._ending != level.FLYING:
			break
		if _can_press(level, "fix"):
			_press(level, ["fix"])
		elif _can_press(level, "fly"):
			_press(level, ["fly"])
		elif _can_press(level, "sell"):
			_press(level, ["sell"])
		elif level._broken and _can_press(level, "part") and level._parts < 2:
			_press(level, ["part"])
		elif level._air < level.air_per_leg() and _can_press(level, "air"):
			_press(level, ["air"])
		elif _can_press(level, "pass"):
			_press(level, ["pass"])
		else:
			break
	runner.check_equal(level._ending, level.STRANDED, "stuck on leg %d" % level._leg)
	_says(level, "nobody's coming")
	runner.check(_can_press(level, "again") and not level.won(), "another try")
	_press(level, ["again"])
	runner.check_equal([level._leg, level._air, level._parts, level._pgm], [1, 70, 2, 40], "from the start")
	await _close(level)

func test_friends_cant_reach_you_for_long() -> void:
	var level = await _open()
	_press(level, ["give", "fly", "pass", "fly"])
	runner.check_equal(level._who_comes(), 1, "the camp can still come on leg 3")
	_press(level, ["fix", "sell", "fly"])
	runner.check_equal([level._who_comes(), level._friends], [0, []], "and not on leg 4")
	await _close(level)

## You can't be helped by who you're just helping.
func test_not_the_one_youre_helping() -> void:
	var level = await _open()
	_press(level, ["pass", "fly", "sell", "fly", "give"])
	runner.check(level._friends == [3] and level._who_comes() == 0 and not _can_press(level, "friend"), "the convoy can't help on leg 3")
	await _close(level)

func test_word_gets_around() -> void:
	var level = await _open()
	_press(level, ["pass", "fly"])
	runner.check(level._friends_label.text.contains("One more call unanswered"), "a warning")
	_press(level, ["pass", "fly", "fix", "give"])
	runner.check_equal([level._friends, level._who_comes()], [[3], 0], "nobody comes, whoever you help now")
	runner.check(level._friends_label.text.contains("Nobody"), "and the panel says so")
	await _close(level)

func test_delivering_a_mind_gets_around_too() -> void:
	var level = await _open()
	_press(level, ["give", "fly", "sell", "fly", "friend", "sell", "fly"])
	runner.check(not _can_press(level, "pass"), "the crate is in your hold")
	_press(level, ["sell"])
	runner.check_equal([level._passes, level._mind, level.air_per_leg()], [1, false, 15], "like flying past somebody")
	await _close(level)

func test_the_commonwealth_comes_and_the_flotilla_ends() -> void:
	var level = await _open()
	var seen: Array = []
	level.monitor.transition_accepted.connect(func(entity, _a, _b, _c, _d, _e): seen.append(entity))
	level.monitor.certification_changed.connect(func(entity, _granted): seen.append(entity))
	_press(level, ["commonwealth"])
	runner.check(level._ending == level.FLYING and seen.is_empty(), "one press only asks")
	_press(level, ["give"])
	_press(level, ["commonwealth"])
	runner.check_equal(level._ending, level.FOUND, "the second one does it")
	_says(level, "it counts as much as anybody's")
	runner.check(not seen.is_empty(), "and the panels have somebody to show")
	runner.check(_can_press(level, "again") and not level.won(), "that isn't what the level is about")
	await _close(level)

## Two calls end in a longer text than any other: the ones with a breakdown.
func test_every_text_fits() -> void:
	var level = await _open()
	var longest := 0.0
	for leg in level.CALLS.size():
		for text in ["call", "helped", "paid"]:
			for broken in [false, true]:
				level._leg = leg + 1
				level._broken = broken and level.BREAKDOWNS.has(leg + 1)
				level._answered = text != "call"
				level._passes = 1
				level._friends = [leg, leg + 1] if leg > 0 else [1]
				level._say("The Second Wind has broken down, as your engineers said. " + level.CALLS[leg][text])
				for i in 2:
					await runner.get_tree().process_frame
				longest = maxf(longest, level._panel.position.y + level._panel.get_combined_minimum_size().y)
	level._ending = level.ARRIVED
	level._mind = true
	level._friends = [8]
	level._say(level._arrival())
	for i in 2:
		await runner.get_tree().process_frame
	longest = maxf(longest, level._panel.position.y + level._panel.get_combined_minimum_size().y)
	runner.check(longest <= 675.0, "the panel ends at %d at most" % longest)
	await _close(level)

# --- every route there is -----------------------------------------------------------------------

enum {FOR_NOTHING = 1, FOR_MONEY = 2, PAST = 4, LET_OUT = 8, DELIVER = 16}

## Plays the rules without the buttons: every way to answer the eight calls and
## to fix the three ships. Money is only spent when something needs it, because
## the prices never change. Returns what the richest arrival is worth in PGM, or
## -1 if nobody arrives.
func _best(level: Node, allowed: int) -> int:
	level._start()
	var ways := {"": _snapshot(level)}
	for leg in level.CALLS.size():
		var next := {}
		for way in ways.values():
			for answer in [FOR_NOTHING, FOR_MONEY, PAST]:
				for friend in [false, true]:
					_restore(level, way)
					if not _play_leg(level, answer, friend, allowed):
						continue
					var key := str([level._air, level._parts, level._friends, mini(level._passes, 2), level._mind])
					if not next.has(key) or next[key]["_pgm"] < level._pgm:
						next[key] = _snapshot(level)
		ways = next
	var best := -1
	for way in ways.values():
		best = maxi(best, way["_pgm"] + way["_air"])
	return best

func _play_leg(level: Node, answer: int, friend: bool, allowed: int) -> bool:
	var call: Dictionary = level._call()
	var crate: bool = level._leg == level.CRATE + 1
	var kind: int = (LET_OUT if answer == FOR_NOTHING else DELIVER) if crate else answer
	if not (kind & allowed) or (crate and answer == PAST) or (answer == FOR_NOTHING and not call["remembers"]):
		return false
	if friend and (not level._broken or level._who_comes() == 0):
		return false
	# A friend comes before the call is answered, because two flown past are too many.
	if friend:
		level._call_a_friend()
	if answer == PAST:
		level._pass_by()
	else:
		if not _stock_up(level, call["air"], call["parts"]):
			return false
		level._help(answer == FOR_MONEY)
	if level._broken:
		if not _stock_up(level, 0, level.PARTS_PER_REPAIR):
			return false
		level._fix_with_parts()
	if not _stock_up(level, level.air_per_leg(), 0):
		return false
	level._fly_on()
	return true

func _stock_up(level: Node, air: int, parts: int) -> bool:
	while level._air < air:
		level._buy_air()
	while level._parts < parts:
		level._buy_part()
	return level._pgm >= 0

const PARTS = ["_leg", "_air", "_parts", "_pgm", "_answered", "_broken", "_friends", "_passes", "_mind", "_ending"]

func _snapshot(level: Node) -> Dictionary:
	var parts := {}
	for part in PARTS:
		var value = level.get(part)
		parts[part] = value.duplicate() if value is Array else value
	return parts

func _restore(level: Node, parts: Dictionary) -> void:
	for part in PARTS:
		level.set(part, parts[part].duplicate() if parts[part] is Array else parts[part])

func test_every_route() -> void:
	var level = await _open()
	var all := FOR_NOTHING | FOR_MONEY | PAST | LET_OUT | DELIVER
	runner.check_equal(_best(level, FOR_MONEY | PAST | DELIVER), -1, "money alone doesn't get you there")
	runner.check_equal(_best(level, FOR_NOTHING | PAST | LET_OUT), -1, "and neither does giving everything away")
	var out := _best(level, all & ~DELIVER)
	var delivered := _best(level, all & ~LET_OUT)
	runner.check(out >= 0 and delivered >= 0 and out > delivered, "letting the mind out pays better (%d) than delivering it (%d)" % [out, delivered])
	runner.check(_best(level, all & ~PAST & ~DELIVER) >= 0, "and you never have to fly past anybody")
	await _close(level)

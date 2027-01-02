extends RefCounted

## The Governance Health Index (core/governance_health.hpp) and The Quiet
## Years, the level built on it. The level is played by its buttons. Finish is
## never pressed, because that writes to the player's save.

var runner

# --- the index's rules ------------------------------------------------------------

func _index(years: Array) -> GovernanceHealth:
	var health = GovernanceHealth.new()
	for scores in years:
		health.publish(PackedInt32Array(scores), 60, 9)
	return health

func _check_status(health: GovernanceHealth, index: int, status: int) -> void:
	runner.check_equal([health.get_index(), GovernanceHealth.status_name(health.get_status())],
		[index, GovernanceHealth.status_name(status)], "index and status")

func test_five_scores_make_a_hundred() -> void:
	_check_status(_index([[99, 99, 99, 99, 99]]), 100, GovernanceHealth.HEALTH_ASCENDING)
	_check_status(_index([[-5, 0, 0, 0, 0]]), 0, GovernanceHealth.HEALTH_CRISIS)
	var health = GovernanceHealth.new()
	runner.check(not health.publish(PackedInt32Array([20, 20]), 60, 9) and health.get_year() == 0, "two scores aren't an index")
	runner.check_equal([health.get_score(-1), health.get_score(5), GovernanceHealth.max_score(5)], [0, 0, 0], "there are five")

func test_where_each_status_starts() -> void:
	for edge in [[80, GovernanceHealth.HEALTH_ASCENDING], [79, GovernanceHealth.HEALTH_CAUTION], [65, GovernanceHealth.HEALTH_CAUTION],
			[64, GovernanceHealth.HEALTH_WARNING], [50, GovernanceHealth.HEALTH_WARNING], [49, GovernanceHealth.HEALTH_CRISIS]]:
		var left: int = edge[0]
		var scores = []
		for i in GovernanceHealth.HEALTH_DIMENSION_COUNT:
			scores.append(mini(left, GovernanceHealth.max_score(i)))
			left -= scores[i]
		_check_status(_index([scores]), edge[0], edge[1])

func test_a_steep_fall_counts_even_from_the_top() -> void:
	var health = _index([[20, 20, 20, 25, 15], [20, 20, 20, 15, 15]])
	runner.check(health.get_fall() == 10 and not health.is_court_review(), "ten points is the limit")
	_check_status(health, 90, GovernanceHealth.HEALTH_ASCENDING)
	health = _index([[20, 20, 20, 25, 15], [20, 20, 20, 14, 15]])
	runner.check(health.is_court_review() and health.get_risks() == GovernanceHealth.RISK_STEEP_FALL, "eleven isn't")
	_check_status(health, 89, GovernanceHealth.HEALTH_CAUTION)
	health.publish(PackedInt32Array([20, 20, 20, 14, 15]), 60, 9)
	_check_status(health, 89, GovernanceHealth.HEALTH_ASCENDING)
	runner.check(not _index([[1, 1, 1, 1, 1]]).is_court_review(), "a first index has nothing to fall from")

func test_risks_on_record() -> void:
	var fine = PackedInt32Array([20, 20, 20, 25, 15])
	var health = GovernanceHealth.new()
	for year in [[29, 20, GovernanceHealth.RISK_NONE], [29, 20, GovernanceHealth.RISK_ATTENDANCE], [30, 21, GovernanceHealth.RISK_LICENSES],
			[29, 21, GovernanceHealth.RISK_LICENSES], [0, 0, GovernanceHealth.RISK_ATTENDANCE]]:
		health.publish(fine, year[0], year[1])
		runner.check_equal(health.get_risks(), year[2], "attendance %d%%, share %d%%" % [year[0], year[1]])
	runner.check(not GovernanceHealth.is_over_limit(25) and GovernanceHealth.is_over_limit(26), "a quarter is allowed")

func test_when_the_constitution_is_reviewed() -> void:
	var health = GovernanceHealth.new()
	var reviews = []
	runner.check(not health.is_review_due(), "not before the first year")
	for year in range(1, 31):
		# Years 13 to 17 are low, and so are 22 and 23.
		var low = year in range(13, 18) or year in [22, 23]
		health.publish(PackedInt32Array([14 if low else 15, 20, 20, 10, 0]), 60, 9)
		if health.is_review_due():
			reviews.append(year)
	runner.check_equal(reviews, [10, 15, 20, 30], "every ten years, and after three low ones in a row")

# --- the level ---------------------------------------------------------------------------

func _open() -> Node:
	var level = load("res://scenes/QuietYearsLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _button(level: Node, action: String) -> Button:
	for buttons in [level._job_buttons, level._answer_buttons]:
		if action in buttons:
			return buttons[action]
	return level._buttons[action]

func _can_press(button: Button) -> bool:
	return button.visible and not button.disabled

func _press(level: Node, actions: Array) -> void:
	for action in actions:
		var button = _button(level, action)
		runner.check(_can_press(button), "'%s' can be pressed in year %d" % [action, level._year()])
		button.pressed.emit()

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

const GOOD_YEARS = ["archive", "register", "records", "assembly", "hear", "language", "language", "one",
	"archive", "register", "refuse", "assembly", "records", "archive", "register"]

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible and level._year() == 0, "then the level, in year 0")
	await _close(level)

func test_the_tutorial_has_its_numbers_right() -> void:
	var level = await _open()
	var sum = func(wear): return wear.reduce(func(total, points): return total + points)
	runner.check_equal(sum.call(level.WEAR_FORGOTTEN), 4 * sum.call(level.WEAR_TAUGHT), "four times as fast")
	runner.check(level.TUTORIAL[0].contains("%d years and never twice, so you play all %d" % [level.TERM, level.YEARS / level.TERM]), "terms")
	runner.check(level.TUTORIAL[2].contains("lasts %d years" % (level.LESSON_TERMS * level.TERM)), "lessons")
	runner.check(level.TUTORIAL[3].contains("Every %d years" % GovernanceHealth.REVIEW_YEARS), "reviews")
	runner.check(level.TUTORIAL[3].contains("year %d with an index of %d" % [level.YEARS, level.WIN_INDEX]), "the goal")
	var tier = preload("res://scripts/difficulty_tier.gd").TIERS[4]
	runner.check_equal(level.CITIZENS, tier["stations"] * (tier["biological"] + tier["silicon"]), "a seat for every citizen")
	await _close(level)

func test_the_years_can_be_won() -> void:
	var level = await _open()
	_press(level, GOOD_YEARS)
	runner.check(level.won() and _can_press(level._buttons["finish"]), "won")
	runner.check_equal([level._year(), GovernanceHealth.status_name(level._health.get_status())], [48, "Ascending"], "the end")
	_says(level, "Nobody ever asked for a shortcut")
	runner.check(not _can_press(level._buttons["emergency"]), "and it's over")
	await _close(level)

func test_shortcuts_go_on_record() -> void:
	var level = await _open()
	_press(level, ["emergency", "hide", "founders"])
	runner.check_equal([level._year(), level._index()], [0, 96], "nothing moved")
	_press(level, GOOD_YEARS)
	_says(level, "3 shortcuts you asked for")
	await _close(level)

func test_the_index_cant_see_the_owner() -> void:
	var level = await _open()
	_press(level, ["archive", "assembly", "records", "assembly", "hear", "records"])
	runner.check_equal([level._owner, level._share_on_record(), level._health.get_risks()], [23, 9, GovernanceHealth.RISK_NONE], "23%, and nobody knows")
	runner.check(level._score_labels[3].text.contains("(-3)"), "but it shows: %s" % level._score_labels[3].text)
	_says(level, "three license holders share one address")
	_press(level, ["register"])
	_says(level, "one owner, with 23%")
	runner.check_equal([level._share_on_record(), level._health.get_risks()], [24, GovernanceHealth.RISK_LICENSES], "now it's on record")
	_press(level, ["language", "language"])
	runner.check_equal(level._owner, level.OWNER_START, "allowed to grow until it's over a quarter, and then it's split up")
	_says(level, "split up within 60 days")
	await _close(level)

func test_a_lesson_lasts_sixteen_years() -> void:
	var level = await _open()
	_press(level, ["archive"])
	_says(level, "Athens")
	runner.check_equal(level._scores, [19, 18, 19, 24, 14], "slow wear")
	_press(level, ["register", "register", "register", "hear"])
	runner.check_equal(level._scores[1], 15, "for four terms")
	_press(level, ["register"])
	runner.check_equal(level._scores.slice(0, 2), [11, 12], "and then fast, with a full Assembly getting comfortable")
	_says(level, "nobody under 30")
	await _close(level)

func test_wrong_answers() -> void:
	var level = await _open()
	_press(level, ["archive", "register", "assembly", "records"])
	runner.check(not _can_press(level._job_buttons["assembly"]), "the question comes first")
	_press(level, ["advocate", "wait"])
	runner.check_equal(level._scores[2], 19 - 2 * level.WRONG_ANSWER_COST, "each one costs Equity")
	runner.check(not _can_press(level._answer_buttons["advocate"]), "and can't be given again")
	_press(level, ["hear", "language", "language", "bodies", "none"])
	runner.check(not level._member, "not by its million bodies, and not without a vote")
	_press(level, ["one"])
	runner.check(level._member, "one vote, like everybody")
	await _close(level)

func test_the_second_term_is_voided() -> void:
	var level = await _open()
	_press(level, GOOD_YEARS.slice(0, GOOD_YEARS.find("refuse")) + ["accept"])
	_says(level, "can't be renewed")
	runner.check(level._questions.is_empty() and not level._over(), "the years go on")
	_press(level, ["archive"])
	runner.check_equal(level._health.get_year(), 36, "with the next officer")
	_says(level, "look into a fall of")
	await _close(level)

func test_warning_and_crisis() -> void:
	var level = await _open()
	_press(level, ["register", "register", "register", "register", "hear"])
	while not level._in_warning() and not level._over():
		_press(level, ["register"])
	runner.check(level._in_warning(), "the index got to Warning")
	runner.check(not _can_press(level._job_buttons["register"]) and _can_press(level._job_buttons["records"]), "the office works on the repair")
	level._scores = [5, 5, 15, 18, 5]
	_press(level, ["assembly"])
	runner.check(level._lost and not level.won(), "under 50")
	_says(level, "Fault Handler")
	_press(level, ["again"])
	runner.check_equal([level._year(), level._index(), level._lost], [0, 96, false], "a fresh start")
	await _close(level)

## Plays 48 years one way. "numbers" pushes up whichever score looks lowest and
## never asks why it falls. "no lesson" and "no register" leave out one job.
func _play(level: Node, way: String, rng: RandomNumberGenerator = null) -> bool:
	level._start()
	var done = {}
	while not level._over():
		var choice: String
		if not level._questions.is_empty():
			var answers: Dictionary = level.QUESTIONS[level._questions[0]]["answers"]
			choice = answers.keys().filter(func(answer): return answers[answer].get("right", false))[0]
			if rng != null:
				choice = _pick(answers.keys().filter(func(answer): return _can_press(level._answer_buttons[answer])), rng)
		elif rng != null:
			choice = _pick(level.JOBS.filter(func(job): return _can_press(level._job_buttons[job])), rng)
		else:
			var wanted = []
			if way != "numbers":
				wanted.append("language")
			if level._reading_left == 0 and level._owner > GovernanceHealth.LICENSE_WATCH and way not in ["numbers", "no register"]:
				wanted.append("register")
			if level._lesson_left == 0 and way not in ["numbers", "no lesson"]:
				wanted.append("archive")
			wanted.append("assembly" if level._scores[0] <= level._scores[1] else "records")
			choice = wanted.filter(func(job): return _can_press(level._job_buttons[job]))[0]
		done[choice] = true
		_button(level, choice).pressed.emit()
		await runner.get_tree().process_frame
		var bottom: float = level._panel.position.y + level._panel.get_combined_minimum_size().y
		if bottom > _tallest[0]:
			_tallest = [bottom, level._result_label.text]
	runner.check(not level.won() or ("archive" in done and "register" in done), "nobody wins without a lesson and a look at the register")
	return level.won()

func _pick(choices: Array, rng: RandomNumberGenerator) -> String:
	return choices[rng.randi() % choices.size()]

var _tallest: Array = [0.0, ""]

func test_what_it_takes() -> void:
	var level = await _open()
	level._tutorial.close()
	await runner.get_tree().process_frame
	SystemLog.set_block_signals(true)
	for way in {"everything": true, "numbers": false, "no lesson": false, "no register": false}:
		runner.check_equal(await _play(level, way), way == "everything", "playing with %s" % way)
	var rng = RandomNumberGenerator.new()
	rng.seed = 48
	var wins = 0
	for i in 150:
		if await _play(level, "", rng):
			wins += 1
	SystemLog.set_block_signals(false)
	runner.check(wins < 8, "luck won %d of 150" % wins)
	# The System Log starts at 687 in the smallest window that isn't scaled.
	runner.check(_tallest[0] <= 675.0, "the panel ends at %d: %s" % _tallest)
	await _close(level)

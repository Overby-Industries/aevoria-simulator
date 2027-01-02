extends RefCounted

## In Good Standing (standing_level.gd), the Combine's level after Boardroom
## Capture. It's played by its buttons. Finish is never pressed, because that
## writes to the player's save.

const TAILINGS = 0
const STORE = 1
const CONTRACTS = 2

var runner

func _open() -> Node:
	var level = load("res://scenes/StandingLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _can_press(button: Button) -> bool:
	return button.is_visible_in_tree() and not button.disabled

func _press(level: Node, button: Button, what: String) -> void:
	runner.check(_can_press(button), "'%s' can be pressed in quarter %d" % [what, level._quarter])
	button.pressed.emit()

func _says(level: Node, text: String) -> void:
	runner.check(level._result_label.text.contains(text), "'%s' in: %s" % [text, level._result_label.text])

func _close_quarters(level: Node, count: int) -> void:
	for i in count:
		_press(level, level._buttons["close"], "close")

func _state(level: Node) -> int:
	return level.monitor.get_compliance_state(level._combine)

func test_the_tutorial_comes_first() -> void:
	var level = await _open()
	runner.check(level._tutorial.visible and not level._panel.visible, "only the tutorial")
	runner.check(level.TUTORIAL[0].contains("%d credits" % level.VAULT_WANTED) and level.TUTORIAL[0].contains("%d quarters" % level.QUARTERS), "its numbers are the level's")
	runner.check(level.TUTORIAL[1].contains("quarter %d" % level.AUDIT_QUARTER), "and so is the audit's")
	for i in level.TUTORIAL.size():
		await runner.get_tree().process_frame
		runner.check(level._tutorial.size.y < 300.0, "step %d fits" % i)
		level._tutorial._next_button.pressed.emit()
	runner.check(level._panel.visible and not level._tutorial.visible and level._quarter == 1, "then the level, in quarter 1")
	await _close(level)

func test_honest_work_isnt_enough_for_the_owners() -> void:
	var level = await _open()
	level._tutorial.close()
	_close_quarters(level, 8)
	runner.check_equal([level._vault, level._standing], [300, level.GOOD], "nobody complained, and the vault isn't full")
	_says(level, "the owners wanted 400 credits and the vault holds 300")
	runner.check(not level.won() and not level._buttons["finish"].visible and _can_press(level._buttons["again"]), "another try")
	_press(level, level._buttons["again"], "again")
	runner.check_equal([level._quarter, level._vault, level._crews], [1, 60, 8], "from the start")
	await _close(level)

func test_squeezing_ends_in_exile() -> void:
	var level = await _open()
	level._tutorial.close()
	for button in level._practice_buttons:
		_press(level, button, "start a practice")
	runner.check_equal(level.quarter_income(), 145, "80 from the ore and 65 from the practices")
	_close_quarters(level, 1)
	runner.check(level._complaint[TAILINGS] and not level._complaint[STORE], "the dumping is noticed first")
	runner.check_equal(_state(level), level.monitor.KS_PENDING_REVIEW, "a hearing is open")
	_close_quarters(level, 1)
	runner.check_equal([level._standing, _state(level)], [level.PUBLISHED, level.monitor.KS_VIOLATION], "findings published")
	_says(level, "pay you less")
	runner.check_equal(level._crews, 7, "a crew has left the store")
	_close_quarters(level, 2)
	runner.check_equal([level._standing, _state(level)], [level.SUSPENDED, level.monitor.KS_SUSPENDED], "suspended")
	runner.check_equal(level.quarter_income(), 0, "nothing can be sold")
	_close_quarters(level, 1)
	runner.check_equal([level._standing, _state(level)], [level.WITHDRAWN, level.monitor.KS_BLACKLISTED], "withdrawn")
	_says(level, "no measure may touch the people there")
	_says(level, "The Flotilla lives like this too")
	runner.check(level._over and not level.won(), "over after %d quarters" % level._quarter)
	_press(level, level._buttons["again"], "again")
	runner.check_equal(_state(level), level.monitor.KS_COMPLIANT, "a new license for a new try")
	await _close(level)

func test_making_good_before_the_hearing_closes_the_matter() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, level._practice_buttons[TAILINGS], "dump")
	_close_quarters(level, 1)
	_press(level, level._undo_buttons[TAILINGS], "make good")
	_says(level, "the matter is closed")
	runner.check_equal([level._vault, level._trace[TAILINGS], _state(level)], [90, 0, level.monitor.KS_COMPLIANT], "what it brought in is gone again")
	runner.check(level._practice_buttons[TAILINGS].disabled, "and it can't start again this quarter")
	_close_quarters(level, 1)
	runner.check_equal(level._standing, level.GOOD, "no hearing, no measure")
	runner.check(not level._practice_buttons[TAILINGS].disabled, "the next quarter it can")
	await _close(level)

func test_a_suspended_license_comes_back() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, level._practice_buttons[TAILINGS], "dump")
	_close_quarters(level, 4)
	runner.check_equal([level._standing, level.quarter_income()], [level.SUSPENDED, 0], "suspended")
	_press(level, level._undo_buttons[TAILINGS], "make good")
	runner.check_equal([_state(level), level.quarter_income()], [level.monitor.KS_COMPLIANT, 72], "and it can sell again, at the lower price")
	_close_quarters(level, 1)
	_press(level, level._practice_buttons[TAILINGS], "dump again")
	_close_quarters(level, 2)
	runner.check_equal([level._standing, _state(level)], [level.WITHDRAWN, level.monitor.KS_BLACKLISTED], "but it's the next hearing that ends it")
	await _close(level)

func test_the_audit_finds_what_nobody_complained_about() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, level._practice_buttons[CONTRACTS], "contracts")
	_close_quarters(level, 1)
	_press(level, level._practice_buttons[CONTRACTS], "stop")
	_close_quarters(level, 2)
	runner.check(not level._hearing_ahead(), "nobody has said anything")
	_close_quarters(level, 1)
	runner.check(level._quarter == level.AUDIT_QUARTER and level._complaint[CONTRACTS], "the auditors read the contracts")
	await _close(level)

func test_the_owners_vote_by_their_shares() -> void:
	var level = await _open()
	level._tutorial.close()
	runner.check_equal(level.SHARES.reduce(func(sum, share): return sum + share, 0), 100, "all the shares")
	runner.check_equal(level.shares_for(), 30, "two owners at the start")
	_close_quarters(level, 2)
	runner.check(level._vault == 120 and not _can_press(level._buttons["council"]), "not with 120 credits")
	_close_quarters(level, 1)
	runner.check(level.shares_for() == 60 and _can_press(level._buttons["council"]), "with 150 a third one agrees")
	_press(level, level._practice_buttons[STORE], "store")
	runner.check_equal(level.shares_for(), 50, "half isn't enough")
	_press(level, level._practice_buttons[STORE], "no store")
	_press(level, level._buttons["council"], "council")
	_says(level, "one each")
	runner.check(level._practice_buttons.all(func(button): return button.disabled), "the crews end all three practices")
	_close_quarters(level, 5)
	runner.check_equal([level._vault, level._crews, level._standing], [440, 12, level.GOOD], "after two years")
	runner.check(level.won() and _can_press(level._buttons["finish"]), "won: %s" % level._result_label.text)
	await _close(level)

## Nobody wants to be read about, so a published finding brings the largest
## owner round.
func test_a_published_finding_brings_an_owner_round() -> void:
	var level = await _open()
	level._tutorial.close()
	_press(level, level._practice_buttons[TAILINGS], "dump")
	_close_quarters(level, 2)
	runner.check_equal([level._standing, level.shares_for()], [level.PUBLISHED, 100], "all four of them")
	await _close(level)

func test_a_hearing_left_open_loses() -> void:
	var level = await _open()
	level._tutorial.close()
	_close_quarters(level, 3)
	_press(level, level._buttons["council"], "council")
	_close_quarters(level, 5)
	runner.check(level.won(), "the same two years")
	level._complaint[STORE] = true
	runner.check(not level.won(), "aren't won with a hearing open")
	await _close(level)

func test_every_text_fits() -> void:
	var level = await _open()
	level._tutorial.close()
	var longest := 0.0
	for button in level._practice_buttons:
		_press(level, button, "start")
	while true:
		for i in 2:
			await runner.get_tree().process_frame
		longest = maxf(longest, level._panel.position.y + level._panel.get_combined_minimum_size().y)
		if level._over:
			break
		level._buttons["close"].pressed.emit()
	runner.check(longest <= 675.0, "the panel ends at %d at most" % longest)
	await _close(level)

# --- every two years there are ------------------------------------------------------------------

## Plays the rules without the buttons: every mix of practices, settlements and
## the crews' vote in every quarter. Of two ways to the same place, only the
## richer one goes on, because more money never closes a door.
func test_every_two_years() -> void:
	var level = await _open()
	var ways := {_key(level): _snapshot(level)}
	for quarter in level.QUARTERS:
		var next := {}
		for way in ways.values():
			for picks in 64:
				for council in [false, true]:
					_restore(level, way)
					if not _play_quarter(level, picks, council):
						continue
					if level._standing == level.WITHDRAWN or level._vault < 0:
						continue
					var key = _key(level)
					if not next.has(key) or next[key]["_vault"] < level._vault:
						next[key] = _snapshot(level)
		ways = next
	var best := {true: 0, false: 0}
	for way in ways.values():
		if not way["_complaint"].has(true):
			best[way["_council"]] = maxi(best[way["_council"]], way["_vault"])
	runner.check_equal(best, {true: 504, false: 360}, "the fullest vault, with a vote for the crews and without")
	runner.check(best[false] < level.VAULT_WANTED and best[true] >= level.VAULT_WANTED, "so there's one way to what the owners want")
	await _close(level)

const PARTS = ["_quarter", "_vault", "_crews", "_running", "_trace", "_complaint", "_made_good", "_standing", "_council"]

func _snapshot(level: Node) -> Dictionary:
	var parts := {}
	for part in PARTS:
		var value = level.get(part)
		parts[part] = value.duplicate() if value is Array else value
	return parts

func _restore(level: Node, parts: Dictionary) -> void:
	for part in PARTS:
		level.set(part, parts[part].duplicate() if parts[part] is Array else parts[part])

func _key(level: Node) -> String:
	return str([level._crews, level._trace, level._complaint, level._standing, level._council])

## picks: which practices run (three bits), and which are made good (three).
func _play_quarter(level: Node, picks: int, council: bool) -> bool:
	for i in 3:
		var settle: bool = picks & (8 << i)
		if settle and (level._trace[i] == 0 or picks & (1 << i) or level._vault < level._undo_price(i)):
			return false
		if settle:
			level._vault -= level._undo_price(i)
			level._trace[i] = 0
			level._complaint[i] = false
		level._running[i] = false
	if council:
		if not level._can_found_council():
			return false
		level._vault -= level.COUNCIL_PRICE
		level._council = true
	for i in 3:
		if picks & (1 << i):
			if level._council:
				return false
			level._running[i] = true
	level._move_quarter()
	return true

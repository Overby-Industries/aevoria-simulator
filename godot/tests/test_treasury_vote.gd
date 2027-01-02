extends RefCounted

## The Price of a Vote: the vote and bribery rules in core/treasury_assembly,
## checked through their binding, and the level played by its buttons. Finish
## is never pressed, because that writes to the player's save.

const Level = preload("res://scripts/treasury_vote_level.gd")

const Y = TreasuryAssembly.BALLOT_YES
const N = TreasuryAssembly.BALLOT_NO
const X = TreasuryAssembly.BALLOT_NONE
const MAJORITY = TreasuryAssembly.THRESHOLD_MAJORITY
const TWO_THIRDS = TreasuryAssembly.THRESHOLD_TWO_THIRDS

var runner

func _assembly(integrity: Array, funds: int) -> TreasuryAssembly:
	var assembly := TreasuryAssembly.new()
	assembly.start_year(PackedInt32Array(integrity), funds)
	return assembly

func _open(assembly: TreasuryAssembly, meeting: Dictionary) -> void:
	runner.check(assembly.open_meeting(meeting["threshold"], meeting["combine_wants_yes"],
		PackedInt32Array(meeting["own_view"])), "%s opens" % meeting["title"])

## Seats voting against their own view. Only a bought seat ever does.
func _bought(assembly: TreasuryAssembly, meeting: Dictionary) -> Array:
	return range(Level.SEATS.size()).filter(func(i):
		return not assembly.is_suspended(i) and assembly.get_position(i) != meeting["own_view"][i])

# --- the rules --------------------------------------------------------------------

## With no money about, a vote is one seat, one vote, against the threshold.
func test_thresholds_and_quorum() -> void:
	var cases = [
		[MAJORITY, [Y, Y, N, N], false],  # a tie isn't a majority
		[MAJORITY, [Y, Y, Y, N], true],
		[MAJORITY, [Y, X, X, X], true],  # standing aside doesn't break quorum
		[TWO_THIRDS, [Y, Y, N], true],
		[TWO_THIRDS, [Y, Y, N, N, Y], false],
	]
	for case in cases:
		var integrity: Array = case[1].map(func(_view): return 100)
		var assembly = _assembly(integrity, 0)
		runner.check(assembly.open_meeting(case[0], true, PackedInt32Array(case[1])), "opens")
		runner.check(assembly.hold_vote(), "votes")
		runner.check_equal(assembly.get_tally(0)["passed"], case[2], "%s passes" % [case])

func test_refuses_bad_input() -> void:
	var assembly = _assembly([50, 50, 50], 0)
	runner.check(not assembly.hold_vote(), "no vote without a meeting")
	runner.check(not assembly.open_meeting(MAJORITY, true, PackedInt32Array([Y, N])), "a view is missing")
	runner.check(not assembly.open_meeting(MAJORITY, true, PackedInt32Array([Y, N, 7])), "not a ballot")
	runner.check(assembly.open_meeting(MAJORITY, true, PackedInt32Array([Y, N, N])), "a good one opens")
	runner.check(not assembly.open_meeting(MAJORITY, true, PackedInt32Array([Y, N, N])), "one matter at a time")
	for seat in [-1, 3]:
		runner.check_equal(assembly.investigate(seat)["result"], TreasuryAssembly.REVIEW_REFUSED, "seat %d" % seat)
	runner.check_equal(assembly.get_position(9), X, "no such seat")
	runner.check(assembly.get_tally(4)["passed"] == false and not assembly.is_captured(4), "no such decision")

## The buyer takes the cheapest opposing seats, only as many as it needs, and
## never pays for a vote it can't win.
func test_what_gets_bought() -> void:
	var views = PackedInt32Array([Y, N, N, N, N])
	var cases = [
		[[10, 70, 50, 60, 90], 200, [2, 3]],
		[[10, 70, 50, 60, 90], 100, []],  # one seat wouldn't be enough
		[[10, 80, 50, 95, 90], 900, []],  # the others can't be bought
	]
	for case in cases:
		var assembly = _assembly(case[0], case[1])
		assembly.open_meeting(MAJORITY, true, views)
		var bought = range(5).filter(func(i): return assembly.get_position(i) != views[i])
		runner.check_equal(bought, case[2], "bought with %d credits" % case[1])
		runner.check_equal(range(5).filter(assembly.has_undisclosed_contact), case[2], "undisclosed contacts")

func test_a_finding_reaches_back() -> void:
	var assembly = _assembly([40, 90, 90], 100)
	assembly.open_meeting(MAJORITY, true, PackedInt32Array([N, Y, N]))
	assembly.hold_vote()
	runner.check(assembly.get_tally(0)["passed"] and assembly.is_captured(0), "the bought vote decided it")
	var review = assembly.investigate(0)
	runner.check_equal(review, {"result": TreasuryAssembly.REVIEW_BENEFIT_FOUND, "benefit": 40}, "finding")
	runner.check(assembly.is_suspended(0), "suspended")
	runner.check(not assembly.get_tally(0)["passed"] and not assembly.is_captured(0), "the vote it sold is void")
	runner.check_equal(assembly.get_commons_recovered(), 40, "sent to the Commons Reserve")
	runner.check_equal(assembly.investigate(0)["result"], TreasuryAssembly.REVIEW_REFUSED, "already suspended")
	runner.check_equal(assembly.get_reviews_left(), 1, "a refusal costs nothing")

func test_an_honest_seat_keeps_its_vote() -> void:
	var assembly = _assembly([90, 90, 90], 100)
	assembly.open_meeting(MAJORITY, true, PackedInt32Array([Y, Y, N]))
	for seat in [0, 1]:
		runner.check_equal(assembly.investigate(seat)["result"], TreasuryAssembly.REVIEW_NO_CONCERN, "seat %d" % seat)
	runner.check_equal(assembly.investigate(2)["result"], TreasuryAssembly.REVIEW_REFUSED, "only two a meeting")
	assembly.hold_vote()
	runner.check(assembly.get_tally(0)["passed"], "it still counts, though the buyer likes it")

# --- the year as the level sets it up --------------------------------------------------

## Plays every mix of hits and misses a player could have: 8 investigations,
## each one finding a bought seat or wasted.
func test_every_way_through_the_year() -> void:
	var wins := ways_to_win()
	runner.check(wins > 64 and wins < 192, "neither a giveaway nor a wall: %d of 256 patterns win" % wins)

## The Combine's money, which an earlier level can change.
var funds: int = Level.COMBINE_FUNDS

func ways_to_win() -> int:
	var wins := 0
	for mask in 256:
		var assembly = _assembly(Level.INTEGRITY, funds)
		var problems: Array = []
		for m in Level.MEETINGS.size():
			var meeting = Level.MEETINGS[m]
			assembly.open_meeting(meeting["threshold"], meeting["combine_wants_yes"], PackedInt32Array(meeting["own_view"]))
			for seat in meeting["disclosed"] + meeting["filed_late"]:
				if assembly.has_undisclosed_contact(seat):
					problems.append("%s is meant to be honest in meeting %d" % [Level.SEATS[seat], m + 1])
			for i in 2:
				var bought = _bought(assembly, meeting)
				if mask >> (m * 2 + i) & 1 and not bought.is_empty():
					assembly.investigate(bought[0])
			assembly.hold_vote()
			if not assembly.get_tally(m)["quorum"]:
				problems.append("no quorum in meeting %d" % (m + 1))
		var results = range(4).map(func(i): return assembly.get_tally(i)["passed"])
		if not range(4).any(assembly.is_captured):
			wins += 1
			if results != [false, false, true, true]:
				problems.append("clean year, wrong results %s" % [results])
		if not problems.is_empty():
			runner.check(false, "pattern %d: %s" % [mask, problems])
			return 0
	return wins

# --- the level ------------------------------------------------------------------------

func _open_level() -> Node:
	var level = load("res://scenes/TreasuryVoteLevel.tscn").instantiate()
	runner.add_child(level)
	await runner.get_tree().process_frame
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await runner.get_tree().process_frame

func _press(button: Button, what: String) -> void:
	runner.check(button.visible and not button.disabled, "'%s' can be pressed" % what)
	button.pressed.emit()

## Someone who reads the tiles and nothing else: first the seats that moved
## the Combine's way after a meeting they didn't disclose, then those that
## moved with no meeting logged.
func _suspects(level: Node) -> Array:
	var wanted = "yes" if Level.MEETINGS[level._meeting]["combine_wants_yes"] else "no"
	var strong: Array = []
	var weak: Array = []
	for i in Level.SEATS.size():
		var text: String = level._seat_buttons[i].text
		if not text.contains("now %s" % wanted):
			continue
		if text.contains("undisclosed"):
			strong.append(i)
		elif text.contains("No meeting"):
			weak.append(i)
	return strong + weak

func test_reading_the_record_wins() -> void:
	var level = await _open_level()
	for m in Level.MEETINGS.size():
		for seat in _suspects(level).slice(0, 2):
			_press(level._seat_buttons[seat], Level.SEATS[seat])
		_press(level._vote_button, "vote")
		_press(level._next_button, "next")
	runner.check_equal(level.captured_decisions(), [], "bought decisions")
	runner.check(level._finish_button.visible and not level._again_button.visible, "Finish is offered")
	await _close(level)

func test_looking_away_loses_all_four() -> void:
	var level = await _open_level()
	for m in Level.MEETINGS.size():
		_press(level._vote_button, "vote")
		_press(level._next_button, "next")
	runner.check_equal(level.captured_decisions(), [0, 1, 2, 3], "bought decisions")
	runner.check(not level._finish_button.visible, "no Finish")
	_press(level._again_button, "again")
	runner.check_equal(level._meeting, 0, "back to the first meeting")
	runner.check_equal(level._assembly.get_decision_count(), 0, "with a clean record")
	await _close(level)

## The record never says outright that a seat was bought.
func test_honest_seats_look_odd_too() -> void:
	var level = await _open_level()
	var steward = Level.REVENUE_STEWARD
	runner.check(level._seat_buttons[steward].text.contains("undisclosed"), "the steward files late")
	_press(level._seat_buttons[steward], "steward")
	runner.check(level._result_label.text.contains("filed late"), "and that's all it did")
	runner.check(not level._assembly.is_suspended(steward), "it keeps its seat")
	_press(level._vote_button, "vote")
	_press(level._next_button, "next")
	runner.check(level._seat_buttons[steward].text.contains("Stands aside"), "a disclosed conflict can't vote")
	await _close(level)

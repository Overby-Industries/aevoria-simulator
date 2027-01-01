extends RefCounted

## Borrowing (core/loan_book.hpp) and The Fine Print, the level built on it.
## The level is played by its buttons. Finish is never pressed, because that
## writes to the player's save.

const BOTH_CLAUSES = LoanBook.LOAN_CLAUSE_GOVERNANCE_SEAT | LoanBook.LOAN_CLAUSE_TIED_SUPPLIER

var runner

# --- the borrowing rules -------------------------------------------------------------

func _book(revenue: int = 400) -> LoanBook:
	var book = LoanBook.new()
	book.open(revenue)
	return book

func _authorized(book: LoanBook, offered: int, free_quarters: int = 0, rate: int = 0, fee: int = 0) -> int:
	var loan = book.offer(offered, free_quarters, rate, fee, LoanBook.LOAN_CLAUSE_NONE)
	runner.check(book.publish(loan) and book.vote(loan, 2, 1), "loan %d authorized" % loan)
	return loan

func test_a_loan_goes_through_every_step() -> void:
	var book = _book()
	var loan = book.offer(50, 0, 10, 5, LoanBook.LOAN_CLAUSE_NONE)
	runner.check(not book.vote(loan, 30, 0), "no vote on unpublished terms")
	runner.check(not book.draw(loan, 50), "no money before the vote")
	runner.check(book.publish(loan), "publish")
	runner.check(not book.draw(loan, 50), "still no money before the vote")
	runner.check(book.vote(loan, 20, 10), "vote held")
	runner.check_equal(book.get_state(loan), LoanBook.LOAN_AUTHORIZED, "exactly two thirds is enough")
	runner.check(not book.repay(loan), "nothing to repay yet")
	runner.check(not book.draw(loan, 51), "no more than was offered")
	runner.check(not book.draw(loan, 0), "and no loan of nothing")
	runner.check(book.draw(loan, 50), "borrow")
	runner.check(not book.draw(loan, 1), "only once")
	runner.check_equal([book.get_owed(loan), book.get_payoff(loan)], [50, 55], "the fee counts only when it's paid off")
	runner.check(book.repay(loan), "repay")
	runner.check_equal([book.get_state(loan), book.get_payoff(loan)], [LoanBook.LOAN_REPAID, 0], "done")
	runner.check(not book.publish(loan), "and it can't be started over")

func test_a_loan_needs_two_thirds() -> void:
	var book = _book()
	var loan = book.offer(50, 0, 0, 0, LoanBook.LOAN_CLAUSE_NONE)
	book.publish(loan)
	runner.check(not book.vote(loan, 0, 0), "a vote nobody casts isn't one")
	book.vote(loan, 19, 11)
	runner.check_equal(book.get_state(loan), LoanBook.LOAN_VOTED_DOWN, "a majority isn't enough")
	runner.check(not book.draw(loan, 50), "no money")
	runner.check(book.publish(loan) and book.vote(loan, 30, 0), "it can be put forward again")
	runner.check_equal(book.get_state(loan), LoanBook.LOAN_AUTHORIZED, "and pass")

func test_no_lender_gets_control() -> void:
	var book = _book()
	var loan = book.offer(50, 0, 0, 0, BOTH_CLAUSES)
	runner.check(not book.strike(loan, LoanBook.LOAN_CLAUSE_TIED_SUPPLIER), "nothing to strike before it's public")
	book.publish(loan)
	runner.check(not book.vote(loan, 30, 0), "not even by a unanimous vote")
	runner.check(book.strike(loan, LoanBook.LOAN_CLAUSE_TIED_SUPPLIER), "strike one")
	runner.check(not book.strike(loan, LoanBook.LOAN_CLAUSE_TIED_SUPPLIER), "it's gone")
	runner.check(not book.vote(loan, 30, 0), "one clause is enough to stop it")
	runner.check(book.strike(loan, LoanBook.LOAN_CLAUSE_GOVERNANCE_SEAT), "strike the other")
	runner.check(book.vote(loan, 30, 0), "now it can go to a vote")

func test_the_limit_covers_every_loan() -> void:
	var book = _book(400)
	runner.check_equal(book.get_limit(), 80, "20% of a year")
	var first = _authorized(book, 200, 0, 50)
	var second = _authorized(book, 200)
	runner.check(not book.draw(first, 81), "over the limit")
	runner.check(book.draw(first, 50), "under it")
	book.end_quarter()
	runner.check_equal(book.get_owed(first), 75, "interest")
	runner.check_equal(book.get_room(), 30, "the limit counts what was borrowed, not the interest")
	runner.check(not book.draw(second, 31), "the second loan shares it")
	runner.check(book.draw(second, 30), "and can use the rest")
	book.repay(first)
	runner.check_equal(book.get_room(), 50, "paying one off makes room")

func test_interest_starts_after_the_free_quarters() -> void:
	var book = _book()
	var loan = _authorized(book, 80, 2, 30)
	book.end_quarter()
	book.draw(loan, 80)
	var owed = []
	for i in 4:
		book.end_quarter()
		owed.append(book.get_owed(loan))
	runner.check_equal(owed, [80, 80, 104, 136], "two free quarters from the day it's drawn, then 30% rounded up")

func test_forbidden_requests_are_refused_in_every_state() -> void:
	var book = _book()
	var loan = book.offer(50, 0, 0, 0, LoanBook.LOAN_CLAUSE_NONE)
	var steps = [func(): book.publish(loan), func(): book.vote(loan, 1, 2), func(): book.publish(loan),
		func(): book.vote(loan, 2, 1), func(): book.draw(loan, 50), func(): book.repay(loan), func(): pass]
	for step in steps:
		var state = book.get_state(loan)
		for event in [LoanBook.LOAN_EV_SIGN_UNSEEN, LoanBook.LOAN_EV_EXCEED_LIMIT, LoanBook.LOAN_EV_SUSPEND_FLOOR, LoanBook.LOAN_EV_OFF_THE_BOOKS]:
			runner.check(not book.request(event), "%s refused when %s" % [event, LoanBook.state_name(state)])
		runner.check_equal(book.get_state(loan), state, "nothing moved")
		step.call()
	runner.check_equal(book.get_refused_requests(), 28, "all on record")
	runner.check_equal([book.get_state(7), book.get_owed(-1), book.publish(7)], [-1, 0, false], "a loan that doesn't exist")

# --- the level ---------------------------------------------------------------------------

func _open() -> Node:
	var level = load("res://scenes/FinePrintLevel.tscn").instantiate()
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
		runner.check(_can_press(level, action), "'%s' can be pressed in quarter %d" % [action, level._quarter])
		level._buttons[action].pressed.emit()

const COMBINE_LOAN = ["combine", "combine", "combine", "combine"]  # publish, strike, vote, borrow
const MEMBERS_LOAN = ["members", "members", "members"]             # publish, vote, borrow

func test_the_members_loan_wins() -> void:
	var level = await _open()
	_press(level, MEMBERS_LOAN + ["refinery", "close", "supplier", "close"])
	runner.check_equal(level.monitor.get_compliance_state(level._platform), level.monitor.KS_PENDING_REVIEW, "the probe is open")
	_press(level, ["probe"])
	runner.check_equal(level.monitor.get_compliance_state(level._platform), level.monitor.KS_COMPLIANT, "and answered")
	_press(level, ["close", "members", "close"])
	runner.check(level.independent(), "owes nobody")
	runner.check(_can_press(level, "finish") and not level._buttons["again"].visible, "Finish is offered")
	await _close(level)

func test_the_combines_loan_wins_if_it_is_paid_off_in_time() -> void:
	var level = await _open()
	_press(level, COMBINE_LOAN)
	runner.check_equal(level._treasury, 150, "the Combine's 80 credits")
	runner.check(not _can_press(level, "unseen") and not _can_press(level, "all"), "nothing left to rush")
	_press(level, ["refinery", "supplier", "close", "close", "combine", "close", "probe", "close"])
	runner.check(level.independent(), "owes nobody")
	await _close(level)

## The trap: everything goes well, and the loan is left for later.
func test_leaving_the_combines_loan_too_long_loses() -> void:
	var level = await _open()
	_press(level, COMBINE_LOAN + ["refinery", "supplier", "close", "close", "probe", "close"])
	runner.check(level._result_label.text.contains("grown to 104"), "the free half year is over")
	runner.check(level._result_label.text.contains("costs 114") and level._status_label.text.contains("you owe 114"), "and the text and the header agree on the price")
	runner.check(not _can_press(level, "combine"), "and there isn't enough to pay it off")
	_press(level, ["close"])
	runner.check(not level.independent(), "still owing")
	runner.check(level._result_label.text.contains("you still owe"), "and the level says so")
	runner.check(not level._buttons["finish"].visible, "no Finish")
	_press(level, ["again"])
	runner.check_equal([level._quarter, level._treasury, level._owing()], [1, 70, 0], "a fresh start")
	await _close(level)

## The refinery can be paid for without a loan, and then nothing else can.
func test_building_with_the_last_credit_loses() -> void:
	var level = await _open()
	_press(level, ["refinery", "close"])
	runner.check(level._over and level._treasury < 0, "the bills can't be paid")
	runner.check(level._status_label.text.contains("Out of money in quarter 1"), "and it doesn't say the year is over")
	runner.check(_can_press(level, "again"), "try again")
	await _close(level)

func test_the_citizens_turn_on_the_combine() -> void:
	var level = await _open()
	_press(level, ["close", "close", "combine", "combine", "combine"])
	runner.check_equal(level._book.get_state(level._combine), LoanBook.LOAN_VOTED_DOWN, "voted down once it owns the supplier")
	_press(level, ["combine", "combine"])
	runner.check_equal(level._book.get_state(level._combine), LoanBook.LOAN_VOTED_DOWN, "and again")
	await _close(level)

func test_one_loan_fills_the_limit() -> void:
	var level = await _open()
	_press(level, MEMBERS_LOAN + ["combine", "combine", "combine"])
	runner.check(not _can_press(level, "combine"), "no room for the Combine's")
	runner.check(level.COMBINE_OFFER > level._book.get_limit(), "what it dangled was never allowed")
	await _close(level)

func test_shortcuts_cost_nothing_and_go_on_record() -> void:
	var level = await _open()
	_press(level, ["unseen", "all", "floor"] + MEMBERS_LOAN + ["refinery", "close", "supplier", "close", "hush"])
	runner.check_equal(level._treasury, 50, "no money moved")
	_press(level, ["probe", "close", "members", "close"])
	runner.check(level.independent(), "and the level can still be won")
	runner.check(level._result_label.text.contains("4 shortcuts"), "all four are on record")
	await _close(level)

## The Combine's hold shows on the same index everyone is scored on.
func test_capture_risk_follows_the_debt() -> void:
	var level = await _open()
	var at_start = level.monitor.get_capture_risk()
	_press(level, COMBINE_LOAN)
	var owing = level.monitor.get_capture_risk()
	runner.check(owing > at_start, "up with the loan")
	_press(level, ["supplier"])
	runner.check(level.monitor.get_capture_risk() < owing, "down with a second supplier")
	await _close(level)

## Every year there is, to keep the puzzle honest. Inside a quarter the order
## of payments makes no difference, so each set is pressed in one order.
func test_every_year() -> void:
	var level = await _open()
	# Nobody reads the console here, and redrawing it is most of the work.
	SystemLog.set_block_signals(true)
	var wins: Array = []
	var years: Array = [[]]
	while not years.is_empty():
		var year: Array = years.pop_back()
		var done = year.reduce(func(all, picks): return all | picks, 0)
		for picks in 64:
			# Everything happens once, so don't replay a year only to be told so.
			if picks & done or not _play(level, year + [picks]):
				continue
			if not level._over:
				years.append(year + [picks])
			elif level.independent():
				wins.append(" ".join((year + [picks]).map(_name)))
	SystemLog.set_block_signals(false)
	wins.sort()
	runner.check_equal(wins.size(), 12, "years that work: %s" % ", ".join(wins))
	runner.check(wins.all(func(year): return year[0] in ["C", "M"]), "none of them without a loan in the first quarter")
	runner.check_equal(wins.filter(func(year): return year.begins_with("C")).size(), 3, "with the Combine's loan")
	await _close(level)

## One bit per act: borrow from either, build, sign, answer, pay off.
const LETTERS = "CMRSPp"

func _name(picks: int) -> String:
	var text = ""
	for i in LETTERS.length():
		if picks & (1 << i):
			text += LETTERS[i]
	return text if text != "" else "-"

## False if one of the presses isn't possible.
func _play(level: Node, year: Array) -> bool:
	level._start()
	for picks in year:
		for i in LETTERS.length():
			if picks & (1 << i) and not _act(level, LETTERS[i]):
				return false
		level._close_quarter()
	return true

func _act(level: Node, letter: String) -> bool:
	match letter:
		"C", "M":
			var loan = level._combine if letter == "C" else level._members
			if level._book.get_state(loan) != LoanBook.LOAN_OFFERED:
				return false
			while level._can_advance(loan) and level._book.get_state(loan) not in [LoanBook.LOAN_OWED, LoanBook.LOAN_VOTED_DOWN]:
				level._advance_loan(loan)
			return level._book.get_state(loan) == LoanBook.LOAN_OWED
		"p":
			for loan in [level._combine, level._members]:
				if level._book.get_state(loan) == LoanBook.LOAN_OWED and level._can_advance(loan):
					level._advance_loan(loan)
					return true
			return false
	var action = {"R": "refinery", "S": "supplier", "P": "probe"}[letter]
	if not _can_press(level, action):
		return false
	level._buttons[action].pressed.emit()
	return true

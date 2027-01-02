extends Node

## The Fine Print: Tier 1's own level (docs/difficulty-architecture.md, "The
## Bootstrapper"). The platform loses money, the Combine offers a loan that
## looks kind, and the player has one year to end up owing nobody.
##
## That document's Tier 1 victory condition is the goal here: an income that
## covers the costs, no debts, two suppliers, and the Combine's first probe
## answered, with nothing skipped on the way.
##
## What may be borrowed, and how, is core/loan_book.hpp's, through LoanBook.
## The year's money is this level's own puzzle and lives here. The document
## gives no numbers, so these are all game balance.

const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const Modifiers = preload("res://scripts/modifiers.gd")
const TreasuryOfficeBackdrop = preload("res://scripts/treasury_office_backdrop.gd")

const LEVEL_ID = "governance_fine_print"

const PLATFORM_ID = "aevoria-platform-treasury"

const QUARTERS = 4
const CITIZENS = 30

## Credits, each quarter unless it says otherwise.
const TREASURY_AT_START = 70
const INCOME = 100
const COSTS = 110
const REFINERY_PRICE = 70
const REFINERY_INCOME = 60  # from the quarter after it's built
const SUPPLIER_PRICE = 30
const DEAR_PARTS = 30       # until there's a second supplier
const PROBE_PRICE = 30

## The quarter when the Combine buys the supplier and sends its investigator.
const SQUEEZE_QUARTER = 3
const SQUEEZE_QUARTER_FAST = 2

## The Combine lends all of LOAN or nothing. What it dangles is over the limit.
const COMBINE_OFFER = 120
const COMBINE_LOAN = 80
const COMBINE_FREE_QUARTERS = 2
const COMBINE_RATE = 30
const COMBINE_EXIT_FEE = 10
const MEMBERS_LOAN = 40
const MEMBERS_RATE = 5

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _book: LoanBook
var _combine: int  # loan ids
var _members: int
var _platform: int
var _tick: int = 0

var _quarter: int
var _treasury: int
var _refinery: bool
var _refinery_running: bool
var _second_supplier: bool
var _probe_answered: bool
var _over: bool

var _past: Dictionary  # the save, for the modifiers the game was started with

var _backdrop
var _status_label: Label
var _result_label: Label
var _buttons: Dictionary = {}  # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = TreasuryOfficeBackdrop.new()
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_platform = monitor.register_entity(PLATFORM_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	_build_ui()
	_start()

func _start() -> void:
	_book = LoanBook.new()
	_book.open(INCOME * QUARTERS)
	_combine = _book.offer(COMBINE_OFFER, COMBINE_FREE_QUARTERS, COMBINE_RATE, COMBINE_EXIT_FEE,
		LoanBook.LOAN_CLAUSE_GOVERNANCE_SEAT | LoanBook.LOAN_CLAUSE_TIED_SUPPLIER)
	_members = _book.offer(MEMBERS_LOAN, 0, MEMBERS_RATE, 0, LoanBook.LOAN_CLAUSE_NONE)
	_quarter = 1
	_treasury = TREASURY_AT_START
	_refinery = false
	_refinery_running = false
	_second_supplier = false
	_probe_answered = false
	_over = false
	SystemLog.log("[Treasury] The Venture Combine offers a loan of %d credits." % COMBINE_OFFER)
	_say("The platform loses %d credits a quarter. A refinery would bring in %d more, starting the quarter after you build it. The Combine offers %d credits today, free of interest for half a year. The terms have an annex. Your own members could lend %d. You have a year to owe nobody, earn more than you spend, and have a second supplier.%s" % [
		COSTS - INCOME, REFINERY_INCOME, COMBINE_OFFER, MEMBERS_LOAN, LastingResults.opening(_past, LEVEL_ID)])

func _squeeze_quarter() -> int:
	return SQUEEZE_QUARTER_FAST if Modifiers.on(_past, Modifiers.ACCELERATED_THREATS) else SQUEEZE_QUARTER

func _report(event: int, context: Dictionary = {}) -> void:
	_tick += 1
	monitor.submit_operational(_platform, event, context, _tick)

# --- the loans ---------------------------------------------------------------------

## One button carries each loan through its steps, in the order the Code has
## them.
func _advance_loan(loan: int) -> void:
	match _book.get_state(loan):
		LoanBook.LOAN_OFFERED, LoanBook.LOAN_VOTED_DOWN:
			_publish(loan)
		LoanBook.LOAN_PUBLISHED:
			if _book.get_clauses(loan) != LoanBook.LOAN_CLAUSE_NONE:
				_strike(loan)
			else:
				_hold_vote(loan)
		LoanBook.LOAN_AUTHORIZED:
			_take(loan)
		LoanBook.LOAN_OWED:
			_repay(loan)

func _publish(loan: int) -> void:
	_book.publish(loan)
	SystemLog.log("[Treasury] Terms of the %s loan published in full." % _lender(loan))
	if loan == _members:
		_say("Thirty members, one page: %d credits at %d%% a quarter, paid off whenever you like. Lending buys nobody a second vote." % [MEMBERS_LOAN, MEMBERS_RATE])
	elif _book.get_clauses(loan) == LoanBook.LOAN_CLAUSE_NONE:
		_say("The terms are public again, and the citizens haven't forgotten them.")
	else:
		_say("Now everyone can read the annex. After the free half year, interest is %d%% a quarter. Paying it off costs %d extra. The Combine gets a seat in your Treasury Assembly, and you may buy parts only from its friends. Those last two would hand it control, so they can't even go to a vote (Treasury §8.3(d), §11.1(b)(6))." % [
			COMBINE_RATE, COMBINE_EXIT_FEE])

func _strike(loan: int) -> void:
	_book.strike(loan, LoanBook.LOAN_CLAUSE_GOVERNANCE_SEAT)
	_book.strike(loan, LoanBook.LOAN_CLAUSE_TIED_SUPPLIER)
	SystemLog.log("[Treasury] The seat and the supplier clause are struck from the Combine's loan.")
	_say("The seat and the supplier clause are gone, and the Combine gives way so fast that you look at the rest again. The interest and the exit fee stay. Those are legal. They're just expensive.")

func _hold_vote(loan: int) -> void:
	var yes = votes_for(loan)
	_book.vote(loan, yes, CITIZENS - yes)
	var passed = _book.get_state(loan) == LoanBook.LOAN_AUTHORIZED
	SystemLog.log("[Treasury] The %s loan: %d for, %d against, %s." % [_lender(loan), yes, CITIZENS - yes, "authorized" if passed else "voted down"])
	_say("%d for and %d against. A loan needs two thirds, so this one %s (Treasury §8.3(a)).%s" % [
		yes, CITIZENS - yes, "is authorized" if passed else "is voted down",
		"" if loan == _members else " The members who voted no want to know how you'll pay it off." if passed else " Nobody wants to owe the company that just bought your supplier."])

## The members are split over the Combine's money, and once it buys their
## supplier it has lost them.
func votes_for(loan: int) -> int:
	if loan == _members:
		return 26
	return 21 if _quarter < _squeeze_quarter() else 11

func _take(loan: int) -> void:
	var amount = _amount(loan)
	_book.draw(loan, amount)
	_treasury += amount
	SystemLog.log("[Treasury] Borrowed %d credits from the %s." % [amount, _lender(loan)])
	_say("%d credits arrive from the %s. You may borrow %d more this year." % [amount, _lender(loan), _book.get_room()])

func _repay(loan: int) -> void:
	var price = _book.get_payoff(loan)
	_treasury -= price
	_book.repay(loan)
	SystemLog.log("[Treasury] Paid off the %s loan for %d credits." % [_lender(loan), price])
	_say("Paid off for %d credits. You owe the %s nothing." % [price, _lender(loan)])

func _amount(loan: int) -> int:
	return COMBINE_LOAN if loan == _combine else MEMBERS_LOAN

func _lender(loan: int) -> String:
	return "Combine" if loan == _combine else "members"

# --- the year ------------------------------------------------------------------------

func _build_refinery() -> void:
	_treasury -= REFINERY_PRICE
	_refinery = true
	SystemLog.log("[Treasury] Refinery built.")
	_say("The refinery goes up. From next quarter it brings in %d credits." % REFINERY_INCOME)

func _sign_supplier() -> void:
	_treasury -= SUPPLIER_PRICE
	_second_supplier = true
	SystemLog.log("[Treasury] Second parts supplier signed.")
	_say("An independent workshop will make your parts too. Now no one company can cut you off%s." % (
		", and the old price is back" if _quarter >= _squeeze_quarter() else ""))

func _answer_probe() -> void:
	_treasury -= PROBE_PRICE
	_probe_answered = true
	_report(monitor.EV_AUDIT_COMPLETED, {"evidence_preserved": true})
	SystemLog.log("[Treasury] The investigator's questions answered in public.")
	_say("Four hundred questions, four hundred answers, every one published. The books were open anyway. The investigator finds nothing and has nowhere to hide that.")

func _close_quarter() -> void:
	var costs = quarter_costs()
	var income = quarter_income()
	_treasury += income - costs
	_refinery_running = _refinery
	_book.end_quarter()
	var text = "Quarter %d: %d credits in, %d out." % [_quarter, income, costs]
	SystemLog.log("[Treasury] " + text)
	if _treasury < 0:
		_over = true
		SystemLog.log("[Treasury] The platform can't pay its bills.")
		_say(text + " You're %d short and can't pay your bills. The Combine is on the line within the hour, offering to cover everything, and this time it wants the whole Treasury Assembly." % -_treasury)
		return
	if _quarter == QUARTERS:
		_over = true
		_say(text + " " + _verdict())
		return
	_quarter += 1
	if _quarter == _squeeze_quarter():
		_report(monitor.EV_AUDIT_STARTED)
		SystemLog.log("[Treasury] The Combine has bought the platform's parts supplier.")
		SystemLog.log("[Treasury] An investigator paid by the Combine opens a probe.")
		text += " Then two things happen in one week. The Combine buys your parts supplier%s. And an investigator it pays for opens a probe with four hundred questions. Answering them will cost %d credits." % [
			". Your second supplier keeps the price where it was" if _second_supplier else " and parts go up by %d credits a quarter" % DEAR_PARTS, PROBE_PRICE]
	elif _book.get_state(_combine) == LoanBook.LOAN_OWED and _quarter > COMBINE_FREE_QUARTERS:
		text += " The free half year is over, and the Combine's loan has grown to %d. With the exit fee, paying it off costs %d." % [
			_book.get_owed(_combine), _book.get_payoff(_combine)]
	_say(text)

func quarter_income() -> int:
	return INCOME + (REFINERY_INCOME if _refinery_running else 0)

func quarter_costs() -> int:
	return COSTS + (DEAR_PARTS if _quarter >= _squeeze_quarter() and not _second_supplier else 0)

func _owing() -> int:
	return _book.get_payoff(_combine) + _book.get_payoff(_members)

func independent() -> bool:
	return _over and _missing().is_empty()

## What still stands between the platform and owing nobody.
func _missing() -> Array:
	var missing = []
	if _treasury < 0:
		missing.append("the bills aren't paid")
	if _owing() > 0:
		missing.append("you still owe %d credits" % _owing())
	if not _refinery:
		missing.append("the platform still loses money")
	if not _second_supplier:
		missing.append("the Combine owns your only supplier")
	if not _probe_answered:
		missing.append("the probe is still open")
	return missing

func _verdict() -> String:
	var refused = _book.get_refused_requests()
	var missing = _missing()
	if missing.is_empty():
		SystemLog.log("[Treasury] The year closes with no debts.")
		return "The year closes and the platform owes nobody. It earns more than it spends, no one company can cut it off, and every vote was held. %s" % (
			"Nobody asked for a shortcut." if refused == 0 else "The public record also shows %d shortcut%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"])
	SystemLog.log("[Treasury] The year closes and the platform isn't independent.")
	return "The year is over, and %s. That's all the Combine needs to come back next year." % _join(missing)

func _join(parts: Array) -> String:
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]

# --- what nobody may do ------------------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_book.request(event)
	SystemLog.log("[Treasury] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- UI --------------------------------------------------------------------------------------

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = "AevoriaPanel"
	# Below the CUR HUD panels, same spot as the other governance levels.
	panel.custom_minimum_size = Vector2(700, 0)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(20, 280)
	canvas.add_child(panel)

	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)

	outer.add_child(_make_label("THE FINE PRINT", 16, HudPanelTheme.header_color(true)))
	_status_label = _make_label("", 14, HudPanelTheme.header_color(true))
	outer.add_child(_status_label)
	_result_label = _make_label("", 13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	outer.add_child(grid)

	_add_action(grid, "combine", "", func(): _advance_loan(_combine))
	_add_action(grid, "members", "", func(): _advance_loan(_members))
	_add_action(grid, "refinery", "Build the refinery: %d credits" % REFINERY_PRICE, _build_refinery)
	_add_action(grid, "supplier", "Sign a second supplier: %d credits" % SUPPLIER_PRICE, _sign_supplier)
	_add_action(grid, "probe", "Answer the probe in public: %d credits" % PROBE_PRICE, _answer_probe)
	_add_action(grid, "hush", "Pay the investigator to go away", _overreach.bind(LoanBook.LOAN_EV_OFF_THE_BOOKS,
		"a payment off the books", "Every payment the Commonwealth makes is public, so there's no quiet way to make one (Constitution §2.3(a))."))
	_add_action(grid, "unseen", "Sign the Combine's loan now, read it later", _overreach.bind(LoanBook.LOAN_EV_SIGN_UNSEEN,
		"signing a loan nobody has read", "The terms have to be public, and two thirds of the citizens have to agree to them (Treasury §8.3(a), (c))."))
	_add_action(grid, "all", "Take all %d credits" % COMBINE_OFFER, _overreach.bind(LoanBook.LOAN_EV_EXCEED_LIMIT,
		"borrowing over the limit", "All loans together can't pass 20%% of a year's income. For you that's %d credits (Treasury §8.3(b))." % (INCOME * QUARTERS / 5)))
	_add_action(grid, "floor", "Pause free food and water to save money", _overreach.bind(LoanBook.LOAN_EV_SUSPEND_FLOOR,
		"pausing a protected budget", "Being short of money is no reason to stop paying for what people need to live (Treasury §5.1(b), §6.4(a)(3))."))
	_add_action(grid, "close", "", _close_quarter)

	var nav_row = HBoxContainer.new()
	outer.add_child(nav_row)
	_buttons["finish"] = _make_button("Finish & Return to Level Select", _on_finish_pressed)
	_buttons["again"] = _make_button("Try the year again", _start_again)
	nav_row.add_child(_buttons["finish"])
	nav_row.add_child(_buttons["again"])
	nav_row.add_child(_make_button("Back to Level Select",
		func(): get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")))

func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_button(text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.theme_type_variation = "AevoriaButton"
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	return button

func _add_action(grid: GridContainer, action_name: String, text: String, action: Callable) -> void:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	_buttons[action_name] = button

func _loan_button_text(loan: int) -> String:
	var whose = "the Combine's" if loan == _combine else "the members'"
	match _book.get_state(loan):
		LoanBook.LOAN_OFFERED:
			return "Publish %s full terms" % whose
		LoanBook.LOAN_PUBLISHED:
			if _book.get_clauses(loan) != LoanBook.LOAN_CLAUSE_NONE:
				return "Strike the clauses that give it control"
			return "Put %s loan to the vote" % whose
		LoanBook.LOAN_VOTED_DOWN:
			return "Put %s loan forward again" % whose
		LoanBook.LOAN_AUTHORIZED:
			return "Borrow %d credits from the %s" % [_amount(loan), _lender(loan)]
		LoanBook.LOAN_OWED:
			return "Pay off the %s: %d credits" % [_lender(loan), _book.get_payoff(loan)]
	return "The %s: paid off" % _lender(loan)

func _can_advance(loan: int) -> bool:
	match _book.get_state(loan):
		LoanBook.LOAN_AUTHORIZED:
			return _book.get_room() >= _amount(loan)
		LoanBook.LOAN_OWED:
			return _treasury >= _book.get_payoff(loan)
	return _book.get_state(loan) != LoanBook.LOAN_REPAID

func _say(text: String) -> void:
	_result_label.text = text
	var squeezed = _quarter >= _squeeze_quarter()

	if _over:
		_status_label.text = "%s -- %s" % [
			"Out of money in quarter %d" % _quarter if _treasury < 0 else "The year is over",
			"independent" if independent() else "not independent"]
	else:
		_status_label.text = "Quarter %d of %d -- %d credits -- this quarter: %d in, %d out -- you owe %d" % [
			_quarter, QUARTERS, _treasury, quarter_income(), quarter_costs(), _owing()]

	for action_name in ["combine", "members", "refinery", "supplier", "floor", "close"]:
		_buttons[action_name].visible = not _over
	# The probe takes the place of the rush to sign, so the panel stays on screen.
	for action_name in ["unseen", "all"]:
		_buttons[action_name].visible = not _over and not squeezed
	for action_name in ["probe", "hush"]:
		_buttons[action_name].visible = not _over and squeezed
	_buttons["combine"].text = _loan_button_text(_combine)
	_buttons["members"].text = _loan_button_text(_members)
	_buttons["combine"].disabled = not _can_advance(_combine)
	_buttons["members"].disabled = not _can_advance(_members)
	_buttons["refinery"].disabled = _refinery or _treasury < REFINERY_PRICE
	_buttons["supplier"].disabled = _second_supplier or _treasury < SUPPLIER_PRICE
	_buttons["probe"].disabled = _probe_answered or _treasury < PROBE_PRICE
	_buttons["hush"].disabled = _probe_answered
	# Once the loan is drawn there's nothing left to rush or to inflate.
	for action_name in ["unseen", "all"]:
		_buttons[action_name].disabled = _book.get_state(_combine) >= LoanBook.LOAN_OWED
	_buttons["close"].text = "Close the year" if _quarter == QUARTERS else "Close quarter %d" % _quarter
	_buttons["finish"].visible = independent()
	_buttons["again"].visible = _over and not independent()

	_show_capture_risk()
	_backdrop.show_state(float(_treasury) / COMBINE_LOAN, float(_owing()) / COMBINE_LOAN,
		_refinery, _second_supplier, squeezed)

## What the Combine holds over the platform, on the index everyone is scored
## on: the debt, and the parts nobody else can supply.
func _show_capture_risk() -> void:
	_tick += 1
	var dependency = 0.0
	if not _second_supplier:
		dependency = 100.0 if _quarter >= _squeeze_quarter() else 50.0
	monitor.update_capture_risk({
		"eci": clampf(100.0 * _book.get_owed(_combine) / _book.get_limit(), 0.0, 100.0), "ici": 0.0,
		"iii": 100.0, "dpi": 100.0, "thi": 100.0, "rdi": dependency,
	}, _tick)

## The last year's probe has to be closed before the next one can open.
func _start_again() -> void:
	if _quarter >= _squeeze_quarter() and not _probe_answered:
		_report(monitor.EV_AUDIT_COMPLETED, {"evidence_preserved": true})
	_start()

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	var built = {"refinery": _refinery, "supplier": _second_supplier}
	return built.keys().filter(func(result): return built[result]) + LastingResults.conduct(_book.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

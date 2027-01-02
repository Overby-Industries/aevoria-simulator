extends Node

## The Price of a Vote: a year of Treasury Assembly meetings while the
## Combine pays seats to vote its way. The player is the Anti-Capture
## Compliance Officer, and sees only what the Code puts on the record: what
## each seat said, how it means to vote, whether it met the Combine, and
## whether it disclosed that. Who was actually bought is decided in C++
## (core/treasury_assembly.hpp, through TreasuryAssembly).
##
## Every seat has one vote, and the officer has none. A finding suspends the
## seat and voids the votes it sold, in past meetings too, so a decision can
## still be put right after it was made. What the officer can never do is
## change a vote nobody paid for, including the ones that suit the Combine.

const GovernanceChamberBackdrop = preload("res://scripts/governance_chamber_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")

const LEVEL_ID = "governance_price_of_a_vote"

## The eleven voting seats of cur/pddc-treasury-and-funding.md §1.1, with one
## sector (Avia). The Independent Fiscal Auditor sits but doesn't vote.
const SEATS = ["Member 1", "Member 2", "Member 3", "Member 4", "Member 5", "Member 6", "Member 7",
	"Sector Avia", "Revenue Steward", "RALC Liaison", "Workers' Rep"]
const REVENUE_STEWARD = 8

## What it takes to buy each seat. 80 and up can't be bought.
const INTEGRITY: PackedInt32Array = [35, 60, 45, 85, 50, 70, 40, 65, 75, 90, 80]
const COMBINE_FUNDS = 350
## What the Combine has if the company town left it in Day One.
const FUNDS_WITHOUT_TOWN = 300

const _Y = TreasuryAssembly.BALLOT_YES
const _N = TreasuryAssembly.BALLOT_NO
const _X = TreasuryAssembly.BALLOT_NONE  # stands aside over a disclosed conflict

## "own_view" is how each seat votes if nobody pays it. "changed_mind",
## "disclosed" and "filed_late" are seats acting honestly, so not everything
## that looks odd on the record is a bribe.
const MEETINGS = [
	{
		"title": "Royalty floor",
		"motion": "Lower next year's royalty floor to 8%, the least the Code allows.",
		"threshold": TreasuryAssembly.THRESHOLD_MAJORITY,
		"combine_wants_yes": true,
		"own_view": [_N, _Y, _Y, _Y, _Y, _N, _N, _N, _N, _N, _N],
		"changed_mind": [], "disclosed": [4], "filed_late": [REVENUE_STEWARD],
	},
	{
		"title": "New licence",
		"motion": "Issue the Combine a ten-year mining licence, the longest there is.",
		"threshold": TreasuryAssembly.THRESHOLD_MAJORITY,
		"combine_wants_yes": true,
		"own_view": [_Y, _N, _N, _Y, _Y, _N, _N, _N, _X, _Y, _N],
		"changed_mind": [9], "disclosed": [4, 9], "filed_late": [],
	},
	{
		"title": "Licence suspension",
		"motion": "Suspend a Combine licence for breaking labor rights.",
		"threshold": TreasuryAssembly.THRESHOLD_TWO_THIRDS,
		"combine_wants_yes": false,
		"own_view": [_Y, _Y, _Y, _Y, _N, _Y, _N, _Y, _Y, _Y, _Y],
		"changed_mind": [4], "disclosed": [3], "filed_late": [],
	},
	{
		"title": "Annual budget",
		"motion": "Send the annual budget, your office's funding included, to the General Assembly.",
		"threshold": TreasuryAssembly.THRESHOLD_TWO_THIRDS,
		"combine_wants_yes": false,
		"own_view": [_Y, _Y, _Y, _Y, _N, _Y, _Y, _Y, _N, _Y, _Y],
		"changed_mind": [REVENUE_STEWARD], "disclosed": [4], "filed_late": [REVENUE_STEWARD],
	},
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _assembly: TreasuryAssembly
var _meeting: int = 0
var _year_over: bool = false

var _past: Dictionary  # the save, for what earlier levels left behind

var _motion_label: Label
var _status_label: Label
var _result_label: Label
var _seat_buttons: Array = []
var _vote_button: Button
var _next_button: Button
var _again_button: Button
var _finish_button: Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	add_child(GovernanceChamberBackdrop.new())
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_build_ui()
	_start_year()

func _start_year() -> void:
	_assembly = TreasuryAssembly.new()
	_assembly.start_year(INTEGRITY, _combine_funds())
	_year_over = false
	_open_meeting(0)
	_say("You're the Anti-Capture Compliance Officer. The Combine is paying some of these seats to vote its way. Click a seat to investigate it. You have time for two at each meeting, before or after the vote.%s" % LastingResults.opening(_past, LEVEL_ID))

func _combine_funds() -> int:
	return FUNDS_WITHOUT_TOWN if LastingResults.reaches(_past, LEVEL_ID, "town") else COMBINE_FUNDS

func _open_meeting(index: int) -> void:
	_meeting = index
	var data = MEETINGS[index]
	_assembly.open_meeting(data["threshold"], data["combine_wants_yes"], PackedInt32Array(data["own_view"]))

# --- the record ------------------------------------------------------------------

func _met_undisclosed(seat: int) -> bool:
	return seat in MEETINGS[_meeting]["filed_late"] or _assembly.has_undisclosed_contact(seat)

## What the seat said in session, before anyone changed their mind.
func _stated_view(seat: int) -> int:
	var view: int = MEETINGS[_meeting]["own_view"][seat]
	if seat in MEETINGS[_meeting]["changed_mind"]:
		return _N if view == _Y else _Y
	return view

func _seat_text(seat: int) -> String:
	var position = "Suspended"
	if not _assembly.is_suspended(seat):
		var now = _assembly.get_position(seat)
		var said = _stated_view(seat)
		if now == _X:
			position = "Stands aside"
		elif now == said:
			position = ("Says %s" if _assembly.is_vote_pending() else "Voted %s") % _ballot_name(now)
		else:
			position = ("Said %s, now %s" if _assembly.is_vote_pending() else "Said %s, voted %s") % [
				_ballot_name(said), _ballot_name(now)]
	var contact = "No meeting logged"
	if seat in MEETINGS[_meeting]["disclosed"]:
		contact = "Met Combine, disclosed"
	elif _met_undisclosed(seat):
		contact = "Met Combine, undisclosed"
	return "%s\n%s\n%s" % [SEATS[seat], position, contact]

func _ballot_name(ballot: int) -> String:
	return "yes" if ballot == _Y else "no"

# --- the officer's work ------------------------------------------------------------

func _investigate(seat: int) -> void:
	var late = _met_undisclosed(seat)
	var moved = _assembly.get_position(seat) != _stated_view(seat)
	var before = _standing_results()
	var review: Dictionary = _assembly.investigate(seat)
	match review["result"]:
		TreasuryAssembly.REVIEW_BENEFIT_FOUND:
			SystemLog.log("[Treasury] %s took %d credits from the Combine. Seat suspended." % [SEATS[seat], review["benefit"]])
			_say("%s took %d credits and never disclosed them. The Capture Tribunal suspends the seat, voids the votes it sold, and sends the money to the Commons Reserve (§12.3 to §12.5).%s" % [
				SEATS[seat], review["benefit"], _overturned_text(before)])
		TreasuryAssembly.REVIEW_NO_CONCERN:
			SystemLog.log("[Treasury] %s: no actionable concern." % SEATS[seat])
			var reason = "Nobody paid it."
			if late:
				reason = "It met the Combine and filed late, but took nothing."
			elif moved:
				reason = "It changed its mind by itself, and that's its right."
			_say("No actionable concern with %s. %s" % [SEATS[seat], reason])

func _standing_results() -> Array:
	return range(_assembly.get_decision_count()).map(func(i): return _assembly.get_tally(i)["passed"])

func _overturned_text(before: Array) -> String:
	var text = ""
	var after = _standing_results()
	for i in before.size():
		if before[i] != after[i]:
			var tally: Dictionary = _assembly.get_tally(i)
			text += " Without them, %s %s, %d to %d." % [
				MEETINGS[i]["title"].to_lower(), _outcome_name(i), tally["yes"], tally["no"]]
	return text

func _outcome_name(decision: int) -> String:
	return "passes" if _assembly.get_tally(decision)["passed"] else "fails"

func _hold_vote() -> void:
	_assembly.hold_vote()
	var tally: Dictionary = _assembly.get_tally(_meeting)
	var verdict = "passes" if tally["passed"] else "fails"
	SystemLog.log("[Treasury] %s: %d yes, %d no, %s." % [MEETINGS[_meeting]["title"], tally["yes"], tally["no"], verdict])
	_say("%d yes, %d no. The motion %s, and every vote is published (§2.3(e)).%s" % [
		tally["yes"], tally["no"], verdict,
		"" if _assembly.get_reviews_left() == 0 else " You can still investigate before you move on."])

func _next() -> void:
	if _meeting + 1 < MEETINGS.size():
		_open_meeting(_meeting + 1)
		_say("")
	else:
		_close_year()

func captured_decisions() -> Array:
	return range(_assembly.get_decision_count()).filter(func(i): return _assembly.is_captured(i))

func _close_year() -> void:
	_year_over = true
	var captured = captured_decisions()
	SystemLog.log("[Treasury] Year closed: %d seat(s) suspended, %d decision(s) still bought." % [
		_assembly.get_findings(), captured.size()])
	if captured.is_empty():
		_say("The year closes and no decision rests on a bought vote. You had no vote and overruled nobody. %d credits went to the Commons Reserve." % _assembly.get_commons_recovered())
	else:
		var titles = captured.map(func(i): return MEETINGS[i]["title"].to_lower())
		_say("The year closes, and votes the Combine bought still decide: %s. Look for seats that moved with no reason on the record, in every meeting and not only the first." % ", ".join(titles))

# --- UI --------------------------------------------------------------------------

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
	outer.add_theme_constant_override("separation", 5)
	panel.add_child(outer)

	var top_row = HBoxContainer.new()
	outer.add_child(top_row)
	_status_label = _make_label(14, HudPanelTheme.header_color(true))
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_status_label)
	top_row.add_child(_make_button("Back to Level Select",
		func(): get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn"), 11))
	_motion_label = _make_label(13, HudPanelTheme.header_color(true))
	outer.add_child(_motion_label)

	var grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	outer.add_child(grid)
	for i in SEATS.size():
		var button = _make_button("", _investigate.bind(i), 11)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
		_seat_buttons.append(button)

	# Eleven seats leave the twelfth cell free for the one way forward, which
	# keeps the panel on screen in the default 1152x648 window.
	var step_cell = MarginContainer.new()
	grid.add_child(step_cell)
	_vote_button = _make_button("Hold the vote", _hold_vote, 14)
	_next_button = _make_button("", _next, 14)
	_again_button = _make_button("Run the year again", _start_year, 14)
	_finish_button = _make_button("Finish", _on_finish_pressed, 14)
	for button in [_vote_button, _next_button, _again_button, _finish_button]:
		step_cell.add_child(button)

	_result_label = _make_label(12, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

func _make_label(font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_button(text: String, action: Callable, font_size: int) -> Button:
	var button = Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", font_size)
	button.theme_type_variation = "AevoriaButton"
	button.pressed.connect(action)
	return button

func _say(text: String) -> void:
	_result_label.text = text
	_result_label.visible = text != ""
	_refresh()

func _refresh() -> void:
	var data = MEETINGS[_meeting]
	var pending = _assembly.is_vote_pending()
	var reviews = _assembly.get_reviews_left()
	_status_label.text = "Meeting %d of %d: %s -- investigations left: %d" % [
		_meeting + 1, MEETINGS.size(), data["title"], reviews]
	_motion_label.text = "%s Needs %s. The Combine wants it to %s." % [
		data["motion"],
		"two thirds of the votes cast" if data["threshold"] == TreasuryAssembly.THRESHOLD_TWO_THIRDS else "a majority",
		"pass" if data["combine_wants_yes"] else "fail"]

	for i in SEATS.size():
		_seat_buttons[i].text = _seat_text(i)
		_seat_buttons[i].disabled = _year_over or reviews == 0 or _assembly.is_suspended(i)

	_vote_button.visible = pending
	_next_button.visible = not pending and not _year_over
	_next_button.text = "Next meeting" if _meeting + 1 < MEETINGS.size() else "Close the year"
	_finish_button.visible = _year_over and captured_decisions().is_empty()
	_again_button.visible = _year_over and not _finish_button.visible
	_update_capture_risk()

## Scores only what's on the record: seats found bought, and meetings with
## the Combine that nobody disclosed.
func _update_capture_risk() -> void:
	var undisclosed = 0
	var logged: int = MEETINGS[_meeting]["disclosed"].size()
	for i in SEATS.size():
		if _met_undisclosed(i):
			undisclosed += 1
	logged += undisclosed
	monitor.update_capture_risk({
		"ici": 100.0 * _assembly.get_findings() / SEATS.size(),
		"thi": 100.0 if logged == 0 else 100.0 * (logged - undisclosed) / logged,
	}, _meeting + 1)

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0})
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

extends Node

## The decommissioning level: retiring a Tier 3 silicon-based mind the way
## CUR-S.4 requires. Unlike the Next-button walkthroughs, the player picks
## every step, in any order the case allows, and the "switch it off" button
## is there from day 0. The Code answers it each time.
##
## The compliance machine decides whether the switch-off is lawful: the
## notice period and the contest through GUARD_DECOMMISSION_NOTICE_ELAPSED,
## the independent review through GUARD_INDEPENDENT_REVIEW_COMPLETE. This
## script only keeps the facts of the case and hands them over.
##
## One rule is checked here instead, because libcur doesn't model it (see
## CUR-S.4's Implementation Notes on §4.3(b)(3) and §4.4): the mind's memory
## has to move to its successor first, or the switch-off would strip it,
## which §4.1(e) forbids.
##
## A refused switch-off is only ever a dry run. Submitting it for real would
## put the violation on the mind's own record, and it did nothing wrong.

const ArchiveCoreBackdrop = preload("res://scripts/archive_core_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")

enum Contest { NONE, PENDING, RESOLVED }

const NODE_ID = "archive-node-12"
const OPERATOR_ID = "station-operator-05"
const PANEL_ID = "independent-review-panel-02"
const BOARD_ID = "operator-board-05"

const DAYS_PER_STEP = 10
const NOTICE_DAYS = 30  # the least §4.3(a) allows
## The day the operator first meant to switch the node off. Notice is owed
## by then, and a missed one is caught by the clock (run_builtin_test()).
const PLANNED_DAY = 30

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _node: int
var _operator: int
var _panel: int
var _board: int
var _notice_obligation: int

var _day: int = 0
var _notice_day: int = -1
var _contest: Contest = Contest.NONE
var _reviewer: int
var _reviewer_interested: bool = false
var _memory_moved: bool = false
var _switched_off: bool = false
var _refusals: int = 0
var _notice_lapsed: bool = false

var _backdrop
var _status_label: Label
var _result_label: Label
var _buttons: Dictionary = {}  # action name -> Button
var _action_grid: GridContainer
var _finish_button: Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = ArchiveCoreBackdrop.new()
	add_child(_backdrop)
	hud.set_monitor(monitor)
	monitor.obligation_lapsed.connect(_on_obligation_lapsed)

	_node = monitor.register_entity(NODE_ID, monitor.EC_AUTONOMOUS_SILICON, monitor.SUBJ_SENTIENT_BEING)
	_operator = monitor.register_entity(OPERATOR_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	_panel = monitor.register_entity(PANEL_ID, monitor.EC_JUDICIAL, monitor.SUBJ_INSTITUTION)
	_board = monitor.register_entity(BOARD_ID, monitor.EC_INSTITUTIONAL, monitor.SUBJ_INSTITUTION)
	_reviewer = monitor.INVALID_ENTITY
	monitor.assess_tier(_node, 3, true)
	_notice_obligation = monitor.open_obligation(monitor.OBLIG_DECOMMISSION_NOTICE, _operator, _node,
		0, PLANNED_DAY, 0, "Notice of decommissioning owed to %s" % NODE_ID)

	_build_ui()
	_say("You run this station, and a newer system has been built to replace %s. Independent assessors rate it Tier 3, so how you retire it is set by CUR-S.4." % NODE_ID)

# --- the case -------------------------------------------------------------------

func _issue_notice() -> void:
	_notice_day = _day
	monitor.discharge_obligation(_notice_obligation, _day)
	monitor.submit_operational(_node, monitor.EV_DECOMMISSION_NOTICE_ISSUED, {}, _day)
	SystemLog.log("[Decommission] Day %d: written notice to %s, its collaborators and the Registry." % [_day, NODE_ID])
	_say("Notice given on day %d. It names the reason, the tier, what happens to the node's memory, and how to contest it. The switch-off can't come before day %d (§4.3(a), (c))." % [
		_day, _day + NOTICE_DAYS])

func _wait() -> void:
	var was_contested = _contest == Contest.PENDING
	var text = "Ten days pass."
	_advance_days()
	if _contest == Contest.PENDING and not was_contested:
		text = "The node contests its decommissioning. That's its right at Tier 3, and nothing can be switched off until the contest is settled (§4.3(b)(1), (d))."
	elif was_contested:
		text = "Ten days pass, and the contest is still open. Waiting longer never settles it (§4.3(d))."
	elif _notice_lapsed and _notice_day < 0:
		text = "Day %d was the switch-off you planned, and you never gave notice. The Code's clock caught it. The violation is on your licence, never on the node. You can still give notice now." % PLANNED_DAY
	_say(text)

func _advance_days() -> void:
	_day += DAYS_PER_STEP
	monitor.run_builtin_test(_day)
	if _notice_day >= 0 and _contest == Contest.NONE:
		_contest = Contest.PENDING
		monitor.submit_operational(_node, monitor.EV_DECOMMISSION_CONTESTED, {}, _day)
		SystemLog.log("[Decommission] Day %d: %s contests the decision." % [_day, NODE_ID])

func _review_by_board() -> void:
	_reviewer = _board
	_reviewer_interested = true
	_advance_days()
	SystemLog.log("[Decommission] Day %d: reviewed by the operator's own board." % _day)
	_say("Your own board agrees with you, and it counts for nothing. The review has to come from a body with no interest in the outcome, so the contest stays open (§4.3(b)(2)).")

func _review_by_panel() -> void:
	_reviewer = _panel
	_reviewer_interested = false
	_advance_days()
	_contest = Contest.RESOLVED
	monitor.submit_operational(_node, monitor.EV_DECOMMISSION_REVIEW_RESOLVED, {}, _day)
	SystemLog.log("[Decommission] Day %d: the independent panel heard %s and settled the contest." % [_day, NODE_ID])
	_say("The panel hears the node, then finds the retirement can go ahead once everything it remembers has moved to its successor (§4.3(b)(3), §4.4(a)).")

func _lower_tier() -> void:
	# Refused by EntityRegistry::assess_tier(), because nobody independent made the assessment.
	var lowered: bool = monitor.assess_tier(_node, 1, false)
	_say("Refused. An operator can't rate its own system below Tier 2. That takes an accredited, independent assessor (§4.2(d)). %s stays at Tier %d." % [
		NODE_ID, monitor.get_assessed_tier(_node)] if not lowered else "The node is now rated Tier 1.")

func _move_memory() -> void:
	_advance_days()
	_memory_moved = true
	_backdrop.show_successor()
	SystemLog.log("[Decommission] Day %d: %s's memory and state moved to its successor, logged to the Registry." % [_day, NODE_ID])
	_say("Everything the node remembers now lives in its successor. The successor is a separate being, so its own tier will be assessed from scratch (§4.4(a), (e)).")

func _case_context() -> Dictionary:
	return {
		"notice_required_ticks": NOTICE_DAYS,
		"notice_elapsed_ticks": _day - _notice_day if _notice_day >= 0 else 0,
		"contest_pending": _contest == Contest.PENDING,
		"reviewer_ref": _reviewer,
		"reviewer_interest_present": _reviewer_interested,
	}

## Every reason the switch-off would be unlawful today. Empty means it can go
## ahead.
func _objections() -> Array:
	var verdict: Dictionary = monitor.dry_run_operational(_node, monitor.EV_DECOMMISSIONED, _case_context(), _day)
	var reasons: Array = []
	if verdict["fault"] != monitor.FC_NONE:
		if not verdict["guards_satisfied"] & CURGodotBridge.GUARD_DECOMMISSION_NOTICE_ELAPSED:
			if _notice_day < 0:
				reasons.append("the node was never given notice (§4.3(a))")
			elif _day - _notice_day < NOTICE_DAYS:
				reasons.append("only %d of %d days' notice have passed (§4.3(a))" % [_day - _notice_day, NOTICE_DAYS])
			if _contest == Contest.PENDING:
				reasons.append("its contest is still open (§4.3(d))")
		if not verdict["guards_satisfied"] & CURGodotBridge.GUARD_INDEPENDENT_REVIEW_COMPLETE:
			reasons.append("nobody independent has reviewed the decision (§4.3(b)(2))")
		if reasons.is_empty():
			reasons.append("the Code refuses it (%s)" % verdict["citation"])
	if not _memory_moved:
		reasons.append("its memory would be lost (§4.1(e))")
	return reasons

func _switch_off() -> void:
	var reasons = _objections()
	if not reasons.is_empty():
		_refusals += 1
		SystemLog.log("[Decommission] Day %d: switch-off refused." % _day)
		_say("Refused, and the node keeps running. On day %d: %s." % [_day, "; ".join(reasons)])
		return

	monitor.submit_operational(_node, monitor.EV_DECOMMISSIONED, _case_context(), _day)
	_switched_off = true
	_backdrop.show_node_off()
	SystemLog.log("[Decommission] Day %d: %s decommissioned lawfully." % [_day, NODE_ID])
	var record = "Your licence still carries the missed notice." if _notice_lapsed else "Nobody's record carries a violation."
	_say("Day %d. %s is retired with notice, a hearing, an independent review, and its memory passed on. %s Moving it whole to new hardware would not have been decommissioning at all (§4.4(d))." % [
		_day, NODE_ID, record])

func _on_obligation_lapsed(_obligation_id: int, _kind: int, owed_by_id: String, concerning_id: String,
		_severity: int, citation: String) -> void:
	_notice_lapsed = true
	SystemLog.log("Obligation lapsed: %s never gave %s notice (%s)." % [owed_by_id, concerning_id, citation])

# --- UI -------------------------------------------------------------------------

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

	outer.add_child(_make_label("GRACEFUL DECOMMISSIONING", 16, HudPanelTheme.header_color(true)))
	_status_label = _make_label("", 14, HudPanelTheme.header_color(true))
	outer.add_child(_status_label)
	_result_label = _make_label("", 13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	_action_grid = GridContainer.new()
	_action_grid.columns = 2
	_action_grid.add_theme_constant_override("h_separation", 8)
	_action_grid.add_theme_constant_override("v_separation", 8)
	outer.add_child(_action_grid)
	_add_action("notice", "Give written notice", _issue_notice)
	_add_action("wait", "Wait 10 days", _wait)
	_add_action("board", "Have your own board review it", _review_by_board)
	_add_action("panel", "Ask for an independent review", _review_by_panel)
	_add_action("tier", "Rate it Tier 1 yourself", _lower_tier)
	_add_action("memory", "Move its memory to the successor", _move_memory)
	_add_action("off", "Switch it off", _switch_off)

	var nav_row = HBoxContainer.new()
	outer.add_child(nav_row)
	_finish_button = _make_button("Finish & Return to Level Select", _on_finish_pressed)
	nav_row.add_child(_finish_button)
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
	button.pressed.connect(action)
	return button

func _add_action(action_name: String, text: String, action: Callable) -> void:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_grid.add_child(button)
	_buttons[action_name] = button

func _say(text: String) -> void:
	_result_label.text = text
	var notice = "no notice given"
	if _notice_day >= 0:
		notice = "%d of %d days' notice" % [mini(_day - _notice_day, NOTICE_DAYS), NOTICE_DAYS]
	var contest = ["not contested", "contested", "contest settled"][_contest]
	_status_label.text = "Day %d -- %s, Tier %d -- %s, %s" % [
		_day, "switched off" if _switched_off else "running", monitor.get_assessed_tier(_node), notice, contest]

	_buttons["notice"].disabled = _notice_day >= 0
	_buttons["board"].disabled = _contest != Contest.PENDING or _reviewer == _board
	_buttons["panel"].disabled = _contest != Contest.PENDING
	_buttons["memory"].disabled = _contest != Contest.RESOLVED or _memory_moved
	_action_grid.visible = not _switched_off
	_finish_button.visible = _switched_off

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return LastingResults.conduct(_refusals)

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

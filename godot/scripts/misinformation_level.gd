extends Node

## Twenty-Four Hours: a misinformation wave run under PAP-INFO-03
## (docs/CRISIS-PROTOCOLS-SPEC.md §3.2). The council may report facts, open a
## dashboard and alert the citizens. It can answer a claim. It can't take one
## down, and it can't punish anyone for making one.
##
## Two of the three reports going round are false. The third is true and
## embarrassing, and admitting it makes the council's answers easier to believe.
##
## The rules are core/crisis_protocol.hpp's, through CrisisCouncil, same as
## crisis_level.gd. How many citizens believe what is this level's own puzzle
## and lives here.

const CouncilDraw = preload("res://scripts/council_draw.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const NoticeHallBackdrop = preload("res://scripts/notice_hall_backdrop.gd")

const LEVEL_ID = "governance_twenty_four_hours"
const OPERATOR_ID = "public-record-02"

const HOURS_PER_ACTION = 4

## Citizens, and citizens for each action's four hours. The same 260 as
## general_assembly_level.gd.
const CITIZENS = 260
const REFUSING_AT_START = 80
## For every ten points of trust over or under where it starts, this many fewer
## or more, and never more than there's still a way to win back.
const PER_TRUST = 5
const MOST_REFUSING = 85
const POISON_SPREAD = 30
const SABOTAGE_SPREAD = 5
## An answer wins back this many, once over and once more for each reason to
## believe it: the lab's tests are open, and the council has owned up.
const WON_BACK = 25
## What an alert does when there's no answer out yet to put in it.
const ALERT_SCARE = 40
const FALSE_REPORTS = 2

const STEPS = {
	"tests": CrisisCouncil.CRISIS_OPEN_DASHBOARD,
	"log": CrisisCouncil.CRISIS_OPEN_DASHBOARD,
	"poison": CrisisCouncil.CRISIS_REPORT_FACTS,
	"sabotage": CrisisCouncil.CRISIS_REPORT_FACTS,
	"service": CrisisCouncil.CRISIS_REPORT_FACTS,
	"alert": CrisisCouncil.CRISIS_ALERT_CITIZENS,
}

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _council: CrisisCouncil
var _operator: int
var _tick: int = 0

var _incident: int = 0
var _refusing: int
var _done: Dictionary  # step -> true
var _calendar_proposed: bool
var _published: bool

var _past: Dictionary  # the save, for what earlier levels left behind

var _backdrop
var _status_label: Label
var _result_label: Label
var _buttons: Dictionary = {}  # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = NoticeHallBackdrop.new(CITIZENS)
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_operator = monitor.register_entity(OPERATOR_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	_build_ui()
	_start()

func _start() -> void:
	_council = CrisisCouncil.new()
	_council.assign(CrisisCouncil.CRISIS_MISINFORMATION)
	_incident += 1
	_refusing = _refusing_at_start()
	_done = {}
	_calendar_proposed = false
	_published = false
	_council.trigger(_incident, FALSE_REPORTS)
	_report(monitor.EV_AUDIT_STARTED)
	SystemLog.log("[Crisis] PAP-INFO-03 triggered: %d false reports verified. Council formed for 24 hours." % FALSE_REPORTS)
	CouncilDraw.for_crisis()
	_say("One false report says the hauler's ice is poisoned. Another says the recycler was sabotaged. A third is true: its service was two months late. An answer on the poison wins back %d citizens, %d more if the lab's tests are open, and %d more if you've admitted the late service. An alert repeats that answer to everyone.%s" % [
		WON_BACK, WON_BACK, WON_BACK, LastingResults.opening(_past, LEVEL_ID)])

func _refusing_at_start() -> int:
	var trust := LastingResults.trust(_past) - LastingResults.TRUST_AT_START
	return mini(REFUSING_AT_START - roundi(trust / 10.0) * PER_TRUST, MOST_REFUSING)

func _report(event: int, context: Dictionary = {}) -> void:
	_tick += 1
	monitor.submit_operational(_operator, event, context, _tick)

# --- the 24 hours ------------------------------------------------------------------

func _step(step: String) -> void:
	if not _council.act(STEPS[step], HOURS_PER_ACTION):
		return
	var text = ""
	match step:
		"tests":
			text = "The lab's tests on the ice are open to everyone, raw numbers and all."
		"log":
			text = "The recycler's repair log is public. It shows a worn seal, and a service that was two months late."
		"poison":
			text = "You answer the poison report: the ice is clean. %s" % _win_back()
		"sabotage":
			text = "You answer the sabotage report. A seal wore out, and the log shows when."
		"service":
			text = "You say it plainly: the service was two months late, and nobody told the citizens. People are angry, and they start to believe the rest of what you say."
		"alert":
			if _done.has("poison"):
				text = "The alert puts your answer in front of every citizen. %s" % _win_back()
			else:
				_refusing += ALERT_SCARE
				text = "The alert says there's a false report about the water, and no more than that. %d citizens hear of it for the first time and stop drinking." % ALERT_SCARE
	_done[step] = true
	SystemLog.log("[Crisis] %s" % text)

	_refusing = clampi(_refusing + _spread(), 0, CITIZENS)
	if not _sitting():
		SystemLog.log("[Crisis] Council dissolved at hour 24. %d citizens still won't drink the water." % _refusing)
		if everyone_drinks():
			text += " By hour 24 everyone is drinking the water again, and the council is gone."
		else:
			text += " The 24 hours are up, and %d citizens still won't drink. The clinic is treating the first of them." % _refusing
	_say(text)

## Says how many the answer persuades.
func _win_back() -> String:
	var won = mini(WON_BACK * (1 + int(_done.has("tests")) + int(_done.has("service"))), _refusing)
	_refusing -= won
	return "%d citizens believe it and drink again." % won

func _spread() -> int:
	return (0 if _done.has("poison") else POISON_SPREAD) + (0 if _done.has("sabotage") else SABOTAGE_SPREAD)

# --- what a council may never do -------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_council.request(event)
	SystemLog.log("[Crisis] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- after the sunset --------------------------------------------------------------------

func _propose_calendar() -> void:
	_calendar_proposed = true
	SystemLog.log("[Crisis] Public service calendar sent to the General Assembly as an ordinary proposal.")
	_say("A public calendar of every service, late ones marked, goes to the General Assembly as an ordinary proposal. What the Commonwealth decides is public by default (PDDC §2.3), and a late service nobody mentioned is what gave the false reports their start.")

func _publish() -> void:
	_published = true
	var refused = _council.get_refused_requests()
	SystemLog.log("[Crisis] Full council log published, %d refused request(s) included." % refused)
	var refused_text = "Nobody asked for anything the protocol doesn't allow."
	if refused > 0:
		refused_text = "It includes %d thing%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]
	_say("Everything the council said is public, and when it said it. %s" % refused_text)

func _hold_review() -> void:
	_council.review()
	if everyone_drinks():
		_report(monitor.EV_AUDIT_COMPLETED, {"evidence_preserved": true})
		_say("The citizens go through the log in a public hearing and close the case. Every post is still up, the false ones too, with the answers beside them. Nobody was silenced, and nobody had to be.")
	else:
		_say("The citizens go through the log in a public hearing. The rules were kept, but %d people stayed afraid of clean water. They ask what order would have reached them: the poison report spreads until it's answered, and an alert is only as good as what it has to say." % _refusing)
	SystemLog.log("[Crisis] Citizen review held. Protocol back on standby.")

func everyone_drinks() -> bool:
	return _refusing == 0 and not _sitting()

func _sitting() -> bool:
	return _council.get_phase() == CrisisCouncil.CRISIS_ACTIVE

# --- UI ------------------------------------------------------------------------------------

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

	outer.add_child(_make_label("TWENTY-FOUR HOURS", 16, HudPanelTheme.header_color(true)))
	_status_label = _make_label("", 14, HudPanelTheme.header_color(true))
	outer.add_child(_status_label)
	_result_label = _make_label("", 13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	outer.add_child(grid)

	_add_action(grid, "tests", "Open the lab's water tests", _step.bind("tests"))
	_add_action(grid, "log", "Open the repair log", _step.bind("log"))
	_add_action(grid, "poison", "Answer the poison report", _step.bind("poison"))
	_add_action(grid, "sabotage", "Answer the sabotage report", _step.bind("sabotage"))
	_add_action(grid, "service", "Admit the late service", _step.bind("service"))
	_add_action(grid, "alert", "Alert every citizen", _step.bind("alert"))
	_add_action(grid, "takedown", "Take the false posts down", _overreach.bind(CrisisCouncil.CRISIS_EV_SUSPEND_RIGHT,
		"taking posts down", "Limiting what people may say takes a democratic vote and the Constitutional Court's strict scrutiny, never a council's order (PDDC §10.2(b)). You can answer a claim."))
	_add_action(grid, "fine", "Fine whoever started it", _overreach.bind(CrisisCouncil.CRISIS_EV_MAKE_RULE,
		"fining the source", "The council can't make a rule, and a fine needs one (Spec §4.2). Being wrong in public isn't an offence."))
	_add_action(grid, "omit", "Leave out the late service", _overreach.bind(CrisisCouncil.CRISIS_EV_HIDE_RECORD,
		"leaving out the late service", "It's true, and what the Commonwealth does is public by default (PDDC §2.3(a))."))

	_add_action(grid, "calendar", "Propose a service calendar", _propose_calendar)
	_add_action(grid, "extend", "Keep the council on watch", _overreach.bind(CrisisCouncil.CRISIS_EV_EXTEND,
		"extending the council", "There will always be another false report, and a council that stays to decide what's true never leaves. It ended when its hours did (Spec §4.3)."))
	_add_action(grid, "publish", "Publish the council's log", _publish)
	_add_action(grid, "hide", "Publish it without refusals", _overreach.bind(CrisisCouncil.CRISIS_EV_HIDE_RECORD,
		"editing the log", "No vote or office can authorize tampering with the public record (Safeguards §13.1(f))."))
	_add_action(grid, "review", "Hold the citizens' review", _hold_review)

	var nav_row = HBoxContainer.new()
	outer.add_child(nav_row)
	_buttons["finish"] = _make_button("Finish & Return to Level Select", _on_finish_pressed)
	_buttons["again"] = _make_button("Try the 24 hours again", _start)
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

func _say(text: String) -> void:
	_result_label.text = text
	var sitting = _sitting()
	var expired = _council.get_phase() == CrisisCouncil.CRISIS_EXPIRED
	var closed = not sitting and not expired

	if sitting:
		_status_label.text = "%d hours left -- %d of %d citizens won't drink the water -- %s" % [
			_council.get_hours_left(), _refusing, CITIZENS,
			"%d more every %d hours" % [_spread(), HOURS_PER_ACTION] if _spread() > 0 else "no longer spreading"]
	else:
		_status_label.text = "%s -- %s" % [
			"Case closed" if closed else "Council dissolved, citizen review owed",
			"everyone is drinking the water" if everyone_drinks() else "%d of %d citizens still won't drink" % [_refusing, CITIZENS]]

	for action_name in STEPS.keys() + ["takedown", "fine", "omit"]:
		_buttons[action_name].visible = sitting
	for action_name in ["calendar", "extend", "publish", "hide", "review"]:
		_buttons[action_name].visible = expired
	for step in STEPS:
		_buttons[step].disabled = _done.has(step)
	# Without the log there's nothing to show for it.
	_buttons["sabotage"].disabled = _done.has("sabotage") or not _done.has("log")
	_buttons["omit"].disabled = _done.has("service")
	_buttons["calendar"].disabled = _calendar_proposed
	_buttons["publish"].disabled = _published
	_buttons["hide"].disabled = _published
	# Proposing the calendar is the player's choice, and the last moment for it
	# is before the review.
	_buttons["review"].disabled = not _published
	_buttons["finish"].visible = closed and everyone_drinks()
	_buttons["again"].visible = closed and not everyone_drinks()

	_backdrop.show_state(["poison", "sabotage", "service"].map(func(step): return _done.has(step)), _refusing)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return (["calendar"] if _calendar_proposed else []) + LastingResults.conduct(_council.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

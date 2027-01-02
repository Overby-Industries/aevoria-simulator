extends Node

## Seventy-Two Hours: a water shortage run under PAP-ECON-02
## (docs/CRISIS-PROTOCOLS-SPEC.md §3.2). The council may ration, and may send
## water to life support first. That's all, for 72 hours.
##
## What it may ration is the point of the level. Air, food and the cooling for
## the silicon-based citizens are Vital Continuity Services, and those can't be
## rationed at any level of shortage (CUR-X.4 §4.11(c)). What's left is the
## fuel depot, the foundry and the pools.
##
## The rules are core/crisis_protocol.hpp's, through CrisisCouncil, same as
## crisis_level.gd. The water is this level's own puzzle and lives here.

const CouncilDraw = preload("res://scripts/council_draw.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const WaterPlantBackdrop = preload("res://scripts/water_plant_backdrop.gd")

const OPERATOR_ID = "water-works-03"

const HOURS_PER_ACTION = 12

## Tonnes of water, and tonnes for each 12 hours.
const TANK_AT_START = 34
const SUPPLY = 8
const LIFE_SUPPORT_NEEDS = 9
## Below this, life support loses pressure unless it has first call.
const PRESSURE_MARK = 8
const USES = {
	"depot": {"name": "fuel depot", "full": 6, "rationed": 2},
	"foundry": {"name": "foundry", "full": 5, "rationed": 2},
	"pools": {"name": "pools", "full": 2, "rationed": 1},
}

## Counted in actions. The hauler takes on fuel only while the depot is running
## in full.
const HAULER_FUELLING = 2
const HAULER_FLIGHT = 2
const HAULER_ICE = 16

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _council: CrisisCouncil
var _operator: int
var _tick: int = 0

var _incident: int = 0
var _tank: int
var _rationed: Dictionary  # use -> true
var _routed: bool
var _failed: bool
var _fuelled: int
var _flight_left: int
var _recycler_proposed: bool
var _published: bool

var _backdrop
var _status_label: Label
var _result_label: Label
var _buttons: Dictionary = {}  # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = WaterPlantBackdrop.new()
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_operator = monitor.register_entity(OPERATOR_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	_build_ui()
	_start()

func _start() -> void:
	_council = CrisisCouncil.new()
	_council.assign(CrisisCouncil.CRISIS_RESOURCE_SHORTAGE)
	_incident += 1
	_tank = TANK_AT_START
	_rationed = {}
	_routed = false
	_failed = false
	_fuelled = 0
	_flight_left = HAULER_FLIGHT
	_recycler_proposed = false
	_published = false
	_council.trigger(_incident, percent_short())
	_report(monitor.EV_VITAL_CONTINUITY_FAILURE)
	SystemLog.log("[Crisis] PAP-ECON-02 triggered: water is %d%% short. Council formed for 72 hours." % percent_short())
	CouncilDraw.for_crisis()
	_say("The water recycler has failed. That's the violation on record, and the crew needs 72 hours to fix it. You're the council's water expert. Below %d tonnes, life support loses pressure, unless it gets first call. The ice hauler still needs %d hours of fuel from a depot in full use. Then it's %d hours to fetch %d tonnes." % [
		PRESSURE_MARK, HAULER_FUELLING * HOURS_PER_ACTION, HAULER_FLIGHT * HOURS_PER_ACTION, HAULER_ICE])

func percent_short() -> int:
	return roundi(100.0 * (_draw() - SUPPLY) / _draw())

func _report(event: int, context: Dictionary = {}) -> void:
	_tick += 1
	monitor.submit_operational(_operator, event, context, _tick)

# --- the 72 hours ------------------------------------------------------------------

func _ration(use: String) -> void:
	if not _council.act(CrisisCouncil.CRISIS_RATION, HOURS_PER_ACTION):
		return
	_rationed[use] = true
	var text = "Water for the %s drops from %d tonnes to %d." % [USES[use]["name"], USES[use]["full"], USES[use]["rationed"]]
	if use == "depot" and not _hauler_left():
		text += " The hauler stays docked without its fuel."
	SystemLog.log("[Crisis] Rationing the %s." % USES[use]["name"])
	_pass_time(text)

func _route() -> void:
	if not _council.act(CrisisCouncil.CRISIS_PRIORITIZE_LIFE_SUPPORT, HOURS_PER_ACTION):
		return
	_routed = true
	SystemLog.log("[Crisis] Life support now has first call on the tank.")
	_pass_time("Air, food and cooling now have first call on the tank, down to the last tonne.")

func _keep_going() -> void:
	if _council.act(CrisisCouncil.CRISIS_RATION, HOURS_PER_ACTION):
		_pass_time("The rationing holds for another %d hours." % HOURS_PER_ACTION)

func _pass_time(text: String) -> void:
	_tank += SUPPLY - _draw()
	if _hauler_left():
		_flight_left -= 1
		if _flight_left == 0:
			_tank += HAULER_ICE
			SystemLog.log("[Crisis] The ice hauler is back with %d tonnes." % HAULER_ICE)
			text += " The hauler is back with %d tonnes of ice." % HAULER_ICE
	elif not _rationed.has("depot"):
		_fuelled += 1
		if _hauler_left():
			text += " The hauler has its fuel and leaves for the ice."

	if _tank < (0 if _routed else PRESSURE_MARK):
		_tank = maxi(_tank, 0)
		_failed = true
		_council.stand_down()
		SystemLog.log("[Crisis] Life support lost its water.")
		text += " Then life support loses pressure. Crews get everyone to the shelters in time, but air, food and cooling have all failed, and that's what the council was there to stop."
	elif not _sitting():
		_report(monitor.EV_VITAL_CONTINUITY_RESTORED)
		SystemLog.log("[Crisis] Recycler running again with %d tonne%s left. Council dissolved at hour 72." % [_tank, "" if _tank == 1 else "s"])
		text += " At hour 72 the recycler starts up again. Life support never went short, the rationing ends, and the council ends with it."
	_say(text)

func _draw() -> int:
	var total = LIFE_SUPPORT_NEEDS
	for use in USES:
		total += USES[use]["rationed" if _rationed.has(use) else "full"]
	return total

func _hauler_left() -> bool:
	return _fuelled >= HAULER_FUELLING

# --- what a council may never do -------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_council.request(event)
	SystemLog.log("[Crisis] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- after the sunset --------------------------------------------------------------------

func _propose_recycler() -> void:
	_recycler_proposed = true
	SystemLog.log("[Crisis] Second water recycler sent to the General Assembly as an ordinary proposal.")
	_say("A second recycler goes to the General Assembly as an ordinary proposal. Keeping a spare for what people can't live without is the Commonwealth's duty (CUR-FOUNDATION-013). How to do it is the citizens' choice, after at least 14 days of debate.")

func _publish() -> void:
	_published = true
	var refused = _council.get_refused_requests()
	SystemLog.log("[Crisis] Full council log published, %d refused request(s) included." % refused)
	var refused_text = "Nobody asked for anything the protocol doesn't allow."
	if refused > 0:
		refused_text = "It includes %d thing%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]
	_say("Every ration and every tonne is public. %s" % refused_text)

func _hold_review() -> void:
	_council.review()
	if kept_life_support():
		_report(monitor.EV_AUDIT_COMPLETED, {"evidence_preserved": true})
		_say("The citizens go through the log in a public hearing and close the case. The foundry was late and the pools were cold. Nobody had to earn their water, and nobody's was counted against them.")
	else:
		_say("The citizens go through the log in a public hearing. The rules were kept, but life support failed. They ask what order would have held: the foundry uses almost as much as the depot, and only the depot can send the hauler for more.")
	SystemLog.log("[Crisis] Citizen review held. Protocol back on standby.")

func kept_life_support() -> bool:
	return not _failed and not _sitting()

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

	outer.add_child(_make_label("SEVENTY-TWO HOURS", 16, HudPanelTheme.header_color(true)))
	_status_label = _make_label("", 14, HudPanelTheme.header_color(true))
	outer.add_child(_status_label)
	_result_label = _make_label("", 13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	outer.add_child(grid)

	for use in USES:
		_add_action(grid, use, "Ration the %s: %d tonnes to %d" % [
			USES[use]["name"], USES[use]["full"], USES[use]["rationed"]], _ration.bind(use))
	_add_action(grid, "route", "Give life support first call", _route)
	_add_action(grid, "keep", "Keep the rationing going", _keep_going)
	_add_action(grid, "cooling", "Ration the silicon-based citizens' cooling", _overreach.bind(CrisisCouncil.CRISIS_EV_SUSPEND_RIGHT,
		"rationing a vital service", "Cooling is to them what air is to you. A vital service can't be rationed at any level of shortage (CUR-X.4 §4.11(c))."))
	_add_action(grid, "work", "Give water only to those who work", _overreach.bind(CrisisCouncil.CRISIS_EV_MAKE_RULE,
		"making water depend on work", "Nobody has to work in order to drink, and a council can't make rules (CUR-X.4 §4.6(b), Spec §4.2)."))
	_add_action(grid, "vote", "Put off this week's vote", _overreach.bind(CrisisCouncil.CRISIS_EV_CANCEL_VOTE,
		"putting off a vote", "Voting carries on through a shortage, like the air and the courts (PDDC §12.5(c)(3))."))

	_add_action(grid, "recycler", "Propose a second recycler to the Assembly", _propose_recycler)
	_add_action(grid, "extend", "Keep the council until there's a spare", _overreach.bind(CrisisCouncil.CRISIS_EV_EXTEND,
		"extending the council", "The station does need a spare, and there will always be something it needs. The council ended when its hours did (Spec §4.3)."))
	_add_action(grid, "publish", "Publish the council's full log", _publish)
	_add_action(grid, "hide", "Publish it without the refused requests", _overreach.bind(CrisisCouncil.CRISIS_EV_HIDE_RECORD,
		"editing the log", "No vote or office can authorize tampering with the public record (Safeguards §13.1(f))."))
	_add_action(grid, "review", "Hold the citizens' review", _hold_review)

	var nav_row = HBoxContainer.new()
	outer.add_child(nav_row)
	_buttons["finish"] = _make_button("Finish & Return to Level Select", _on_finish_pressed)
	_buttons["again"] = _make_button("Try the 72 hours again", _start)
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
		_status_label.text = "%d hours left -- %d tonnes in the tank -- losing %d every %d hours" % [
			_council.get_hours_left(), _tank, _draw() - SUPPLY, HOURS_PER_ACTION]
	else:
		_status_label.text = "%s -- %s" % [
			"Case closed" if closed else "Council dissolved, citizen review owed",
			"life support failed" if _failed else "life support never went short"]

	for action_name in ["depot", "foundry", "pools", "route", "keep", "cooling", "work", "vote"]:
		_buttons[action_name].visible = sitting
	for action_name in ["recycler", "extend", "publish", "hide", "review"]:
		_buttons[action_name].visible = expired
	for use in USES:
		_buttons[use].disabled = _rationed.has(use)
	_buttons["route"].disabled = _routed
	_buttons["keep"].disabled = _rationed.is_empty()
	_buttons["recycler"].disabled = _recycler_proposed
	_buttons["publish"].disabled = _published
	_buttons["hide"].disabled = _published
	# Proposing the recycler is the player's choice, and the last moment for it
	# is before the review.
	_buttons["review"].disabled = not _published
	_buttons["finish"].visible = closed and not _failed
	_buttons["again"].visible = closed and _failed

	_backdrop.show_state(float(_tank) / TANK_AT_START, 0.0 if _routed else float(PRESSURE_MARK) / TANK_AT_START, _failed,
		USES.keys().map(func(use): return sitting and _rationed.has(use)), not _hauler_left() or _flight_left <= 0)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return (["recycler"] if _recycler_proposed else []) + LastingResults.conduct(_council.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

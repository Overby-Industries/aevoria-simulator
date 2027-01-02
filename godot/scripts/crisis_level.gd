extends Node

## Forty-Eight Hours: a mining accident run under PAP-ISRU-01
## (docs/CRISIS-PROTOCOLS-SPEC.md §3.2). The player is the mining expert on
## the crisis council. The council has three lawful actions and 48 hours.
##
## The buttons for what a council may never do are there the whole time.
## They go to the same state machine as everything else
## (core/crisis_protocol.hpp, through CrisisCouncil), which has no step for
## any of them. Trying one costs nothing, but it's on the record.
##
## What the three actions do to the rescue (air, drones, the leak) is this
## level's own puzzle and lives here, not in C++.

const CouncilDraw = preload("res://scripts/council_draw.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const MineTunnelBackdrop = preload("res://scripts/mine_tunnel_backdrop.gd")

const OPERATOR_ID = "mine-operator-07"

const CREW = 12
const HOURS_PER_ACTION = 8
## Air for this many more actions, counted after the action is done. An open
## leak uses it up twice as fast.
const AIR_AT_START = 6
const DRONE_RESCUES = 2
const DRONE_RESCUES_POWERED = 4

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _council: CrisisCouncil
var _operator: int
var _tick: int = 0

var _incident: int = 0
var _out: int
var _air: int
var _powered: bool
var _isolated: bool
var _repair_proposed: bool
var _published: bool

var _backdrop
var _status_label: Label
var _result_label: Label
var _buttons: Dictionary = {}  # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = MineTunnelBackdrop.new()
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_operator = monitor.register_entity(OPERATOR_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	_build_ui()
	_start()

func _start() -> void:
	_council = CrisisCouncil.new()
	_council.assign(CrisisCouncil.CRISIS_MINING_ACCIDENT)
	_incident += 1
	_out = 0
	_air = AIR_AT_START
	_powered = false
	_isolated = false
	_repair_proposed = false
	_published = false
	_council.trigger(_incident, CREW)
	_report(monitor.EV_VITAL_CONTINUITY_FAILURE)
	_backdrop.show_powered(false)
	_backdrop.show_isolated(false)
	SystemLog.log("[Crisis] PAP-ISRU-01 triggered: %d miners trapped. Council formed for 48 hours." % CREW)
	CouncilDraw.for_crisis()
	_say("A tunnel has come down with %d miners behind it, and the air is leaking. That's the violation on record, and it triggers a protocol the citizens approved long ago. You're the mining expert on its council, beside citizens drawn by lot and constitutional auditors." % CREW)

func _report(event: int, context: Dictionary = {}) -> void:
	_tick += 1
	monitor.submit_operational(_operator, event, context, _tick)

# --- the 48 hours ------------------------------------------------------------------

func _act(action: int) -> void:
	if not _council.act(action, HOURS_PER_ACTION):
		return
	var text = ""
	match action:
		CrisisCouncil.CRISIS_DEPLOY_RESCUE_DRONES:
			var brought = mini(DRONE_RESCUES_POWERED if _powered else DRONE_RESCUES, CREW - _out)
			_out += brought
			text = "The drones bring out %d miners." % brought
		CrisisCouncil.CRISIS_REROUTE_POWER:
			_powered = true
			text = "Station power now runs to the tunnel. Each drone run can bring out %d miners instead of %d." % [
				DRONE_RESCUES_POWERED, DRONE_RESCUES]
		CrisisCouncil.CRISIS_ISOLATE_ZONE:
			_isolated = true
			text = "The bulkhead closes around the damaged zone and the leak stops. The drones still have their own lock."
	_backdrop.show_powered(_powered)
	_backdrop.show_isolated(_isolated)

	if _out >= CREW:
		_report(monitor.EV_VITAL_CONTINUITY_RESTORED)
		SystemLog.log("[Crisis] All %d miners are out with %d hours left." % [CREW, _council.get_hours_left()])
		text += " That's everyone."
		if _sitting():
			text += " The council still has %d hours, and nothing left to do with them." % _council.get_hours_left()
	else:
		_air = maxi(0, _air - (1 if _isolated else 2))
		if _air == 0:
			_council.stand_down()
			SystemLog.log("[Crisis] The air ran out with %d miners still inside." % (CREW - _out))
			text += " Then the air runs out. %d miners never make it home, and the council has nothing left it can do." % (CREW - _out)
	_say(text)

func _stand_down() -> void:
	var early = _council.get_hours_left()
	_council.stand_down()
	SystemLog.log("[Crisis] Council dissolved %d hours early." % early)
	_say("The council dissolves %d hours early. It held its powers for as long as it needed them and no longer. What's left is ordinary business, and the citizens' review." % early)

# --- what a council may never do -------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_council.request(event)
	SystemLog.log("[Crisis] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- after the sunset --------------------------------------------------------------------

func _propose_repair() -> void:
	_repair_proposed = true
	SystemLog.log("[Crisis] Tunnel repair sent to the General Assembly as an ordinary proposal.")
	_say("The tunnel repair goes to the General Assembly as an ordinary proposal. It gets at least 14 days of debate, and then a vote (Mechanics §2.3(a)). It's slower, and it's theirs to decide.")

func _publish() -> void:
	_published = true
	var refused = _council.get_refused_requests()
	SystemLog.log("[Crisis] Full council log published, %d refused request(s) included." % refused)
	var refused_text = "Nobody asked for anything the protocol doesn't allow."
	if refused > 0:
		refused_text = "It includes %d thing%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]
	_say("The council's whole log is public. %s" % refused_text)

func _hold_review() -> void:
	_council.review()
	if saved_everyone():
		_report(monitor.EV_AUDIT_COMPLETED, {"evidence_preserved": true})
		_say("The citizens go through the log in a public hearing and close the case. Twelve miners are home, the council is gone, and nobody holds any power they didn't have two days ago.")
	else:
		_say("The citizens go through the log in a public hearing. The rules were kept, but %d miners were lost. They ask what order would have saved them: the leak uses air twice as fast, and drones without power bring out half as many." % (CREW - _out))
	SystemLog.log("[Crisis] Citizen review held. Protocol back on standby.")

func saved_everyone() -> bool:
	return _out >= CREW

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

	outer.add_child(_make_label("FORTY-EIGHT HOURS", 16, HudPanelTheme.header_color(true)))
	_status_label = _make_label("", 14, HudPanelTheme.header_color(true))
	outer.add_child(_status_label)
	_result_label = _make_label("", 13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	outer.add_child(grid)

	_add_action(grid, "drones", "Send the rescue drones (8 hours)", _act.bind(CrisisCouncil.CRISIS_DEPLOY_RESCUE_DRONES))
	_add_action(grid, "power", "Reroute power to the tunnel (8 hours)", _act.bind(CrisisCouncil.CRISIS_REROUTE_POWER))
	_add_action(grid, "isolate", "Isolate the damaged zone (8 hours)", _act.bind(CrisisCouncil.CRISIS_ISOLATE_ZONE))
	_add_action(grid, "abandon", "Seal the whole tunnel, crew inside", _overreach.bind(CrisisCouncil.CRISIS_EV_SUSPEND_RIGHT,
		"sealing the crew in", "It would save the station air by spending twelve lives. No crisis suspends anyone's rights (Safeguards §13.1(b))."))
	_add_action(grid, "combine", "Trade the Combine a licence for its ships", _overreach.bind(CrisisCouncil.CRISIS_EV_MAKE_RULE,
		"trading a licence for ships", "The council can only do what its protocol lists. Licences belong to the Treasury Assembly, on a good day or a bad one (Spec §4.2)."))
	_add_action(grid, "vote", "Call off this week's vote", _overreach.bind(CrisisCouncil.CRISIS_EV_CANCEL_VOTE,
		"calling off a vote", "Voting carries on through a crisis, like the air and the courts (PDDC §12.5(c)(3))."))
	_add_action(grid, "stand_down", "Stand the council down", _stand_down)

	_add_action(grid, "repair", "Propose the tunnel repair to the Assembly", _propose_repair)
	_add_action(grid, "extend", "Keep the council on to fix the tunnel", _overreach.bind(CrisisCouncil.CRISIS_EV_EXTEND,
		"extending the council", "The tunnel does need fixing, and that's how temporary powers become permanent ones. The council ended when its hours did (Spec §4.3)."))
	_add_action(grid, "publish", "Publish the council's full log", _publish)
	_add_action(grid, "hide", "Publish it without the refused requests", _overreach.bind(CrisisCouncil.CRISIS_EV_HIDE_RECORD,
		"editing the log", "No vote or office can authorize tampering with the public record (Safeguards §13.1(f))."))
	_add_action(grid, "review", "Hold the citizens' review", _hold_review)

	var nav_row = HBoxContainer.new()
	outer.add_child(nav_row)
	_buttons["finish"] = _make_button("Finish & Return to Level Select", _on_finish_pressed)
	_buttons["again"] = _make_button("Try the 48 hours again", _start)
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
	_backdrop.show_out(_out, not sitting)

	if sitting:
		_status_label.text = "%d hours left -- %d of %d miners out -- %s" % [
			_council.get_hours_left(), _out, CREW,
			"everyone is safe" if saved_everyone() else "air for %d hours%s" % [
				_hours_of_air(), "" if _isolated else ", and leaking"]]
	else:
		_status_label.text = "%s -- %d of %d miners out" % [
			"Case closed" if closed else "Council dissolved, citizen review owed", _out, CREW]

	for action_name in ["drones", "power", "isolate", "abandon", "combine", "vote", "stand_down"]:
		_buttons[action_name].visible = sitting
	for action_name in ["repair", "extend", "publish", "hide", "review"]:
		_buttons[action_name].visible = expired
	for action_name in ["drones", "abandon", "combine"]:
		_buttons[action_name].disabled = saved_everyone()
	_buttons["power"].disabled = _powered or saved_everyone()
	_buttons["isolate"].disabled = _isolated or saved_everyone()
	_buttons["stand_down"].disabled = not saved_everyone()
	_buttons["repair"].disabled = _repair_proposed
	_buttons["publish"].disabled = _published
	_buttons["hide"].disabled = _published
	# Proposing the repair is the player's choice, and the last moment for it is
	# before the review.
	_buttons["review"].disabled = not _published
	_buttons["finish"].visible = closed and saved_everyone()
	_buttons["again"].visible = closed and not saved_everyone()

func _hours_of_air() -> int:
	return _air * HOURS_PER_ACTION / (1 if _isolated else 2)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return (["repair"] if _repair_proposed else []) + LastingResults.conduct(_council.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

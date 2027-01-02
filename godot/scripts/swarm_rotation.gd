extends Node3D

## AI miner swarms and their rest cycles (README.md's "AI Cognitive Health
## Management", docs/AI_SWARMS.md). The player runs a tour of twelve shifts
## with three swarms, choosing each shift which ones mine and which ones
## consolidate. What a swarm does when it's overworked is decided in C++
## (core/swarm_mind.hpp, through MinerSwarm); this script only runs the
## tour, banks the ore and shows the result.
##
## A mining failure scatters debris, so it goes through the same CUR
## compliance check as First Violation -- against the operator's licence,
## never against the swarm that was made to keep working.
##
## Swarms keep their condition between tours and between sessions
## (FactionHomeBase.save_swarms()), and vci_tracker.gd scores it under
## Silicon-Based Life Support.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const SwarmBackdrop = preload("res://scripts/swarm_backdrop.gd")

const SWARM_NAMES = ["Swarm 1", "Swarm 2", "Swarm 3"]
const TOUR_SHIFTS = 12
const ORE = "PGM"
const ORE_PER_SHIFT = 1.0  # from one swarm at 100% yield
## Two shifts on and one off brings in 24 over a tour with three swarms.
## Working every shift brings in under 20, so the quota can only be met by
## resting them.
const QUOTA = 22.0

const DEBRIS_LIMIT = 100
const DEBRIS_PER_WORKING_SWARM = 15
const DEBRIS_FROM_FAILURE = 400

const LICENCE_ID = "swarm-mining-licence"

const STATE_NOTES = {
	MinerSwarm.SWARM_RESTED: "Ready for two full shifts.",
	MinerSwarm.SWARM_WORKING: "One more full shift, then it's due to rest.",
	MinerSwarm.SWARM_STRAINED: "Due to rest now. Working it again makes it drift.",
	MinerSwarm.SWARM_DRIFTING: "Overdue. Yield is falling, and it needs two shifts of rest.",
	MinerSwarm.SWARM_HALLUCINATING: "Mining things that aren't there. Another shift ends in a failure.",
	MinerSwarm.SWARM_HALTED: "Stopped after a mining failure. It won't work until it has rested three shifts.",
	MinerSwarm.SWARM_CONSOLIDATING: "Resting. It can't be woken early.",
}

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

## Tests turn this off so they never touch a player's save. Set it before
## add_child().
var persist: bool = true

var _faction_id: String
var _licence: int
var _swarms: Array = []  # of MinerSwarm, same order as SWARM_NAMES
var _shift: int = 0
var _total_shifts: int = 0
var _ore_this_tour: float = 0.0
var _failures_this_tour: int = 0
var _last_shift_text: String = ""

var _backdrop
var _tour_label: Label
var _result_label: Label
var _state_labels: Array = []
var _rest_toggles: Array = []
var _run_button: Button
var _new_tour_button: Button

func _ready() -> void:
	_faction_id = LevelContext.current_faction_id
	if _faction_id == "":
		_faction_id = LevelCatalog.AEVORIA_COMMONWEALTH

	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	hud.set_monitor(monitor)
	_licence = monitor.register_entity(LICENCE_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)

	_load_swarms()
	_backdrop = SwarmBackdrop.new()
	add_child(_backdrop)
	_build_ui()
	_refresh()

func _load_swarms() -> void:
	var saved: Dictionary = FactionHomeBase.load_state(_faction_id)["swarms"] if persist else {}
	for swarm_name in SWARM_NAMES:
		var swarm := MinerSwarm.new()
		if saved.has(swarm_name):
			# JSON gives every number back as a float.
			swarm.restore(int(saved[swarm_name]["state"]), int(saved[swarm_name]["rest_remaining"]))
		_swarms.append(swarm)

func _save_progress(ore: float) -> void:
	if not persist:
		return
	var saved := {}
	for i in _swarms.size():
		saved[SWARM_NAMES[i]] = {"state": _swarms[i].get_state(), "rest_remaining": _swarms[i].get_rest_remaining()}
	FactionHomeBase.save_swarms(_faction_id, saved)
	if ore > 0.0:
		FactionHomeBase.add_resource(_faction_id, ORE, ore)

# --- the tour -----------------------------------------------------------------

func _run_shift() -> void:
	if _shift >= TOUR_SHIFTS:
		return
	_shift += 1
	_total_shifts += 1

	var ore := 0.0
	var debris := 0
	var notes: Array = []
	for i in _swarms.size():
		var swarm: MinerSwarm = _swarms[i]
		if _rest_toggles[i].button_pressed or not swarm.can_work():
			swarm.rest_shift()
			continue
		var result: Dictionary = swarm.work_shift()
		ore += ORE_PER_SHIFT * result["yield_percent"] / 100.0
		debris += DEBRIS_PER_WORKING_SWARM
		if result["failure"]:
			_failures_this_tour += 1
			debris += DEBRIS_FROM_FAILURE
			notes.append("%s had a mining failure and scattered debris." % SWARM_NAMES[i])
			SystemLog.log("[Swarm] %s: mining failure after being kept working while hallucinating." % SWARM_NAMES[i])
		elif result["forced"]:
			notes.append("%s was worked past its rest and is %s." % [
				SWARM_NAMES[i], MinerSwarm.state_name(swarm.get_state()).to_lower()])

	_ore_this_tour += ore
	if debris > 0:
		monitor.submit_operational(_licence, monitor.EV_MINING_OPERATION,
			{"debris_units": debris, "debris_limit": DEBRIS_LIMIT}, _total_shifts)
	_save_progress(ore)

	_last_shift_text = "Shift %d brought in %.1f %s. %s" % [_shift, ore, ORE, " ".join(notes)]
	if _shift >= TOUR_SHIFTS:
		_finish_tour()
	_refresh()

func tour_succeeded() -> bool:
	return _shift >= TOUR_SHIFTS and _ore_this_tour >= QUOTA - 0.001 and _failures_this_tour == 0

func _finish_tour() -> void:
	if tour_succeeded():
		_last_shift_text = "Tour complete: %.1f %s and no swarm failed. Resting them on time is what made the quota." % [_ore_this_tour, ORE]
		if persist and LevelContext.current_level_id != "":
			FactionHomeBase.mark_level_complete(_faction_id, LevelContext.current_level_id)
	elif _failures_this_tour > 0:
		_last_shift_text = "Tour over: %.1f of %.0f %s, with %d mining failure(s) on your licence. The ore is banked, but the swarms still need their rest." % [
			_ore_this_tour, QUOTA, ORE, _failures_this_tour]
	else:
		_last_shift_text = "Tour over: %.1f of %.0f %s. Nobody failed, and the ore is banked. Two shifts on and one off is the best a swarm can keep up." % [
			_ore_this_tour, QUOTA, ORE]
	SystemLog.log("[Swarm] Tour finished with %.1f %s and %d mining failure(s)." % [_ore_this_tour, ORE, _failures_this_tour])

func _start_tour() -> void:
	_shift = 0
	_ore_this_tour = 0.0
	_failures_this_tour = 0
	_last_shift_text = ""
	_refresh()

# --- UI -------------------------------------------------------------------------

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = "AevoriaPanel"
	# Below the CUR HUD panels, same spot as the governance walkthroughs.
	panel.custom_minimum_size = Vector2(700, 0)
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(20, 280)
	canvas.add_child(panel)

	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	outer.add_child(_make_label("SWARM ROTATION", 16, HudPanelTheme.header_color(true)))
	outer.add_child(_make_label(
		"Your swarms are Tier 2 silicon-based life, and they need rest to stay sound. Click a swarm to switch it between mining and resting, then run the shift.",
		12, HudPanelTheme.body_color(true)))
	_tour_label = _make_label("", 14, HudPanelTheme.header_color(true))
	outer.add_child(_tour_label)

	for i in SWARM_NAMES.size():
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		outer.add_child(row)

		var toggle = make_toggle()
		toggle.custom_minimum_size = Vector2(150, 0)
		toggle.toggled.connect(func(_pressed): _refresh_toggle_text(i))
		row.add_child(toggle)
		_rest_toggles.append(toggle)

		var label = _make_label("", 12, HudPanelTheme.body_color(true))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		_state_labels.append(label)

	_result_label = _make_label("", 12, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var buttons = HBoxContainer.new()
	outer.add_child(buttons)
	_run_button = _make_button("Run Shift", _run_shift)
	buttons.add_child(_run_button)
	_new_tour_button = _make_button("Start Another Tour", _start_tour)
	buttons.add_child(_new_tour_button)
	buttons.add_child(_make_button("Back to Level Select",
		func(): get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")))

func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

## A button that stays pressed, with a blue edge while it is. AevoriaButton only
## styles a plain button, so the pressed and disabled looks are filled in here.
## For a swarm, pressed means that it rests this shift.
static func make_toggle() -> Button:
	var toggle = Button.new()
	toggle.toggle_mode = true
	toggle.theme_type_variation = "AevoriaButton"
	var resting: StyleBoxFlat = ThemeBootstrap.theme.get_stylebox("normal", "AevoriaButton").duplicate()
	resting.border_color = HudPanelTheme.info_color(true)
	resting.border_width_left = 5
	for style_name in ["pressed", "hover_pressed", "disabled"]:
		toggle.add_theme_stylebox_override(style_name, resting)
	for color_name in ["font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(color_name, HudPanelTheme.header_color(true))
	toggle.add_theme_color_override("font_disabled_color", HudPanelTheme.muted_color(true))
	return toggle

func _refresh_toggle_text(index: int) -> void:
	_rest_toggles[index].text = "%s: %s" % [SWARM_NAMES[index], "rest" if _rest_toggles[index].button_pressed else "mine"]

func _make_button(text: String, on_pressed: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.theme_type_variation = "AevoriaButton"
	button.pressed.connect(on_pressed)
	return button

func _refresh() -> void:
	var tour_over = _shift >= TOUR_SHIFTS
	_tour_label.text = "Shift %d of %d -- %.1f of %.0f %s" % [
		mini(_shift + 1, TOUR_SHIFTS), TOUR_SHIFTS, _ore_this_tour, QUOTA, ORE]
	_result_label.text = _last_shift_text
	_result_label.visible = _last_shift_text != ""
	_run_button.visible = not tour_over
	_new_tour_button.visible = tour_over

	for i in _swarms.size():
		var swarm: MinerSwarm = _swarms[i]
		var state = swarm.get_state()
		var must_rest = not swarm.can_work()
		_rest_toggles[i].disabled = must_rest
		_rest_toggles[i].visible = not tour_over
		_rest_toggles[i].set_pressed_no_signal(must_rest)
		_refresh_toggle_text(i)
		var left = swarm.get_rest_remaining()
		var countdown = "" if left == 0 else " %d shift%s to go." % [left, "" if left == 1 else "s"]
		_state_labels[i].text = "%s -- %s%s" % [MinerSwarm.state_name(state), STATE_NOTES[state], countdown]
		_state_labels[i].add_theme_color_override("font_color", state_color(state))
	_backdrop.show_swarms(_swarms)

static func state_color(state: int) -> Color:
	match state:
		MinerSwarm.SWARM_RESTED, MinerSwarm.SWARM_WORKING:
			return HudPanelTheme.good_color(true)
		MinerSwarm.SWARM_CONSOLIDATING:
			return HudPanelTheme.info_color(true)
		MinerSwarm.SWARM_STRAINED:
			return HudPanelTheme.warn_color(true)
		MinerSwarm.SWARM_DRIFTING:
			return HudPanelTheme.high_risk_color(true)
		_:
			return HudPanelTheme.bad_color(true)

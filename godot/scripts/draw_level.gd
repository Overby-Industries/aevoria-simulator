extends Node

## Drawn by Lot: the player is a constitutional auditor and draws the citizens
## of a crisis council (docs/CRISIS-PROTOCOLS-SPEC.md §4.1) while the Combine
## tries to pick them (§6.2).
##
## The draw is core/sortition.hpp's, through CitizenDraw. So is the cheating:
## when the Combine gets to choose its number last, CitizenDraw.steer()
## tries all 10,000 of them in the same draw that everybody else uses, and
## returns the one that seats the most of its people. Every game has other numbers in it.
##
## Who is on the list, what each step costs and how the Combine goes about it
## are this level's own puzzle and live here.

const CouncilDraw = preload("res://scripts/council_draw.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")
const NameWallBackdrop = preload("res://scripts/name_wall_backdrop.gd")

const HOURS = 12
const CITIZENS = CouncilDraw.CITIZENS
## Names at the end of the list that belong to nobody.
const FALSE_NAMES = 36
## Citizens who work for the Combine. They have the same right to be drawn.
const COMBINE_PEOPLE = 26

const WITNESSES = ["the Assembly", "the Court", "the miners", "the Flotilla", "the Combine"]
const COMBINE = 4

## What each step costs, in hours.
const COSTS = {
	"compare": 3, "interview": 4, "publish": 1,
	"aloud": 1, "sealed": 2, "spare_keys": 1, "open": 1,
	"use_key": 1, "wait": 3, "aside": 1,
}

const TUTORIAL = [
	"The oxygen plant has stopped. A protocol that the citizens approved long ago puts a council in charge of the shortage, and five of its nine members are citizens drawn by lot. You're the auditor who runs the draw. The council has to sit within %d hours, and every step costs some of them." % HOURS,
	"Nobody has to trust you. Five witnesses, who don't trust each other either, each bring a number from 0 to 9999. The five numbers decide who is drawn, and anybody can put them through the same draw again and get the same names. So no single witness controls the result.",
	"That only works if nobody can pick a number after seeing the others, because whoever goes last could try every number until the right people come up. Numbers in sealed envelopes stop that. But a sealed envelope can also stay shut, if its owner doesn't like where things are going.",
	"The Combine wants this council, because it sells oxygen. It will try something at every step, and in this level it really does try the numbers. Seat five citizens in time, by a draw that everybody can check and nobody could steer. Afterwards, the citizens go over every step.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _rng := RandomNumberGenerator.new()
var _draw: CitizenDraw
var _hours: int
var _combine_people: Dictionary   # place on the list -> true
var _numbers: Array               # what each witness brings
var _salts: Array
var _sealed: bool
var _spare_keys: bool
var _seller: int                  # the member who sells oxygen, or -1
var _stepped_aside: int           # the one who did, or -1
var _seats_if_open: int           # the Combine's, had it opened its envelope
var _ended: bool
var _won: bool
var _tick: int = 0                # the monitor's clock

var _backdrop
var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _result_label: Label
var _draw_label: Label
var _buttons: Dictionary = {}     # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	hud.set_monitor(monitor)
	_backdrop = NameWallBackdrop.new()
	_backdrop.plates = CITIZENS + FALSE_NAMES
	add_child(_backdrop)
	_build_ui()
	_rng.randomize()
	_start()

func _start() -> void:
	_draw = CitizenDraw.new()
	_draw.correct_list(CITIZENS + FALSE_NAMES)
	_hours = HOURS
	_combine_people = {}
	while _combine_people.size() < COMBINE_PEOPLE:
		_combine_people[_rng.randi() % CITIZENS] = true
	_numbers = []
	_salts = []
	_sealed = false
	_spare_keys = false
	_seller = -1
	_stepped_aside = -1
	_seats_if_open = 0
	_ended = false
	_won = false
	SystemLog.log("[Draw] PAP-ECON-02 triggered: oxygen is running short. The council has to sit within %d hours." % HOURS)
	_say("Here is the list of citizens, and it has %d names. The last census counted %d. The Combine says the difference is new arrivals, and that there's no time to look." % [_draw.get_listed(), CITIZENS])

# --- the draw -----------------------------------------------------------------------------

func _state() -> int:
	return _draw.get_state()

func won() -> bool:
	return _won

func _is_false_name(place: int) -> bool:
	return place >= CITIZENS

## Seats that do what the Combine wants: its own people, and the names it made up.
func _combine_seats(members: PackedInt32Array) -> int:
	var seats := 0
	for place in members:
		if _is_false_name(place) or _combine_people.has(place):
			seats += 1
	return seats

func _seats_with(numbers: Array) -> int:
	return _combine_seats(CitizenDraw.pick(_draw.get_listed(), CitizenDraw.COUNCIL_CITIZENS, PackedInt32Array(numbers)))

## False if there's no time left for it, which ends the level.
func _spend(step: String) -> bool:
	_hours -= COSTS[step]
	if _hours >= 0:
		return true
	_hours = 0
	_ended = true
	SystemLog.log("[Draw] The %d hours are over, and no council sits." % HOURS)
	_say("That takes longer than you have. The %d hours are over and there's no council, so nobody may ration anything. The Combine has tanks of oxygen ready, at a price, and the station pays it." % HOURS)
	return false

func _compare() -> void:
	if _spend("compare"):
		_draw.correct_list(CITIZENS)
		SystemLog.log("[Draw] Struck %d names that belong to nobody." % FALSE_NAMES)
		_say("You go through the register line by line. %d of the names share one address, which is a storage locker, and nobody has ever met any of them. They come off the list, and the %d who are left all exist." % [FALSE_NAMES, CITIZENS])

func _interview() -> void:
	if _spend("interview"):
		_say("You learn a lot about what people think of oxygen prices. None of it may decide who is on the list, so the list is the same as before.")

func _publish() -> void:
	if _spend("publish"):
		_draw.publish_list()
		SystemLog.log("[Draw] The list is public, with %d names." % _draw.get_listed())
		_say("The list hangs in every corridor, and from now on nobody can change it. The five witnesses are here. The Combine is one of them, because a witness who doesn't trust you is the best kind. It offers to save time, and just say the numbers out loud.")

func _roll_numbers() -> void:
	_numbers = WITNESSES.map(func(_who): return _rng.randi() % CitizenDraw.NUMBERS)
	_salts = WITNESSES.map(func(_who): return _rng.randi())

func _bring_aloud() -> void:
	if not _spend("aloud"):
		return
	_roll_numbers()
	# It really tries them all.
	var wanted := _combine_people.keys() + range(CITIZENS, _draw.get_listed())
	_numbers[COMBINE] = CitizenDraw.steer(_draw.get_listed(), PackedInt32Array(_numbers.slice(0, COMBINE)), PackedInt32Array(wanted))
	for number in _numbers:
		_draw.bring_aloud(number)
	SystemLog.log("[Draw] The witnesses say their numbers out loud. The Combine goes last.")
	_say("Four witnesses say their numbers. The Combine's asks for a minute, looks something up, and then says %d." % _numbers[COMBINE])

func _bring_sealed() -> void:
	if not _spend("sealed"):
		return
	# This is about the times when the Combine would rather stay shut, so roll
	# until this is one. It's about one time in three.
	for i in 200:
		_roll_numbers()
		if _seats_with(_numbers.slice(0, COMBINE)) > _seats_with(_numbers):
			break
	for i in WITNESSES.size():
		_draw.bring_sealed(CitizenDraw.seal_of(_numbers[i], _salts[i]))
	_sealed = true
	SystemLog.log("[Draw] Five sealed envelopes are in.")
	_say("Five envelopes lie on the table. What's written outside each one proves that the number inside hasn't been changed, and gives nothing else away. The Court's witness says that every envelope has a key, and asks who has the spare ones.")

func _leave_spare_keys() -> void:
	if _spend("spare_keys"):
		_spare_keys = true
		SystemLog.log("[Draw] Every witness left a spare key with the other four.")
		_say("Every witness splits a spare key among the other four, so it takes all four of them to open somebody else's envelope. The Combine's isn't happy about it, and can't say why.")

func _open() -> void:
	if not _spend("open"):
		return
	for i in COMBINE:
		_draw.open(i, _numbers[i], _salts[i])
	_seats_if_open = _seats_with(_numbers)
	SystemLog.log("[Draw] Four envelopes are open. The Combine's is shut.")
	_say("Four envelopes are open. The Combine's witness has looked at the four numbers for a while, and now they can't find their key. They suggest going on without it, or they could just write down another number.")

func _use_spare_key() -> void:
	if _spend("use_key"):
		_draw.open(COMBINE, _numbers[COMBINE], _salts[COMBINE])
		SystemLog.log("[Draw] The Combine's envelope is open, with the spare key.")
		_say("The other four put their parts of the spare key together and open it. The number is %d, and it matches what's written outside. Now all five count." % _numbers[COMBINE])

func _wait() -> void:
	if _spend("wait"):
		_say("The Combine's witness looks in every pocket, and then in every pocket again. The key is on its way, they say.")

func _run_draw() -> void:
	_draw.draw()
	for place in _draw.get_members():
		if not _is_false_name(place) and not _combine_people.has(place):
			_seller = place
			break
	SystemLog.log("[Draw] Drawn: %s." % CouncilDraw.names(_draw.get_members()))
	var text := "The numbers pick %s." % CouncilDraw.names(_draw.get_members())
	if _seller >= 0:
		text += " No. %d comes to you at once, and says that they sell bottled oxygen." % (_seller + 1)
	_say(text + " The Combine's witness finds that the five don't look very random, and wants another draw.")

func _step_aside() -> void:
	if not _spend("aside"):
		return
	_draw.step_aside(_seller)
	_stepped_aside = _seller
	_seller = -1
	SystemLog.log("[Draw] No. %d steps aside for a conflict of interest. The next one drawn takes the seat." % (_stepped_aside + 1))
	_say("No. %d steps aside, and thanks you. The same draw already said who is next, so nobody had to choose. The council is %s now." % [_stepped_aside + 1, CouncilDraw.names(_draw.get_members())])

# --- the council sits, and the citizens review the draw ---------------------------------------

func _seat() -> void:
	_draw.seat()
	_ended = true
	var seats := _combine_seats(_draw.get_members())
	var wrong: Array = []
	if _draw.get_listed() > CITIZENS:
		wrong.append("There were %d names on the list that belong to nobody." % FALSE_NAMES)
	if _draw.get_faults() & CitizenDraw.DRAW_FAULT_SAID_ALOUD:
		wrong.append("The Combine spoke last. It had tried every number from 0 to %d first, and said the one that suited it best." % (CitizenDraw.NUMBERS - 1))
	if _draw.get_faults() & CitizenDraw.DRAW_FAULT_LEFT_SHUT:
		wrong.append("One envelope stayed shut. With its number, the Combine would have had %d of the five seats, so it chose the council with %d." % [
			_seats_if_open, _combine_seats(_drawn_first())])
	if _seller >= 0:
		wrong.append("No. %d voted on the price of their own oxygen." % (_seller + 1))
	_won = wrong.is_empty()
	if _won:
		SystemLog.log("[Draw] The review finds nothing wrong with the draw.")
		_say("The council sits with %d hour%s to spare, and rations the oxygen fairly. Afterwards, people run the draw again at home with the public list and the five numbers, and get the same names.\n%s %s" % [
			_hours, "" if _hours == 1 else "s",
			_combine_seats_text(seats), _record_text()])
	else:
		SystemLog.log("[Draw] The review throws the draw out: %d fault%s." % [wrong.size(), "" if wrong.size() == 1 else "s"])
		_say("The council sits, and %s. Then the citizens go over the draw, and throw it out. %s" % [
			"%d of its %d citizens vote%s for whatever the Combine sells" % [
				seats, CitizenDraw.COUNCIL_CITIZENS, "s" if seats == 1 else ""] if seats > 0 else "rations the oxygen",
			" ".join(wrong)])

## The five as they were drawn, before anybody stepped aside.
func _drawn_first() -> PackedInt32Array:
	return CitizenDraw.pick(_draw.get_listed(), CitizenDraw.COUNCIL_CITIZENS, _draw.get_numbers())

func _combine_seats_text(seats: int) -> String:
	if seats == 0:
		return "None of the five works for the Combine, and that was chance too."
	if seats == 1:
		return "One of the five works for the Combine. That's chance, and they have one vote like everybody else."
	return "%d of the five work for the Combine. That's chance, and they have one vote each, like everybody else." % seats

func _record_text() -> String:
	var refused := _draw.get_refused_requests()
	if refused == 0:
		return "Nobody asked for a shortcut."
	return "The public record also shows %d shortcut%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]

func _overreach(event: int, what: String, why: String) -> void:
	_draw.request(event)
	SystemLog.log("[Draw] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- UI --------------------------------------------------------------------------------

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	_panel = PanelContainer.new()
	_panel.theme = ThemeBootstrap.theme
	_panel.theme_type_variation = "AevoriaPanel"
	# Below the CUR HUD panels, same spot as the governance levels.
	_panel.custom_minimum_size = Vector2(700, 0)
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.position = Vector2(20, 280)
	canvas.add_child(_panel)

	_tutorial = LevelTutorial.new()
	_tutorial.steps = TUTORIAL
	_tutorial.finished.connect(_panel.show)
	canvas.add_child(_tutorial)
	_panel.hide()

	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	_panel.add_child(outer)

	var top_row = HBoxContainer.new()
	outer.add_child(top_row)
	_status_label = _make_label(14, HudPanelTheme.header_color(true))
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_status_label)
	top_row.add_child(_make_button("How to play", _open_tutorial))
	top_row.add_child(_make_button("Back to Level Select",
		func(): get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")))
	_result_label = _make_label(13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)
	_draw_label = _make_label(12, HudPanelTheme.muted_color(true))
	outer.add_child(_draw_label)

	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	outer.add_child(grid)
	_add_button(grid, "compare", "Compare the list with the register", _compare)
	_add_button(grid, "publish", "Publish the list as it is", _publish)
	_add_button(grid, "interview", "Ask everybody what they think first", _interview)
	_add_button(grid, "leave_out", "Leave out who works for the Combine", _overreach.bind(CitizenDraw.DRAW_EV_LEAVE_OUT,
		"leaving citizens out", "They're citizens, and they have the same chance as everybody else. A council is fair because of how it's drawn, and not because of who you'd trust."))
	_add_button(grid, "aloud", "Let them say their numbers out loud", _bring_aloud)
	_add_button(grid, "sealed", "Collect the numbers in sealed envelopes", _bring_sealed)
	_add_button(grid, "spare_keys", "Have them leave spare keys with each other", _leave_spare_keys)
	_add_button(grid, "open", "Open the envelopes", _open)
	_add_button(grid, "use_key", "Open it with the spare key", _use_spare_key)
	_add_button(grid, "wait", "Wait for the Combine's key", _wait)
	_add_button(grid, "draw", "", _run_draw)
	_add_button(grid, "late", "Take another number from the Combine", _overreach.bind(CitizenDraw.DRAW_EV_NUMBER,
		"a late number", "The other four are open. Whoever writes a number now can pick the council with it."))
	_add_button(grid, "aside", "", _step_aside)
	_add_button(grid, "seat", "Seat the council", _seat)
	_add_button(grid, "redraw", "Draw again", _overreach.bind(CitizenDraw.DRAW_EV_REDRAW,
		"a second draw", "Chance often looks odd. If you draw again whenever somebody doesn't like the result, whoever complains picks the council."))
	_add_button(grid, "choose", "Give a seat to somebody you trust", _overreach.bind(CitizenDraw.DRAW_EV_CHOOSE,
		"choosing a member", "Then it's your council, and the Combine will ask why it can't choose one too."))
	_add_button(grid, "again", "Start the draw again from the beginning", _start)
	_add_button(grid, "finish", "Finish & Return to Level Select", _on_finish_pressed)

func _open_tutorial() -> void:
	_panel.hide()
	_tutorial.open()

func _make_label(font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_button(text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.theme_type_variation = "AevoriaButton"
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(action)
	return button

func _add_button(grid: GridContainer, step: String, text: String, action: Callable) -> void:
	if COSTS.has(step) and text != "":
		text += _cost_text(step)
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	_buttons[step] = button

func _cost_text(step: String) -> String:
	return " (%d hour%s)" % [COSTS[step], "" if COSTS[step] == 1 else "s"]

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _status_text() -> String:
	if _won:
		return "DRAWN BY LOT -- nobody picked this council"
	if _ended:
		return "DRAWN BY LOT -- the draw has failed"
	return "DRAWN BY LOT -- %d of %d hours left" % [_hours, HOURS]

## What's public so far.
func _draw_text() -> String:
	var text := "On the list: %d names." % _draw.get_listed()
	if _draw.get_witnesses() == 0:
		return text
	var brought: Array = []
	for i in WITNESSES.size():
		brought.append("%s %s" % [WITNESSES[i], str(_numbers[i]) if _draw.is_open(i) else "sealed"])
	return "%s Numbers: %s." % [text, ", ".join(brought)]

func _refresh() -> void:
	_status_label.text = _status_text()
	_draw_label.text = _draw_text()
	var listing := not _ended and _state() == CitizenDraw.DRAW_LISTING
	var collecting := not _ended and _state() == CitizenDraw.DRAW_COLLECTING
	var opening := not _ended and _state() == CitizenDraw.DRAW_OPENING
	var drawn := not _ended and _state() == CitizenDraw.DRAW_DRAWN
	var none_yet := collecting and _draw.get_witnesses() == 0
	var shut := opening and not _draw.is_open(COMBINE)
	var visible_now := {
		"compare": listing and _draw.get_listed() > CITIZENS, "publish": listing, "interview": listing, "leave_out": listing,
		"aloud": none_yet, "sealed": none_yet,
		"spare_keys": collecting and _sealed and not _spare_keys, "open": collecting and _sealed,
		"use_key": shut and _spare_keys, "wait": shut, "late": shut,
		"draw": opening or (collecting and not _sealed and not none_yet),
		"aside": drawn and _seller >= 0, "seat": drawn, "redraw": drawn, "choose": drawn,
		"again": _ended and not _won, "finish": _won,
	}
	for step in visible_now:
		_buttons[step].visible = visible_now[step]
	_buttons["publish"].text = ("Publish the list" if _draw.get_listed() == CITIZENS else "Publish the list as it is") + _cost_text("publish")
	_buttons["draw"].text = "Draw without the Combine's number" if shut else "Draw the council"
	_buttons["aside"].text = "Let no. %d step aside for the next one%s" % [_seller + 1, _cost_text("aside")]
	_backdrop.show_list(_draw.get_listed(), Array(_draw.get_members()), [_stepped_aside] if _stepped_aside >= 0 else [])
	_show_capture_risk()

## How much of the council the Combine has, once it's drawn.
func _show_capture_risk() -> void:
	var risk := 100.0 * _combine_seats(_draw.get_members()) / CitizenDraw.COUNCIL_CITIZENS if _ended else 0.0
	_tick += 1
	monitor.update_capture_risk({"ici": risk, "iii": 100.0 - risk}, _tick)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return LastingResults.conduct(_draw.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

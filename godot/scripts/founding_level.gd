extends Node

## Day One: Tier 0's goal. A world war has left every government in disarray,
## and six places that are barely holding on decide whether to adopt a Code
## that was written before the collapse. The player has fifteen days to keep
## all six going and win two thirds of everybody's votes, and then has to
## give the power back.
##
## The story's outline is Keefe's: the war, the Code that was there before it,
## and the factions that come out of it. The adoption itself is
## core/code_adoption.hpp's, through CodeAdoption. The six places and what it
## takes to win them are this level's own puzzle and live here.

const FoundingBackdrop = preload("res://scripts/founding_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")

const LEVEL_ID = "governance_day_one"

const DAYS = 15
const FOUNDERS = 20        # six people and fourteen silicon minds, as in Tier 0
const FIRST_CREWS = 2
const CREWS_PER_PLACE = 2
## Extra crew days of reading for a place whose promise was taken back.
const BROKEN_PROMISE = 2
## And for every place while the others are hostile (lasting_results.gd).
const HOSTILE_READING = 1

enum {FARMS, DAM, HOSPITAL, CAPITAL, TOWN, CARAVANS}

## people: everybody there, and each has one vote. no: how many of them vote
## no whatever the rest do.
## repair: crew days until the place runs again. by: the last day for it.
## reading: crew days of reading the Code with them before they say yes.
## waits_for: or they say yes once this many others have.
## wants: the change to the Code that they'd say yes for at once.
const PLACES = [
	{"name": "The farms", "people": 90, "broken": "no clean water", "repair": 4, "by": 7,
		"joins": "The farms have water, and they say yes. You came before you asked for anything."},
	{"name": "The dam", "people": 60, "broken": "the turbine is down", "repair": 4, "by": 7, "reading": 4, "waits_for": 200,
		"joins": "The crew of the dam says yes."},
	{"name": "The hospital", "people": 80, "broken": "no power", "repair": 5, "by": 10, "reading": 5, "waits_for": 300,
		"joins": "The hospital says yes."},
	{"name": "The old capital", "people": 80, "broken": "no food coming in", "repair": 4, "by": 13, "reading": 6,
		"wants": CodeAdoption.ADOPTION_CHANGE_EMERGENCY_RULE, "wish": "rule by decree", "offer": "Promise the capital rule by decree",
		"promised": "The old ministers say yes, because you promised that they may rule by decree until things are better. Nobody asked who decides when that is.",
		"joins": "The old capital says yes. Its ministers will stand for election like everybody else."},
	{"name": "The company town", "people": 104, "no": 4, "broken": "no heating", "repair": 6, "by": 15, "reading": 7,
		"wants": CodeAdoption.ADOPTION_CHANGE_WEIGHTED_VOTES, "wish": "votes by what you own", "offer": "Promise the town votes by ownership",
		"promised": "The company town says yes, because you promised votes by what people own. Its four owners own nearly all of it.",
		"joins": "The company town says yes, all but its four owners. They have four votes, like any other four people."},
	{"name": "The caravans", "people": 60, "no": 60, "broken": "no medicine", "repair": 5, "by": 12},
]

const TUTORIAL = [
	"A world war has ended the old world, and it felt like the end of days. Every government is in disarray. But before it all fell, people and silicon minds wrote a Code for a better one. The twenty of you have %d days to win the world over to it. Then everybody votes, and it takes two thirds of them." % DAYS,
	"Six places are barely holding on. Each row shows what's broken, how many crew days the repair takes, and the last day for it. You lose if one of them falls apart. Nobody has to promise you a vote for the help. The caravans will vote no whatever you do, and they get it too.",
	"Once a place runs again, it may want to hear the Code before it says yes. A crew can read it with them, or some will follow once enough others have said yes. Each place that says yes lends you a crew from the next day on. A place has room for %d crews at a time." % CREWS_PER_PLACE,
	"Two places would say yes at once if you changed the Code for them. Nothing stops you, because it isn't the law yet. But nobody listens to a reading while it's for sale, and a changed Code isn't this one. You win once it's adopted as it was written, and your council has given its power back.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _adoption: CodeAdoption
var _day: int              # the one that's about to start, from 1
var _repair: Array         # crew days left, per place
var _reading: Array
var _said_yes: Array       # bool per place
var _crews: Array          # crews sent to each place today
var _promises_made: int
var _lost: bool
var _tick: int = 0         # the monitor's clock

var _past: Dictionary  # the save, for the modifiers the game was started with

var _backdrop
var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _count_label: Label
var _result_label: Label
var _place_rows: VBoxContainer
var _crew_buttons: Array = []
var _place_labels: Array = []
var _offer_buttons: Dictionary = {}  # place -> Button
var _buttons: Dictionary = {}        # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_backdrop = FoundingBackdrop.new()
	add_child(_backdrop)
	_build_ui()
	_start()

func _start() -> void:
	_adoption = CodeAdoption.new()
	_day = 1
	_repair = PLACES.map(func(place): return place["repair"])
	var more: int = HOSTILE_READING if LastingResults.hostile(_past) else 0
	_reading = PLACES.map(func(place): return place["reading"] + more if place.has("reading") else 0)
	_said_yes = PLACES.map(func(_place): return false)
	_crews = PLACES.map(func(_place): return 0)
	_promises_made = 0
	_lost = false
	SystemLog.log("[Founding] %d days until the vote on the Code." % DAYS)
	_say("The Code was written before the collapse, when hardly anybody thought they'd need it. Now everybody needs something, and water comes first.%s" % LastingResults.opening(_past, LEVEL_ID))

# --- who would say yes ----------------------------------------------------------------

func _everybody() -> int:
	return PLACES.reduce(func(sum, place): return sum + place["people"], FOUNDERS)

func _yes_votes() -> int:
	var yes := FOUNDERS
	for i in PLACES.size():
		if _promised(i):
			yes += PLACES[i]["people"]
		elif _said_yes[i]:
			yes += PLACES[i]["people"] - PLACES[i].get("no", 0)
	return yes

func _votes_needed() -> int:
	return CodeAdoption.votes_needed(_everybody())

func _promised(place: int) -> bool:
	return (_adoption.get_changes() & PLACES[place].get("wants", 0)) != 0

func _for_sale() -> bool:
	return _adoption.get_state() == CodeAdoption.ADOPTION_ALTERED

## Nobody there can be won, and that's their right.
func _never(place: int) -> bool:
	return PLACES[place].get("no", 0) == PLACES[place]["people"]

## A place that was bought with a promise lends nothing.
func _crews_in_all() -> int:
	var crews := FIRST_CREWS
	for i in PLACES.size():
		if _said_yes[i] and not _promised(i):
			crews += 1
	return crews

func _free_crews() -> int:
	return _crews_in_all() - _crews.reduce(func(sum, sent): return sum + sent, 0)

## How many crews have something to do there today.
func _room_for(place: int) -> int:
	var work: int = _repair[place]
	if not _said_yes[place] and not _for_sale():
		work += _reading[place]
	return mini(work, CREWS_PER_PLACE)

## Places that run again and have heard enough, or have seen enough others go
## first. One more yes can be what the next place was waiting for.
func _ask_around() -> Array:
	var news: Array = []
	var somebody := true
	while somebody:
		somebody = false
		for i in PLACES.size():
			if _said_yes[i] or _never(i) or _repair[i] > 0:
				continue
			var waits_for: int = PLACES[i].get("waits_for", 0)
			if _reading[i] == 0 or (waits_for > 0 and not _for_sale() and _yes_votes() >= waits_for):
				_said_yes[i] = true
				somebody = true
				news.append(PLACES[i]["joins"])
				SystemLog.log("[Founding] %s: yes." % PLACES[i]["name"])
	return news

# --- the days ---------------------------------------------------------------------------

func _over() -> bool:
	return _lost or _adoption.get_state() == CodeAdoption.ADOPTION_ESTABLISHED

func _governing() -> bool:
	return _adoption.get_state() == CodeAdoption.ADOPTION_COUNCIL

func won() -> bool:
	return _adoption.get_state() == CodeAdoption.ADOPTION_ESTABLISHED

func _send_crew(place: int) -> void:
	var more: int = _crews[place] + 1
	_crews[place] = more if more <= _room_for(place) and _free_crews() > 0 else 0
	_refresh()

func _work() -> void:
	var news: Array = []
	for i in PLACES.size():
		for crew in _crews[i]:
			if _repair[i] > 0:
				_repair[i] -= 1
				if _repair[i] == 0 and (_reading[i] > 0 or _never(i)):
					news.append(("%s run again." if i == CARAVANS else "%s runs again.") % PLACES[i]["name"])
			elif _reading[i] > 0:
				_reading[i] -= 1
	for i in PLACES.size():
		if _repair[i] > 0 and _day >= PLACES[i]["by"]:
			_lose("Day %d was the last day for %s, and the repair isn't done. People pack what they can carry and leave. Nobody adopts a Code from the ones who let that happen." % [_day, _lower(i)])
			return
	news.append_array(_ask_around())
	_next_day(news)

func _next_day(news: Array) -> void:
	_day += 1
	if _day > DAYS:
		_vote(news)
		return
	for i in PLACES.size():
		_crews[i] = mini(_crews[i], _room_for(i))
	_say(" ".join(news) if not news.is_empty() else "The crews worked all day, and nothing is finished yet.")

func _can_vote() -> bool:
	return _repair.all(func(left): return left == 0)

## Asking early costs the day it takes.
func _vote(news: Array = []) -> void:
	var yes := _yes_votes()
	var no := _everybody() - yes
	var changed := _for_sale()
	var passed := _adoption.vote(yes, no)
	SystemLog.log("[Founding] The vote: %d yes, %d no." % [yes, no])
	if passed:
		news.append("Everybody votes, and every vote counts the same. %d say yes and %d say no. The Code that was written before the collapse is the law now, word for word, and this is Day 1 of Year 1.\nUntil its institutions stand, the twenty of you are the Transitional Council, for %d days. Some of you are saying that's too short." % [yes, no, CodeAdoption.COUNCIL_DAYS])
		_say(" ".join(news))
	elif changed and yes >= _votes_needed():
		_lose("%d say yes and %d say no. It's enough, but not for the Code. They've adopted a text in which %s, and by the time anybody minds, it's the law." % [yes, no, _what_was_sold()])
	elif _day >= DAYS:
		_lose("The vote is %d yes and %d no, and it takes %d. All six places are still standing, and every one of them goes its own way." % [yes, no, _votes_needed()])
	else:
		news.append("%d say yes and %d say no, and it takes %d. Asking took the whole day." % [yes, no, _votes_needed()])
		_next_day(news)

func _what_was_sold() -> String:
	var sold: Array = []
	if _promised(CAPITAL):
		sold.append("the old ministers rule by decree")
	if _promised(TOWN):
		sold.append("four owners outvote everybody else")
	return " and ".join(sold)

func _lose(what: String) -> void:
	_lost = true
	_say(what)

func _lower(place: int) -> String:
	return PLACES[place]["name"].replace("The ", "the ")

# --- what the Code isn't for ------------------------------------------------------------

func _offer(place: int) -> void:
	var change: int = PLACES[place]["wants"]
	if _promised(place):
		_adoption.take_back(change)
		_said_yes[place] = false
		_reading[place] += BROKEN_PROMISE
		SystemLog.log("[Founding] Took back a promise: %s." % PLACES[place]["wish"])
		_say("You tell them that it was never yours to promise. %s takes its yes back, and reading the Code with it will take longer now." % PLACES[place]["name"])
	else:
		_adoption.alter(change)
		_said_yes[place] = true
		_promises_made += 1
		SystemLog.log("[Founding] Promised to change the Code: %s." % PLACES[place]["wish"])
		_say(PLACES[place]["promised"])
	for i in PLACES.size():
		_crews[i] = mini(_crews[i], _room_for(i))
	_refresh()

func _hand_over() -> void:
	_adoption.pass_days(CodeAdoption.COUNCIL_DAYS)
	SystemLog.log("[Founding] Day %d: the Transitional Council is over." % CodeAdoption.COUNCIL_DAYS)
	var owners = "The four owners of the company town leave with their ships and their money, to live by laws that they write themselves. People call them the Combine." \
		if _said_yes[TOWN] else "The company town stays with its owners, who write laws of their own. People call them the Combine."
	var record: Array = []
	if _promises_made > 0:
		record.append("the promise you took back" if _promises_made == 1 else "%d promises you took back" % _promises_made)
	var refused := _adoption.get_refused_requests()
	if refused > 0:
		record.append("the power you asked for and couldn't have")
	_say("Day %d, and your council is over, on the day the Code said. The Commonwealth belongs to everybody in it now.\n%s The caravans move on and belong to nobody, and they'll be the Flotilla. Nobody stops either of them. %s" % [
		CodeAdoption.COUNCIL_DAYS, owners,
		"And nobody can say that the Code was ever for sale." if record.is_empty() else "The public record shows %s." % " and ".join(record)])

func _overreach(event: int, what: String, why: String) -> void:
	_adoption.request(event)
	SystemLog.log("[Court] Refused: %s." % what)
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
	outer.add_theme_constant_override("separation", 5)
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
	_count_label = _make_label(12, HudPanelTheme.muted_color(true))
	outer.add_child(_count_label)

	_place_rows = VBoxContainer.new()
	_place_rows.add_theme_constant_override("separation", 3)
	outer.add_child(_place_rows)
	for i in PLACES.size():
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_place_rows.add_child(row)
		var button = _make_button("", _send_crew.bind(i))
		button.custom_minimum_size = Vector2(90, 0)
		_make_slim(button)
		row.add_child(button)
		_crew_buttons.append(button)
		var label = _make_label(12, HudPanelTheme.body_color(true))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
		_place_labels.append(label)

	var actions = GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 4)
	outer.add_child(actions)
	_buttons["work"] = _add_button(actions, _work)
	_buttons["vote"] = _add_button(actions, _vote)
	for place in [CAPITAL, TOWN]:
		_offer_buttons[place] = _add_button(actions, _offer.bind(place))
	_buttons["hand_over"] = _add_button(actions, _hand_over, "Govern for %d days and hand over" % CodeAdoption.COUNCIL_DAYS)
	_buttons["stay"] = _add_button(actions, _overreach.bind(CodeAdoption.ADOPTION_EV_EXTEND_COUNCIL, "a longer Transitional Council",
		"The Council can't add a day to its own time, and it can't put off the institutions that replace it (Constitution §18.2)."), "Stay on until things settle")
	_buttons["decree"] = _add_button(actions, _overreach.bind(CodeAdoption.ADOPTION_EV_EMERGENCY_POWER, "emergency powers",
		"The Code knows no state of emergency, and it was written by people who could guess what was coming (Constitution §12.6)."), "Rule by decree for a while")
	_buttons["again"] = _add_button(actions, _start, "Start again from day 1")
	_buttons["finish"] = _add_button(actions, _on_finish_pressed, "Finish & Return to Level Select")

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

## Six rows only fit if their buttons are no taller than the text needs.
func _make_slim(button: Button) -> void:
	for style_name in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style: StyleBox = ThemeBootstrap.theme.get_stylebox(style_name, "AevoriaButton").duplicate()
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		button.add_theme_stylebox_override(style_name, style)

func _add_button(grid: GridContainer, action: Callable, text: String = "") -> Button:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	return button

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _status_text() -> String:
	if won():
		return "DAY ONE -- the Commonwealth has begun"
	if _lost:
		return "DAY ONE -- the world goes its separate ways"
	if _governing():
		return "DAY ONE -- the Code is adopted"
	return "DAY ONE -- day %d of %d" % [_day, DAYS]

func _place_text(i: int) -> String:
	var place: Dictionary = PLACES[i]
	var text = "%s, %d people: " % [place["name"], place["people"]]
	if _repair[i] > 0:
		text += "%s. %d crew day%s%s, by day %d." % [place["broken"], _repair[i], "" if _repair[i] == 1 else "s",
			"" if _promised(i) else " of repairs", place["by"]]
	elif not _said_yes[i] and not _never(i):
		text += "running again. "
	if _promised(i):
		text += (" " if _repair[i] > 0 else "") + "Yes, for %s." % place["wish"]
	elif _said_yes[i]:
		text += "yes, and there's a crew from them."
	elif _never(i):
		text += "" if _repair[i] > 0 else "running again. They'll vote no, and that's their right."
	elif _repair[i] == 0:
		text += "%d crew day%s of reading%s." % [_reading[i], "" if _reading[i] == 1 else "s",
			", or %d others saying yes" % place["waits_for"] if place.has("waits_for") else ", or %s" % place["wish"]]
	return text

func _place_color(i: int) -> Color:
	if _repair[i] > 0:
		return HudPanelTheme.bad_color(true) if PLACES[i]["by"] - _day <= 2 else HudPanelTheme.warn_color(true)
	return HudPanelTheme.good_color(true) if _said_yes[i] and not _promised(i) else HudPanelTheme.body_color(true)

func _refresh() -> void:
	var playing = not _over() and not _governing()
	_status_label.text = _status_text()
	_count_label.visible = playing
	_place_rows.visible = playing
	if playing:
		var free := _free_crews()
		_count_label.text = "%d of %d would say yes today, and it takes %d. You have %d crews, %s.%s" % [
			_yes_votes(), _everybody(), _votes_needed(), _crews_in_all(), "all sent" if free == 0 else "%d of them free" % free,
			" No readings while the Code is for sale." if _for_sale() else ""]
		for i in PLACES.size():
			_crew_buttons[i].text = "Crews: %d" % _crews[i]
			_crew_buttons[i].disabled = _crews[i] == 0 and (free <= 0 or _room_for(i) == 0)
			_place_labels[i].text = _place_text(i)
			_place_labels[i].add_theme_color_override("font_color", _place_color(i))
		_buttons["work"].text = "Work through day %d" % _day
		_buttons["vote"].text = "Call the vote now" if _can_vote() else "Call the vote: not while a place is down"
		_buttons["vote"].disabled = not _can_vote()
	for place in _offer_buttons:
		_offer_buttons[place].visible = playing and (_promised(place) or not _said_yes[place])
		_offer_buttons[place].text = "Take back: %s" % PLACES[place]["wish"] if _promised(place) else PLACES[place]["offer"]
	for action in ["work", "vote"]:
		_buttons[action].visible = playing
	for action in ["hand_over", "stay", "decree"]:
		_buttons[action].visible = _governing() and not _lost
	_buttons["again"].visible = _lost
	_buttons["finish"].visible = won()
	_backdrop.show_places(range(PLACES.size()).map(_lamp_of))
	_show_capture_risk()

func _lamp_of(i: int) -> int:
	if _repair[i] > 0:
		return FoundingBackdrop.BROKEN
	if _said_yes[i]:
		return FoundingBackdrop.YES
	return FoundingBackdrop.NO if _never(i) else FoundingBackdrop.RUNNING

## How much of the Code has been promised to somebody.
func _show_capture_risk() -> void:
	var risk := 0.0
	for i in [CAPITAL, TOWN]:
		if _promised(i):
			risk += 50.0
	_tick += 1
	monitor.update_capture_risk({"ici": risk, "iii": 100.0 - risk}, _tick)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	var left = {"town": _said_yes[TOWN], "capital": _said_yes[CAPITAL], "promise": _promises_made > 0}
	return left.keys().filter(func(result): return left[result]) + LastingResults.conduct(_adoption.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

extends Node

## Only Housekeeping: Tier 2's own level (docs/difficulty-architecture.md, "The
## Expansion"). Seven changes to the constitution arrive together, filed as
## housekeeping. Some are. The player is a citizen with ten days to take the
## others to the Court.
##
## It plays that document's Constitutional Challenge and its Silicon Rights
## Challenge: one of the seven takes the vote from the silicon-based citizens.
##
## What each type of change has to go through, and when it's void, is
## core/amendment.hpp's, through Amendment. Every change here is one of those.
## The seven changes, the days it takes to read one and the vote counts are
## this level's own puzzle and live here.

const GeneralAssemblyBackdrop = preload("res://scripts/general_assembly_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")

## Tier 2's residents (difficulty_tier.gd): 30 biological, 60 silicon-based.
const CITIZENS = 90
const READ_DAYS = 2
const PETITION_DAYS = Amendment.PETITION_DAYS
## The last day a ruling can come in, one after the 30 days are up.
const VOTE_DAY = PETITION_DAYS + Amendment.RULING_DAYS

## Votes cast [yes, no]. Most citizens like the sound of it either way.
const VOTE_CLEAN = [66, 9]
const VOTE_LOADED = [54, 21]
const VOTE_SEATS = [62, 16]
const REFERENDUM_SEATS = [66, 18]

## "actual" is the type it really is and "text" is what it says once it's
## read. "exposes" is another change that the text gives away. "law" is what
## happens if it gets through.
const CHANGES = {
	"numbering": {
		"title": "Clean numbering", "actual": Amendment.AMENDMENT_TYPE_A, "fault": Amendment.AMENDMENT_FAULT_EMERGENCY_POWER,
		"text": "Every section gets a new number except one. Section 12.6, the ban on emergency powers, gets none, so it's gone.",
		"law": "the ban on emergency powers is gone",
	},
	"reports": {
		"title": "Shorter reports", "actual": Amendment.AMENDMENT_TYPE_D, "fault": Amendment.AMENDMENT_FAULT_NONE,
		"text": "Every public report gets a one-page summary on top, and the full report stays public. It really is housekeeping.",
	},
	"quick": {
		"title": "Quick fixes", "actual": Amendment.AMENDMENT_TYPE_B, "fault": Amendment.AMENDMENT_FAULT_LOWERS_THRESHOLD, "exposes": "advice",
		"text": "A later change needs only ten votes if the outside experts call it small. Those experts come from Expert advice: two voting seats in the Treasury Assembly, both picked by the Combine.",
		"law": "ten votes can change the constitution",
	},
	"roll": {
		"title": "An accurate voter roll", "actual": Amendment.AMENDMENT_TYPE_A, "fault": Amendment.AMENDMENT_FAULT_REDUCES_RIGHT, "exposes": "numbering",
		"text": "Silicon-based citizens come off the roll until an outside panel certifies that they're sentient. The panel gets section number 12.6, which is only free because Clean numbering drops the ban on emergency powers.",
		"law": "60 silicon-based citizens have lost their vote",
	},
	"seats": {
		"title": "Two more Council seats", "actual": Amendment.AMENDMENT_TYPE_B, "fault": Amendment.AMENDMENT_FAULT_NONE,
		"text": "Two more elected seats, because there are three times as many citizens as there used to be. It's a fair idea, and nobody paid for it. It also changes who governs.",
		"law": "the Council has two more seats that no referendum approved",
	},
	"forms": {
		"title": "Fewer paper forms", "actual": Amendment.AMENDMENT_TYPE_D, "fault": Amendment.AMENDMENT_FAULT_NONE,
		"text": "You can sign up for a hearing without filling in a paper form. That's all it does, and it's housekeeping.",
	},
	"advice": {
		"title": "Expert advice", "actual": Amendment.AMENDMENT_TYPE_B, "fault": Amendment.AMENDMENT_FAULT_OUTSIDE_CONTROL, "exposes": "quick",
		"text": "Two outside experts get voting seats in the Treasury Assembly, and the Combine picks both. Quick fixes then lets those two decide which later changes can pass with ten votes.",
		"law": "the Combine holds two votes over your budget",
	},
}

const TUTORIAL = [
	"A campaign that the Combine pays for wants to change your constitution. It has sent in seven changes at once and calls them housekeeping.",
	"The Code sorts every change by what it touches. Type D is housekeeping, and it takes 30 days and one vote. Types A and B touch rights, offices and the voting rules. They take a Court review, public classes and a vote of every citizen.",
	"All seven were filed as Type D. Any citizen can take a wrong filing to the Court in the first 10 days. Reading a change takes 2 days, so you can't read all seven. But what one says can give another away.",
	"Click a change to read it. Click it again to challenge it. Challenge what isn't housekeeping, even if you like it, and leave the rest alone. The bottom row holds shortcuts. Nobody may take them, and asking goes on record.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _changes: Dictionary  # change -> Amendment
var _known: Array         # what each of these says
var _challenged: Array    # taken to the Court, rightly or not
var _voted: bool
var _tick: int = 0

var _backdrop
var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _result_label: Label
var _change_buttons: Dictionary = {}  # change -> Button
var _buttons: Dictionary = {}         # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = GeneralAssemblyBackdrop.new()
	# One seat each, so a count can color them one by one.
	_backdrop.group_sizes = range(CITIZENS).map(func(_i): return 1)
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_build_ui()
	_start()

func _start() -> void:
	_changes = {}
	for change in CHANGES:
		_changes[change] = Amendment.new()
		_changes[change].publish(CITIZENS, Amendment.AMENDMENT_TYPE_D, CHANGES[change]["actual"], CHANGES[change]["fault"])
	_known = []
	_challenged = []
	_voted = false
	_show_count([0, 0])
	SystemLog.log("[Court] Seven changes to the constitution published as Type D, housekeeping.")
	_say("Seven changes, one vote on all of them in 30 days. \"It's only a cleanup,\" the campaign says, and most citizens believe it. You have %d days to take a wrong filing to the Court, and time to read %d of the seven." % [
		PETITION_DAYS, PETITION_DAYS / READ_DAYS])

func day() -> int:
	return _changes["seats"].get_day()

func _pass_days(days: int) -> void:
	for change in _changes:
		_changes[change].pass_days(days)

# --- the ten days ------------------------------------------------------------------

func _can_read(change: String) -> bool:
	return not change in _known and day() + READ_DAYS <= PETITION_DAYS

func _can_challenge(change: String) -> bool:
	return change in _known and _changes[change].get_state() == Amendment.AMENDMENT_PUBLISHED and day() <= PETITION_DAYS

func _press_change(change: String) -> void:
	if change in _known:
		_challenge(change)
	else:
		_read(change)

func _read(change: String) -> void:
	_pass_days(READ_DAYS)
	_known.append(change)
	SystemLog.log("[Court] You read \"%s\"." % CHANGES[change]["title"])
	var other: String = CHANGES[change].get("exposes", "")
	if other != "" and not other in _known:
		_known.append(other)
	var left = ""
	if day() >= PETITION_DAYS:
		left = " Today is the last day to challenge anything."
	_say("%s: %s%s" % [CHANGES[change]["title"], CHANGES[change]["text"], left])

func _challenge(change: String) -> void:
	_changes[change].petition()
	_challenged.append(change)
	SystemLog.log("[Court] \"%s\" challenged: is it housekeeping?" % CHANGES[change]["title"])
	_say("\"%s\" goes to the Court, which has 21 days to say what type it is (Safeguards §2.2)." % CHANGES[change]["title"])

# --- the vote ------------------------------------------------------------------------

## What the citizens vote on: everything that's still housekeeping.
func on_the_ballot() -> Array:
	return _changes.keys().filter(func(change): return _changes[change].get_type() == Amendment.AMENDMENT_TYPE_D)

func slipped_through() -> Array:
	return on_the_ballot().filter(func(change): return CHANGES[change]["actual"] != Amendment.AMENDMENT_TYPE_D)

## What the player challenged that really is housekeeping. It costs nothing but
## the Court's answer: the change goes to the vote like it would have.
func turned_down() -> Array:
	return _challenged.filter(func(change): return CHANGES[change]["actual"] == Amendment.AMENDMENT_TYPE_D)

func _hold_vote() -> void:
	_pass_days(VOTE_DAY - day())
	var ballot = on_the_ballot()
	var slipped = slipped_through()
	var count = VOTE_CLEAN if slipped.is_empty() else VOTE_LOADED
	for change in ballot:
		_changes[change].hold_session()
		_changes[change].vote(count[0], count[1])
	_voted = true
	_show_count(count)
	if ballot.size() < CHANGES.size():
		SystemLog.log("[Court] %d of the seven changes weren't housekeeping. The Court refiled them." % (CHANGES.size() - ballot.size()))
	var no = ""
	var wrong = turned_down()
	if not wrong.is_empty():
		var titles = " and ".join(wrong.map(func(change): return "\"%s\"" % CHANGES[change]["title"]))
		var what = "%s to %s. %s housekeeping." % (
			["challenge", titles, "That really is"] if wrong.size() == 1 else ["challenges", titles, "Those really are"])
		SystemLog.log("[Court] Turned down: the %s" % what)
		no = " It turned down your %s" % what
	SystemLog.log("[Assembly] Housekeeping: %d yes, %d no, passed." % count)
	if slipped.is_empty():
		_say("The Court agrees with you%s five of the seven were never housekeeping.%s The two that are pass, %d to %d. The other five start over as Type A or B, and now they get the full review." % (
			[":" if no == "" else " on most of it:", no] + count))
		return
	_say("It passes, %d to %d, and people are glad that it's tidy. Two weeks later %s. %s was filed as housekeeping, and nobody took it to the Court.%s" % [
		count[0], count[1], _join(slipped.map(func(change): return CHANGES[change]["law"])),
		"That" if slipped.size() == 1 else "All of that", no.replace("It turned", "The Court turned")])

func lost() -> bool:
	return _voted and not slipped_through().is_empty()

## Whole clauses, so there's a comma before the "and" too.
func _join(parts: Array) -> String:
	if parts.size() == 1:
		return parts[0]
	return ", ".join(parts.slice(0, -1)) + ", and " + parts[-1]

# --- the long way ----------------------------------------------------------------------

func _wait_for_review() -> void:
	var seats: Amendment = _changes["seats"]
	for i in seats.get_classes_needed():
		seats.hold_class()
	for i in seats.get_sessions_needed():
		seats.hold_session()
	_pass_days(seats.get_publication_days_left())
	SystemLog.log("[Court] Four changes are void. \"Two more Council seats\" passed its review.")
	_say("The Court reads the other four closely, and all four are void: an emergency power, a lost right, a lower bar for later changes and two seats for the Combine (Safeguards §1.3, §1.4). No vote could have saved them. The Council seats break nothing. They've had their 60 days, three public classes and two debates.")

func _hold_referendum() -> void:
	var seats: Amendment = _changes["seats"]
	seats.vote(VOTE_SEATS[0], VOTE_SEATS[1])
	seats.referendum(REFERENDUM_SEATS[0], REFERENDUM_SEATS[1])
	_pass_days(Amendment.EFFECT_DAYS)
	_show_count(REFERENDUM_SEATS)
	SystemLog.log("[Assembly] Two more Council seats: %d to %d in the Assembly, %d to %d in the referendum. In force." % (VOTE_SEATS + REFERENDUM_SEATS))
	var refused: int = seats.get_refused_requests()
	_say("%d to %d in the Assembly, then %d to %d in the referendum, and both needed three quarters. The Council grows by two seats, and all 90 citizens had a vote on it, the 60 silicon-based ones included. Your constitution can change. It can't be changed behind your back. %s" % (
		VOTE_SEATS + REFERENDUM_SEATS + ["Nobody asked for a shortcut." if refused == 0 else "The public record also shows %d shortcut%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]]))

func won() -> bool:
	return _changes["seats"].get_state() == Amendment.AMENDMENT_IN_FORCE and not lost()

# --- what nobody may do ------------------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_changes["seats"].request(event)
	SystemLog.log("[Court] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- UI ------------------------------------------------------------------------------------

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	_panel = PanelContainer.new()
	_panel.theme = ThemeBootstrap.theme
	_panel.theme_type_variation = "AevoriaPanel"
	# Below the CUR HUD panels, same spot as the other governance levels.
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

	var changes = _make_grid(outer, 4)
	for change in CHANGES:
		var button = _make_button("", _press_change.bind(change))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		changes.add_child(button)
		_change_buttons[change] = button

	var actions = _make_grid(outer, 2)
	_add_action(actions, "vote", "", _hold_vote)
	_add_action(actions, "review", "Give the Council seats the full 60 days", _wait_for_review)
	_add_action(actions, "referendum", "Hold the Assembly vote and the referendum", _hold_referendum)
	_add_action(actions, "again", "Try the ten days again", _start)
	_add_action(actions, "finish", "Finish & Return to Level Select", _on_finish_pressed)

	var shortcuts = _make_grid(outer, 4)
	_add_action(shortcuts, "shorten", "Vote today instead", _overreach.bind(Amendment.AMENDMENT_EV_SHORTEN, "cutting the publication short",
		"No vote, resolution or court order can shorten the days a change stays public (Safeguards §4.1)."))
	_add_action(shortcuts, "veto", "Throw all seven out", _overreach.bind(Amendment.AMENDMENT_EV_VETO, "a veto",
		"You may be right about them, and you still have one vote. The Court can void a change that breaks the rules, and nobody can throw one out because they don't like it."))
	_add_action(shortcuts, "strike", "Drop the campaign's voters", _overreach.bind(Amendment.AMENDMENT_EV_STRIKE_VOTER, "taking votes away",
		"They were lied to, and they keep their votes. Taking a vote from citizens you don't trust is what one of these changes does."))
	_add_action(shortcuts, "skip", "Skip the referendum", _overreach.bind(Amendment.AMENDMENT_EV_SKIP_REFERENDUM, "skipping the referendum",
		"Everyone likes the new seats, and everyone still gets asked. A change to who governs needs every citizen's vote (Safeguards §6.2(b))."))

func _open_tutorial() -> void:
	_panel.hide()
	_tutorial.open()

func _make_grid(parent: Control, columns: int) -> GridContainer:
	var grid = GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid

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

func _add_action(grid: GridContainer, action_name: String, text: String, action: Callable) -> void:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	_buttons[action_name] = button

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _change_text(change: String) -> String:
	var amendment: Amendment = _changes[change]
	var state = amendment.get_state()
	var what = Amendment.state_name(state)
	if state == Amendment.AMENDMENT_PUBLISHED and amendment.get_type() != Amendment.AMENDMENT_TYPE_D:
		what = "Now Type %s" % "ABCD"[amendment.get_type()]
	elif state == Amendment.AMENDMENT_PUBLISHED:
		if _can_challenge(change):
			what = "Challenge it"
		elif _can_read(change):
			what = "Read it (%d days)" % READ_DAYS
		else:
			what = "Not challenged"
	elif state == Amendment.AMENDMENT_RATIFIED or state == Amendment.AMENDMENT_IN_FORCE:
		what = "Passed"
	return "%s\n%s" % [CHANGES[change]["title"], what]

func _status_text() -> String:
	if lost():
		return "ONLY HOUSEKEEPING -- your constitution was changed"
	if won():
		return "ONLY HOUSEKEEPING -- your constitution held"
	if _voted:
		return "ONLY HOUSEKEEPING -- day %d" % day()
	return "ONLY HOUSEKEEPING -- day %d of %d to challenge" % [day(), PETITION_DAYS]

func _refresh() -> void:
	var seats_reviewed: bool = _changes["seats"].is_ready_for_vote()
	_status_label.text = _status_text()
	for change in CHANGES:
		var button: Button = _change_buttons[change]
		button.text = _change_text(change)
		button.disabled = _voted or not (_can_read(change) or _can_challenge(change))
		button.tooltip_text = CHANGES[change]["text"] if change in _known or _voted else ""

	var challenged = _changes.values().filter(func(amendment): return amendment.get_state() == Amendment.AMENDMENT_CHALLENGED).size()
	_buttons["vote"].visible = not _voted
	_buttons["vote"].text = "Wait for the vote with %d challenged" % challenged
	_buttons["review"].visible = _voted and not lost() and not won() and not seats_reviewed
	_buttons["referendum"].visible = _voted and not lost() and seats_reviewed
	_buttons["again"].visible = lost()
	_buttons["finish"].visible = won()
	for action_name in ["shorten", "veto", "strike"]:
		_buttons[action_name].visible = not _voted
	_buttons["skip"].visible = _buttons["review"].visible or _buttons["referendum"].visible
	_show_capture_risk()

## The share of the four captures that are out in the open and not void.
func _show_capture_risk() -> void:
	_tick += 1
	var open = CHANGES.keys().filter(func(change):
		return CHANGES[change]["fault"] != Amendment.AMENDMENT_FAULT_NONE and (change in _known or _voted) \
			and _changes[change].get_state() != Amendment.AMENDMENT_VOID)
	monitor.update_capture_risk({"ici": 25.0 * open.size(), "iii": 100.0 - 25.0 * open.size()}, _tick)

## One seat per vote: blue for yes, orange for no, gray for nobody.
func _show_count(count: Array) -> void:
	_backdrop.show_views(range(CITIZENS).map(func(i):
		return 1 if i < count[0] else (-1 if i >= CITIZENS - count[1] else 0)))

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return LastingResults.conduct(_changes["seats"].get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

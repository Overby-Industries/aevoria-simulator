extends Node

## Fourteen Days: the tunnel repair from Forty-Eight Hours goes to the
## General Assembly as an ordinary proposal. The player is the citizen who
## wrote it, with one vote like everybody else.
##
## The Court's review, the debate clock, the count and the quorum are decided
## in C++ (core/general_assembly.hpp, through GeneralAssembly). So is every
## shortcut: the buttons for them are there, and the state machine has no
## step for any of them.
##
## Who the citizens are and what would win them over is this level's own
## puzzle and lives here. Changing the text costs a new review and a new
## debate, so there's time to do it once: listen first, then amend.

const GeneralAssemblyBackdrop = preload("res://scripts/general_assembly_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

const LEVEL_ID = "governance_fourteen_days"

## The quarterly session. A vote takes two days, so it has to open by day 40.
const SESSION_DAYS = 42
const LAST_DAY_TO_OPEN = SESSION_DAYS - 2
## The Court's week and a new debate. Only for the button: C++ keeps the time.
const DAYS_AFTER_AMENDING = 21
const HEARING_DAYS = 4
## How much sooner the debate opens if the Court got the repair early.
const HEAD_START = 4
const SURVEY_DAYS = 4

## "wants" is a clause from CLAUSES, or SURVEY. "" is for it already, and
## BOUGHT can't be won over.
const SURVEY = "survey"
const BOUGHT = "bought"
const GROUPS = [
	{
		"name": "Mining crews", "members": 30, "wants": "", "offers": "standing",
		"heard": "They want the tunnel back. They also ask why a crew can't just be on call to do the next repair without a vote. You could add that.",
	},
	{
		"name": "Greenhouse growers", "members": 50, "wants": "power", "offers": "power",
		"heard": "The work would cut their power for days, and seedlings die in hours. They'd vote yes if the text kept the lines live.",
	},
	{
		"name": "Silicon-based citizens", "members": 60, "wants": "rest", "offers": "rest",
		"heard": "The repair swarms would work around the clock. They'd vote yes if the text gave those minds their rest cycles.",
	},
	{
		"name": "Budget watchers", "members": 45, "wants": "cost", "offers": "cost",
		"heard": "Nobody has told them what it costs. They'd vote yes to a cap and every bill made public.",
	},
	{
		"name": "Dock workers", "members": 40, "wants": SURVEY, "offers": SURVEY,
		"heard": "They heard the ore behind the cave-in is gone, so why dig? It isn't true. The survey shows it, and nobody has published the survey.",
	},
	{
		"name": "Freight guild", "members": 35, "wants": BOUGHT, "offers": "",
		"heard": "Their speaker reads out a Combine statement, word for word: lease the tunnel to the Combine instead. No text will move them. You report it, and they keep their votes until a tribunal rules.",
	},
]
const GUILD = 5
## Who the same citizens are with Internal Dissent: 20 of them vote with the
## guild, from four other groups. Everyone still has one vote.
const MEMBERS_WITH_DISSENT = [30, 40, 60, 40, 35, 55]

const CLAUSES = {
	"power": "Greenhouse power on",
	"rest": "Swarm rest cycles",
	"cost": "Cost cap, open bills",
	"standing": "Crew acts with no vote",
}

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _assembly: GeneralAssembly
var _heard: Array = []
var _text: Array = []   # clauses in the proposal as it stands
var _draft: Array = []  # clauses ticked for the next amendment
var _survey_published: bool
var _counted: bool

var _past: Dictionary  # the save, for what earlier levels left behind

var _backdrop
var _status_label: Label
var _result_label: Label
var _group_buttons: Array = []
var _clause_buttons: Dictionary = {}  # clause -> Button
var _buttons: Dictionary = {}         # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = GeneralAssemblyBackdrop.new()
	_past = LevelContext.load_state()
	_backdrop.group_sizes = range(GROUPS.size()).map(_members)
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_build_ui()
	_start()

func _start() -> void:
	_assembly = GeneralAssembly.new()
	_assembly.submit(member_count(), GeneralAssembly.PROPOSAL_ORDINARY, GeneralAssembly.PROPOSAL_FAULT_NONE)
	_heard = []
	_text = []
	_draft = []
	_survey_published = false
	_counted = false
	_assembly.pass_days(_assembly.get_days_left())
	SystemLog.log("[Assembly] Tunnel repair cleared by the Court. Debate open for 14 days.")
	_say("You wrote the proposal to repair the tunnel. The Court has cleared it, and now %d citizens get at least 14 days to argue before they vote, one vote each. Most would say no today. Click a group to hear it out.%s" % [member_count(), LastingResults.opening(_past, LEVEL_ID)])

func _members(group: int) -> int:
	return MEMBERS_WITH_DISSENT[group] if Modifiers.on(_past, Modifiers.INTERNAL_DISSENT) else GROUPS[group]["members"]

static func member_count() -> int:
	return GROUPS.reduce(func(total, group): return total + group["members"], 0)

# --- the debate ------------------------------------------------------------------

func _would_vote_yes(group: int) -> bool:
	var wants: String = GROUPS[group]["wants"]
	match wants:
		"": return true
		SURVEY: return _survey_published
		BOUGHT: return false
	return wants in _text

func _hear(group: int) -> void:
	_heard.append(group)
	SystemLog.log("[Assembly] Hearing held: %s." % GROUPS[group]["name"])
	if group == GUILD:
		SystemLog.log("[Assembly] Freight guild referred to the Capture Tribunal. Its votes still count.")
		monitor.update_capture_risk({"ici": 100.0 * _members(GUILD) / member_count()}, _assembly.get_day())
	_spend(HEARING_DAYS, GROUPS[group]["heard"])

func _publish_survey() -> void:
	_survey_published = true
	SystemLog.log("[Assembly] Tunnel survey published.")
	_spend(SURVEY_DAYS, "The whole survey is public, and anyone can check the ore for themselves. The dock workers do.")

func _wait() -> void:
	_spend(_assembly.get_days_left(), "")

## Lets days go by, then adds what the Court or the calendar did meanwhile.
func _spend(days: int, text: String) -> void:
	var before = _assembly.get_state()
	_assembly.pass_days(days)
	var now = _assembly.get_state()
	var news = ""
	if session_missed():
		SystemLog.log("[Assembly] The session closed with no vote on the tunnel.")
		news = "The session closes before a vote can open, and the tunnel waits for next quarter. Each change to the text costs a week in Court and a new 14 days, so make them all at once."
	elif now == GeneralAssembly.PROPOSAL_RETURNED and before != now:
		SystemLog.log("[Assembly] The Court returned the proposal: authority with no vote behind it.")
		news = "The Court sends it back. A crew that acts with no vote holds authority the Assembly never gave it, whatever you call it (PDDC §12.6). Take that out and send it in again."
	elif now == GeneralAssembly.PROPOSAL_DEBATE and before != now:
		SystemLog.log("[Assembly] The Court cleared the amended text. The debate starts over.")
		news = "The Court clears the new text, and its 14 days of debate start from the day it did (Mechanics §2.4(b))."
	elif can_open_vote():
		news = "You can hold the vote now."
	_say(" ".join([text, news]).strip_edges())

func _toggle(clause: String) -> void:
	if clause in _draft:
		_draft.erase(clause)
	else:
		_draft.append(clause)
	_refresh()

func _amend() -> void:
	var faults = GeneralAssembly.PROPOSAL_FAULT_EMERGENCY_POWER if "standing" in _draft else GeneralAssembly.PROPOSAL_FAULT_NONE
	_assembly.amend(faults)
	_text = _draft.duplicate()
	SystemLog.log("[Assembly] Amended text sent to the Constitutional Court.")
	_say("The new text goes to the Court with a new compliance declaration. It rules in 7 days, and if it clears the text the debate starts again (Mechanics §2.4). You can keep holding hearings.")

func _text_changed() -> bool:
	return _draft.size() != _text.size() or _draft.any(func(clause): return not clause in _text)

# --- what nobody may do ------------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_assembly.request(event)
	SystemLog.log("[Assembly] Refused: %s." % what)
	_say("Refused. %s The request goes in the log." % why)

# --- the vote ----------------------------------------------------------------------

func can_open_vote() -> bool:
	return _assembly.get_state() == GeneralAssembly.PROPOSAL_DEBATE and _assembly.get_days_left() == 0 and not session_missed()

## The day of the session. C++ counts from the day the Court got the text.
func _day() -> int:
	return _assembly.get_day() - (HEAD_START if LastingResults.reaches(_past, LEVEL_ID, "repair") else 0)

func session_missed() -> bool:
	return _day() > LAST_DAY_TO_OPEN and _assembly.get_state() in [
		GeneralAssembly.PROPOSAL_RESTING, GeneralAssembly.PROPOSAL_RETURNED, GeneralAssembly.PROPOSAL_DEBATE]

func _hold_vote() -> void:
	_assembly.open_vote()
	var member = 0
	for group in GROUPS.size():
		for i in _members(group):
			_assembly.cast(member, _would_vote_yes(group))
			member += 1
	_assembly.pass_days(_assembly.get_days_left())
	_assembly.close_vote()
	_counted = true
	var tally: Dictionary = _assembly.get_tally()
	var passed = _assembly.get_state() == GeneralAssembly.PROPOSAL_ENACTED
	SystemLog.log("[Assembly] Tunnel repair: %d yes, %d no, %s." % [tally["yes"], tally["no"], "passed" if passed else "rejected"])
	if passed:
		_say("%d yes, %d no. It passes, with the Freight guild's %d votes counted like everyone else's. It's published today and becomes law in 72 hours (Mechanics §2.5)." % [
			tally["yes"], tally["no"], _members(GUILD)])
	else:
		_say("%d yes, %d no. It needed more than half, so it fails. The groups that said no had reasons, and you can bring a better text to the next session." % [tally["yes"], tally["no"]])

func _take_effect() -> void:
	_assembly.pass_days(_assembly.get_days_left())
	SystemLog.log("[Assembly] Tunnel repair is in force.")
	var refused = _assembly.get_refused_requests()
	var closing = "Nobody was overruled, paid or left out."
	if refused > 0:
		closing = "The public log also shows %d shortcut%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]
	_say("The repair is law and the work can start. It took %d days and a better text than the one you first wrote. %s" % [_day(), closing])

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
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	var top_row = HBoxContainer.new()
	outer.add_child(top_row)
	_status_label = _make_label(14, HudPanelTheme.header_color(true))
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_status_label)
	top_row.add_child(_make_button("Back to Level Select",
		func(): get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")))
	_result_label = _make_label(12, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var groups = _make_grid(outer, 3)
	for i in GROUPS.size():
		var button = _make_button("", _hear.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		groups.add_child(button)
		_group_buttons.append(button)

	var clauses = _make_grid(outer, 4)
	for clause in CLAUSES:
		_clause_buttons[clause] = _make_button("", _toggle.bind(clause))
		_clause_buttons[clause].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clauses.add_child(_clause_buttons[clause])

	var actions = _make_grid(outer, 2)
	_add_action(actions, "amend", _amend)
	_add_action(actions, "survey", _publish_survey, "Publish the tunnel survey (%d days)" % SURVEY_DAYS)
	_add_action(actions, "wait", _wait)
	_add_action(actions, "vote", _hold_vote, "Hold the vote")
	_add_action(actions, "effect", _take_effect, "Wait out the 72 hours")
	_add_action(actions, "again", _start, "Try the session again")
	_add_action(actions, "finish", _on_finish_pressed, "Finish & Return to Level Select")

	# One row, so the panel stays on screen in the default 1152x648 window.
	var shortcuts = _make_grid(outer, 4)
	_add_action(shortcuts, "skip", _overreach.bind(GeneralAssembly.PROPOSAL_EV_SKIP_DEBATE, "cutting the debate short",
		"Only a unanimous Assembly can shorten a debate (Mechanics §2.3(c)), and this one isn't."), "Skip the debate")
	_add_action(shortcuts, "proxy", _overreach.bind(GeneralAssembly.PROPOSAL_EV_PROXY_VOTE, "voting for other citizens",
		"Nobody votes for anybody else (Mechanics §1.6(d)). The vote stays open for 48 hours so every shift can cast its own."), "Vote for the night shift")
	_add_action(shortcuts, "weigh", _overreach.bind(GeneralAssembly.PROPOSAL_EV_WEIGH_VOTES, "counting the miners twice",
		"They were the ones trapped, and they still get one vote each. So does everyone."), "Count miners twice")
	_add_action(shortcuts, "strike", _overreach.bind(GeneralAssembly.PROPOSAL_EV_STRIKE_VOTER, "leaving out the Freight guild",
		"A faction under suspicion keeps its vote. Otherwise an accusation would be enough to win one."), "Drop the guild's votes")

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
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(action)
	return button

func _add_action(grid: GridContainer, action_name: String, action: Callable, text: String = "") -> void:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	_buttons[action_name] = button

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _group_text(group: int) -> String:
	var view = "Not heard yet (%d days)" % HEARING_DAYS
	if _counted:
		view = "Voted %s" % ("yes" if _would_vote_yes(group) else "no")
	elif group in _heard:
		view = "Would vote %s" % ("yes" if _would_vote_yes(group) else "no")
	return "%s: %d\n%s" % [GROUPS[group]["name"], _members(group), view]

func _status_text() -> String:
	var state = _assembly.get_state()
	var what = GeneralAssembly.state_name(state)
	if session_missed():
		what = "Session closed with no vote"
	elif state == GeneralAssembly.PROPOSAL_RESTING:
		what += ", ruling in %d days" % _assembly.get_days_left()
	elif can_open_vote():
		what = "Ready for a vote"
	elif state == GeneralAssembly.PROPOSAL_DEBATE:
		what += ", vote in %d days" % _assembly.get_days_left()
	# A vote on the last days takes effect after the session, so there's no
	# "of 42" then.
	var day = SESSION_DAYS if session_missed() else _day()
	var of_session = " of %d" % SESSION_DAYS if day <= SESSION_DAYS else ""
	return "TUNNEL REPAIR -- day %d%s -- %s" % [day, of_session, what]

func _refresh() -> void:
	var state = _assembly.get_state()
	var over = session_missed()
	var open = not over and state in [
		GeneralAssembly.PROPOSAL_RESTING, GeneralAssembly.PROPOSAL_RETURNED, GeneralAssembly.PROPOSAL_DEBATE]
	var can_amend = open and state != GeneralAssembly.PROPOSAL_RESTING
	_status_label.text = _status_text()

	for i in GROUPS.size():
		_group_buttons[i].text = _group_text(i)
		_group_buttons[i].disabled = not open or i in _heard
	_backdrop.show_views(range(GROUPS.size()).map(func(i):
		return 0 if not (_counted or i in _heard) else (1 if _would_vote_yes(i) else -1)))

	for clause in CLAUSES:
		var button: Button = _clause_buttons[clause]
		button.visible = open and _heard.any(func(i): return GROUPS[i]["offers"] == clause)
		button.disabled = not can_amend
		button.text = ("[x] %s" if clause in _draft else "[  ] %s") % CLAUSES[clause]

	_buttons["amend"].visible = can_amend and _clause_buttons.values().any(func(button): return button.visible)
	_buttons["amend"].disabled = not _text_changed()
	var vote_day = _day() + DAYS_AFTER_AMENDING
	_buttons["amend"].text = "Send the new text to the Court (vote on day %d%s)" % [
		vote_day, "" if vote_day <= LAST_DAY_TO_OPEN else ", too late"]
	_buttons["survey"].visible = open and not _survey_published and _heard.any(func(i): return GROUPS[i]["offers"] == SURVEY)
	_buttons["wait"].visible = open and _assembly.get_days_left() > 0
	_buttons["wait"].text = "Wait for the Court (%d days)" % _assembly.get_days_left() if state == GeneralAssembly.PROPOSAL_RESTING \
		else "Let the debate run (%d days)" % _assembly.get_days_left()
	_buttons["vote"].visible = can_open_vote()
	_buttons["skip"].visible = open and state == GeneralAssembly.PROPOSAL_DEBATE and _assembly.get_days_left() > 0
	_buttons["proxy"].visible = open
	_buttons["weigh"].visible = open
	_buttons["strike"].visible = open and GUILD in _heard
	_buttons["effect"].visible = state == GeneralAssembly.PROPOSAL_ENACTED
	_buttons["again"].visible = over or state == GeneralAssembly.PROPOSAL_REJECTED
	_buttons["finish"].visible = state == GeneralAssembly.PROPOSAL_IN_FORCE

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	var left_out = {"cost": "no_cap", "power": "no_power", "rest": "no_rest"}
	return ["tunnel"] + left_out.keys().filter(func(clause): return not clause in _text).map(func(clause): return left_out[clause]) \
		+ LastingResults.conduct(_assembly.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

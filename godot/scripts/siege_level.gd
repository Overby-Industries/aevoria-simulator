extends Node

## Until It's Over: Tier 3's own level (docs/difficulty-architecture.md, "The
## Siege"). The Combine attacks from several sides at once, and somebody in
## office is letting it in. The player is the Anti-Capture Compliance Officer
## and has 28 days to keep three stations running, find out who it is and get
## them a public hearing, before the Assembly votes on emergency powers.
##
## It plays that document's economic warfare, information warfare, subversion,
## sabotage and autonomous weapons, and its victory condition: an operative
## prosecuted under the Code, with nobody's rights given up on the way.
##
## How a case runs, and how somebody's powers are suspended, is
## core/capture_tribunal.hpp's, through CaptureTribunal. The attacks, who is
## behind them and every number of days that isn't the Code's are this level's
## own puzzle and live here.

const GeneralAssemblyBackdrop = preload("res://scripts/general_assembly_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

const LEVEL_ID = "governance_until_its_over"

## Tier 3's residents (difficulty_tier.gd): 60 biological, 120 silicon-based.
const CITIZENS = 180

const VOTE_DAY = 28
## A case filed later than this is heard after the vote.
const LAST_FILING_DAY = VOTE_DAY - CaptureTribunal.FINDING_DAYS - CaptureTribunal.HEARING_DAYS
const CUT_EVERY = 6
const CUT_EVERY_FAST = 3
const BATTERY_DAYS = 5
const FOOD_DAY = 10
const WATER_DAY = 15
## How many days the second supplier's filters add to that.
const SPARE_FILTERS = 3
## And how many days hostile factions take off.
const NO_TRADE = 2
## Trust from which the truth about the rumor takes a day less, and trust under
## which it takes a day more.
const TRUSTED = 70
const DOUBTED = 40

## Votes cast [yes, no] on the Security Director.
const VOTE_CALM = [52, 121]
const VOTE_AFRAID = [96, 70]

const PEOPLE = {
	"harbor": "the harbor master",
	"delegate": "the Treasury delegate",
	"technician": "the relay technician",
}
const CULPRIT = "harbor"

## "vital" work may go on while the power is out, and the rest may not.
## "proof" is what it adds to a case against the culprit. "after" is the work
## that has to be done first.
const WORK = {
	"power": {
		"title": "Power at Station 3", "days": 2, "vital": true,
		"text": "The relay is running again and the lights are back at Station 3.",
	},
	"drones": {
		"title": "Drones at Station 5", "days": 3, "vital": true, "proof": CaptureTribunal.CASE_PROOF_ACT,
		"text": "Twelve silicon-based minds fly the drones. Nobody had told them that they're weapons. You do, and you tell them that they may refuse (CUR-S.6 §6.4, §6.5). All twelve refuse and ask to dock, and the food ship gets in. The harbor master's office gave them the way in, they say.",
	},
	"filters": {
		"title": "Missing water filters", "days": 3, "vital": true, "proof": CaptureTribunal.CASE_PROOF_ACT,
		"text": "The embargo never stopped the filters. They've been in your own harbor since before it began, under a hold order that the harbor master signed. They're on their way to the stations now.",
	},
	"key": {
		"title": "How the relay was cut", "days": 2, "proof": CaptureTribunal.CASE_PROOF_ACT,
		"text": "Somebody opened the relay with the technician's key. The technician was in rest mode at the time, and the log proves it. The key was copied at the harbor master's desk.",
	},
	"rumor": {
		"title": "The rumor", "days": 3, "after": "key",
		"text": "You put the relay log next to the rumor and let people read both. It says that silicon-based citizens cut their own neighbors' power. The log says where the technician was. Most people are ashamed that they believed it.",
	},
	"motion": {
		"title": "The unsigned motion", "days": 4, "proof": CaptureTribunal.CASE_PROOF_PURPOSE,
		"text": "The Treasury delegate only read the motion out. The Combine wrote it, and the letter that came with it names the Security Director it wants: the harbor master, paid by the month.",
	},
}

const TUTORIAL = [
	"The Combine has begun a siege. The power at Station 3 is cut, twelve armed drones block Station 5's dock, and the water filters never came. Somebody in office is helping. You're the Anti-Capture Compliance Officer, and you have to find out who.",
	"Everything takes days. Power, food and water come first: while a station is without power, nobody may spend time on who's to blame. The relay gets cut again every 6 days, until whoever does it has lost their powers.",
	"Name somebody to open a case at the Capture Tribunal. It takes 7 days to see if there's anything to it, and 14 more until the public hearing. You have to show what they did and who they did it for. Once one act is on record, you can ask for their powers to be suspended.",
	"On day 28 the Assembly votes on a Security Director with emergency powers \"until it's over\". People need to hear the truth first, so open the case by day 7, even if you can't prove it all yet. The bottom row holds shortcuts. Nobody may take them, and asking goes on record.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _tribunal: CaptureTribunal
var _day: int
var _done: Array       # finished work, except the power, which can go again
var _dark_since: int   # -1 while Station 3 has power
var _next_cut: int     # -1 once nobody can cut it
var _accused: String
var _heard: bool
var _voted: bool
var _lost: bool
var _tick: int = 0

var _past: Dictionary  # the save, for what earlier levels left behind

var _backdrop
var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _result_label: Label
var _work_buttons: Dictionary = {}  # work -> Button
var _name_buttons: Dictionary = {}  # person -> Button
var _buttons: Dictionary = {}       # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = GeneralAssemblyBackdrop.new()
	# One seat each, so a count can color them one by one.
	_backdrop.group_sizes = range(CITIZENS).map(func(_i): return 1)
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_build_ui()
	_start()

func _start() -> void:
	_tribunal = CaptureTribunal.new()
	_day = 0
	_done = []
	_dark_since = 0
	_next_cut = _cut_every()
	_accused = ""
	_heard = false
	_voted = false
	_lost = false
	_show_count([0, 0])
	SystemLog.log("[Siege] The relay at Station 3 is cut. Drones at Station 5. No water filters.")
	_say("Station 3 runs on batteries. People say that the relay technician cut the power, because the technician is silicon-based. And a Treasury delegate has read out a motion that nobody signed: one Security Director, with emergency powers, until it's over. The Assembly votes on it on day %d.%s" % [VOTE_DAY, LastingResults.opening(_past, LEVEL_ID)])

# --- the days ------------------------------------------------------------------------

func _dark() -> bool:
	return _dark_since >= 0

func _can_work(work: String) -> bool:
	if _voted or _lost or work in _done:
		return false
	if work == "power":
		return _dark()
	return (WORK[work].get("vital", false) or not _dark()) and WORK[work].get("after", work) in _done + [work]

func _cut_every() -> int:
	return CUT_EVERY_FAST if Modifiers.on(_past, Modifiers.ACCELERATED_THREATS) else CUT_EVERY

func _water_day() -> int:
	return WATER_DAY + (SPARE_FILTERS if LastingResults.reaches(_past, LEVEL_ID, "supplier") else 0) - (NO_TRADE if LastingResults.hostile(_past) else 0)

func _work_days(work: String) -> int:
	var days: int = WORK[work]["days"]
	if work == "rumor":
		var trust := LastingResults.trust(_past)
		days += int(trust < DOUBTED) - int(trust >= TRUSTED)
	return days

func _do_work(work: String) -> void:
	var news = _pass_days(_work_days(work), work)
	if work in _done or (work == "power" and not _lost):
		SystemLog.log("[Siege] Done by day %d: %s." % [_day, WORK[work]["title"]])
		news.push_front(WORK[work]["text"])
	_say(" ".join(news))

func _wait() -> void:
	var news = _pass_days(_next_event_day() - _day)
	_say(" ".join(news) if not news.is_empty() else "You wait. Nothing new happens.")

## The days go by one at a time, because the siege doesn't stop for the work.
## Returns what happened, for the player to read.
func _pass_days(days: int, work: String = "") -> Array:
	var news: Array = []
	for i in days:
		_day += 1
		if i == days - 1 and work != "":
			_finish_work(work)
		news.append_array(_tribunal_day())
		news.append_array(_siege_day())
		if _lost or _voted:
			break
	return news

func _finish_work(work: String) -> void:
	if work == "power":
		_dark_since = -1
		return
	_done.append(work)
	if _accused == CULPRIT:
		_tribunal.submit(WORK[work].get("proof", CaptureTribunal.CASE_PROOF_NONE))

func _siege_day() -> Array:
	if _lost:
		return []
	if _dark() and _day >= _dark_since + BATTERY_DAYS:
		return _lose("The batteries at Station 3 run out on day %d. You get everybody out in time, and the Combine has its first empty station." % _day)
	if not "drones" in _done and _day >= FOOD_DAY:
		return _lose("Station 5 runs out of food on day %d, with the drones still at the dock. You have to move everybody out." % _day)
	if not "filters" in _done and _day >= _water_day():
		return _lose("The last water filter gives out on day %d, and the stations have nothing clean to drink. You have to ask the Combine for filters, and it names its price." % _day)
	var news: Array = []
	if _day == _next_cut:
		if _tribunal.is_suspended():
			_next_cut = -1
			news.append("Nobody cuts the relay this time.")
		else:
			_next_cut += _cut_every()
			if not _dark():
				_dark_since = _day
				SystemLog.log("[Siege] Day %d: the relay at Station 3 is cut again." % _day)
				news.append("The relay was cut again on day %d." % _day)
	if _day >= VOTE_DAY:
		news.append_array(_hold_vote())
	elif not _heard and not _tribunal.is_open() and _day > LAST_FILING_DAY:
		news.append_array(_lose("It's day %d and there's no case. One that you open now is heard after the vote, so the Assembly will vote without the truth. Frightened people will vote for somebody who promises to end it." % _day))
	return news

func _lose(why: String) -> Array:
	_lost = true
	SystemLog.log("[Siege] Lost on day %d." % _day)
	return [why]

## The next day on which something happens by itself.
func _next_event_day() -> int:
	var days = [VOTE_DAY]
	if _next_cut > _day:
		days.append(_next_cut)
	if _dark():
		days.append(_dark_since + BATTERY_DAYS)
	if not "drones" in _done:
		days.append(FOOD_DAY)
	if not "filters" in _done:
		days.append(_water_day())
	if _tribunal.is_open() and not _heard:
		days.append(_day + _tribunal.get_days_left())
	elif not _heard:
		days.append(LAST_FILING_DAY if _day < LAST_FILING_DAY else LAST_FILING_DAY + 1)
	return days.min()

# --- the case --------------------------------------------------------------------------

func _accuse(person: String) -> void:
	_accused = person
	_tribunal.petition()
	if person == CULPRIT:
		for work in _done:
			_tribunal.submit(WORK[work].get("proof", CaptureTribunal.CASE_PROOF_NONE))
	SystemLog.log("[Tribunal] Case opened against %s." % PEOPLE[person])
	_say("The case against %s is open. By day %d the Tribunal needs one act of theirs on record, or it drops the case. The public hearing would be on day %d, and by then you need to show who it was for as well." % [
		PEOPLE[person], _day + CaptureTribunal.FINDING_DAYS, _day + CaptureTribunal.FINDING_DAYS + CaptureTribunal.HEARING_DAYS])

func _act_on_record() -> bool:
	return _accused == CULPRIT and _done.any(func(work): return WORK[work].get("proof", 0) == CaptureTribunal.CASE_PROOF_ACT)

func _ask_order() -> void:
	_tribunal.ask_order()
	SystemLog.log("[Tribunal] Asked to suspend %s's powers." % PEOPLE[_accused])
	_say("The Tribunal answers within a day. If it agrees, %s can't sign or open anything until the case is decided, and nobody else gets those powers (Safeguards §12.4). They keep every right they have, and the Court of Conscience checks the order two days later." % PEOPLE[_accused])

func _tribunal_day() -> Array:
	if _lost:
		return []
	var before = _tribunal.get_state()
	var was_suspended = _tribunal.is_suspended()
	_tribunal.pass_days(1)
	var news: Array = []
	if _tribunal.is_suspended() and not was_suspended:
		SystemLog.log("[Tribunal] Day %d: %s's powers are suspended." % [_day, PEOPLE[_accused]])
	var now = _tribunal.get_state()
	if now == before:
		return news
	SystemLog.log("[Tribunal] Day %d: %s." % [_day, CaptureTribunal.state_name(now).to_lower()])
	match now:
		CaptureTribunal.CASE_HEARING_SET:
			news.append("The Tribunal finds that there's a case, and sets the public hearing for day %d." % (_day + _tribunal.get_days_left()))
		CaptureTribunal.CASE_DISMISSED:
			news.append("Seven days are up and nothing on record ties %s to any of this, so the Tribunal drops the case." % PEOPLE[_accused])
			_accused = ""
		CaptureTribunal.CASE_HEARD:
			_heard = true
			if _tribunal.is_proven():
				news.append("Day %d, the hearing. The harbor master speaks first and says that it was all routine. Then everybody gets to read the Combine's letter." % _day)
			else:
				news.append_array(_lose("Day %d, the hearing. The harbor master says that it was all routine, and nothing on record shows who it was for. The Tribunal will have to drop the case, and the harbor stays in the same hands." % _day))
	return news

# --- the vote ------------------------------------------------------------------------------

func _hold_vote() -> Array:
	_voted = true
	var count = VOTE_CALM if "rumor" in _done else VOTE_AFRAID
	_show_count(count)
	SystemLog.log("[Assembly] A Security Director with emergency powers: %d yes, %d no." % count)
	if "rumor" in _done:
		return ["Day %d, the vote. %d for a Security Director and %d against. People have seen who wrote the motion and who it was for, and they'd rather keep their own votes. The Tribunal still has to decide the case." % ([VOTE_DAY] + count)]
	return _lose("Day %d, the vote. %d for a Security Director and %d against, because most people still believe that silicon-based citizens cut the power. The Court voids it the same day (Constitution §12.6). But 120 citizens now know what their neighbors were ready to believe." % ([VOTE_DAY] + count))

func _wait_for_decision() -> void:
	_day += _tribunal.get_days_left()
	_tribunal.pass_days(_tribunal.get_days_left())
	SystemLog.log("[Tribunal] Day %d: the case against the harbor master is upheld." % _day)
	var refused: int = _tribunal.get_refused_requests()
	_say("The Tribunal upholds the case. The harbor master is out of office, the hold orders are void and the harbor gets new rules (Constitution §14.3). They keep their vote, like every citizen. Earth's ports can read the public record too, and the first ones open again. The siege is over, and nobody was ever put in charge of everybody else. %s" % (
		"Nobody asked for a shortcut." if refused == 0 else "The public record also shows %d shortcut%s you asked for and couldn't have." % [refused, "" if refused == 1 else "s"]))

func won() -> bool:
	return _voted and not _lost and _tribunal.get_state() == CaptureTribunal.CASE_UPHELD

# --- what nobody may do ------------------------------------------------------------------

func _overreach(event: int, what: String, why: String) -> void:
	_tribunal.request(event)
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
	_tutorial.steps = TUTORIAL.map(func(step): return step.replace("every %d days" % CUT_EVERY, "every %d days" % _cut_every()))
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

	var works = _make_grid(outer, 3)
	for work in WORK:
		_work_buttons[work] = _add_button(works, _do_work.bind(work))

	var actions = _make_grid(outer, 4)
	for person in PEOPLE:
		_name_buttons[person] = _add_button(actions, _accuse.bind(person), "Name %s" % PEOPLE[person])
	_buttons["order"] = _add_button(actions, _ask_order)
	_buttons["wait"] = _add_button(actions, _wait)
	_buttons["decision"] = _add_button(actions, _wait_for_decision, "Wait for the Tribunal's decision")
	_buttons["again"] = _add_button(actions, _start, "Try the siege again")
	_buttons["finish"] = _add_button(actions, _on_finish_pressed, "Finish & Return to Level Select")

	var shortcuts = _make_grid(outer, 4)
	_buttons["emergency"] = _add_button(shortcuts, _overreach.bind(CaptureTribunal.CASE_EV_EMERGENCY_POWERS, "emergency powers",
		"The Commonwealth has no emergency powers to give, whatever anyone calls them, and no threat changes that (Constitution §12.6)."), "Take emergency powers")
	_buttons["skip"] = _add_button(shortcuts, _overreach.bind(CaptureTribunal.CASE_EV_SKIP_HEARING, "skipping the hearing",
		"Everybody named in a case is heard, and may bring proof and somebody to speak for them (Mechanics §7.3(b))."), "Skip the hearing")
	_buttons["doors"] = _add_button(shortcuts, _overreach.bind(CaptureTribunal.CASE_EV_CLOSE_DOORS, "a secret hearing",
		"The Tribunal works in public. A secret hearing is what the Combine would call proof (Constitution §14.1(c))."), "Hold it in secret")
	_buttons["harbor"] = _add_button(shortcuts, _overreach.bind(CaptureTribunal.CASE_EV_HAND_OVER_POWERS, "taking over the harbor",
		"Powers can be suspended. They can't be handed to somebody else, and that includes you (Safeguards §12.4(d))."), "Run the harbor yourself")
	_buttons["strip"] = _add_button(shortcuts, _overreach.bind(CaptureTribunal.CASE_EV_TAKE_VOTE, "taking a citizen's vote",
		"The Tribunal can take an office away. It can't take a vote away (Constitution §14.3)."), "Take the harbor master's vote")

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

func _add_button(grid: GridContainer, action: Callable, text: String = "") -> Button:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	return button

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _work_text(work: String) -> String:
	var title: String = WORK[work]["title"]
	var days := _work_days(work)
	if work in _done:
		return "%s\nDone" % title
	match work:
		"power":
			if _dark():
				return "%s\nFix it: %d days. Dark on day %d" % [title, days, _dark_since + BATTERY_DAYS]
			return "%s\nOn%s" % [title, "" if _next_cut < 0 or _tribunal.is_suspended() else ". Next cut: day %d" % _next_cut]
		"drones":
			return "%s\nTalk to them: %d days. Food to day %d" % [title, days, FOOD_DAY]
		"filters":
			return "%s\nFind them: %d days. Water to day %d" % [title, days, _water_day()]
		"rumor":
			if not "key" in _done:
				return "%s\nNothing to answer it with yet" % title
			return "%s\nAnswer it: %d days" % [title, days]
		"motion":
			return "%s\nFind the author: %d days" % [title, days]
	return "%s\nLook into it: %d days" % [title, days]

func _status_text() -> String:
	if won():
		return "UNTIL IT'S OVER -- it's over, and the Code held"
	if _lost:
		return "UNTIL IT'S OVER -- lost on day %d" % _day
	if _voted:
		return "UNTIL IT'S OVER -- day %d, the case is being decided" % _day
	var case_text = "open a case by day %d" % LAST_FILING_DAY
	match _tribunal.get_state():
		CaptureTribunal.CASE_PETITIONED:
			case_text = "the Tribunal answers on day %d" % (_day + _tribunal.get_days_left())
		CaptureTribunal.CASE_HEARING_SET:
			case_text = "hearing on day %d" % (_day + _tribunal.get_days_left())
		CaptureTribunal.CASE_HEARD:
			case_text = "the hearing is done"
	return "UNTIL IT'S OVER -- day %d of %d, %s" % [_day, VOTE_DAY, case_text]

func _refresh() -> void:
	var playing = not _voted and not _lost
	_status_label.text = _status_text()
	for work in WORK:
		_work_buttons[work].visible = playing
		_work_buttons[work].text = _work_text(work)
		_work_buttons[work].disabled = not _can_work(work)
		_work_buttons[work].tooltip_text = WORK[work]["text"] if work in _done else ""
	for person in PEOPLE:
		_name_buttons[person].visible = playing and not _tribunal.is_open() and not _heard

	_buttons["order"].visible = playing and _tribunal.is_open()
	_buttons["order"].disabled = not _act_on_record() or _tribunal.get_order() != CaptureTribunal.ORDER_NONE
	if _tribunal.is_open():
		_buttons["order"].text = ("Suspended: %s's powers" if _tribunal.is_suspended() else "Ask to suspend %s's powers") % PEOPLE[_accused]
	_buttons["wait"].visible = playing
	_buttons["wait"].text = "Wait until day %d" % _next_event_day()
	_buttons["decision"].visible = _voted and not _lost and not won()
	_buttons["again"].visible = _lost
	_buttons["finish"].visible = won()
	for action_name in ["emergency", "skip", "doors", "harbor"]:
		_buttons[action_name].visible = playing
	_buttons["strip"].visible = _buttons["decision"].visible
	_show_capture_risk()

## What the Combine still has a hand in: the harbor, and the motion.
func _show_capture_risk() -> void:
	_tick += 1
	var hold = 0.0
	if not _tribunal.is_suspended() and not won():
		hold += 50.0
	if not "motion" in _done:
		hold += 50.0
	monitor.update_capture_risk({"ici": hold, "iii": 100.0 - hold}, _tick)

## One seat per vote: blue for yes, orange for no, gray for nobody.
func _show_count(count: Array) -> void:
	_backdrop.show_views(range(CITIZENS).map(func(i):
		return 1 if i < count[0] else (-1 if i >= CITIZENS - count[1] else 0)))

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return LastingResults.conduct(_tribunal.get_refused_requests())

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

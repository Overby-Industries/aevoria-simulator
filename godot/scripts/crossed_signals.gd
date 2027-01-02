extends Node3D

## Crossed Signals: somebody sabotages the miner swarms by lying to them
## (README.md's "Algorithmic Sabotage"). Three voices tell every swarm how
## deep it's safe to drill, and the player has twelve shifts to bring in the
## quota, keep the swarms out of an accident, and find out who is lying.
##
## What a swarm does when its voices disagree is core/signal_vote.hpp's,
## through SignalVote, and how it tires is core/swarm_mind.hpp's, through
## MinerSwarm. CUR-S Part 3 is the law here: no orders that contradict each
## other without a rule for which prevails, the swarms are told, and whoever
## reports it is protected. Who lies when, and what it costs, is this level's
## own puzzle and lives here.

const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")
const Modifiers = preload("res://scripts/modifiers.gd")
const SwarmBackdrop = preload("res://scripts/swarm_backdrop.gd")
const SwarmRotation = preload("res://scripts/swarm_rotation.gd")

const LEVEL_ID = "crossed_signals"

enum {MAP, RADAR, SAMPLE}
enum {NORTH_RELAY, SOUTH_RELAY, OWN_RELAY}

const VOICE_NAMES = ["map", "radar", "core sample"]
const SWARM_COUNT = 3
const SHIFTS = 12
const QUOTA = 22.0
const ORE = "PGM"

## How deep the rock is solid under each swarm in shift 1, in meters. It gets
## a meter deeper every shift.
const SAFE_DEPTHS = [41, 55, 30]
const LIE = 45

## The shift in which each voice starts to lie, unless the box is found first.
## The radar only lies while it comes over the north relay.
const LIES_FROM = {RADAR: 2, MAP: 5, SAMPLE: 9}
const REPORT_SHIFT = 6
const LIES_FROM_FAST = {RADAR: 1, MAP: 3, SAMPLE: 5}
const REPORT_SHIFT_FAST = 3
const SEARCH_SHIFTS = 3
## A swarm with two orders at once loses half the shift over them, and tires
## as if it had worked two.
const CONFLICT_YIELD = 0.5

const DEBRIS_LIMIT = 100
const DEBRIS_FROM_ACCIDENT = 400
const LICENCE_ID = "swarm-mining-licence"

const JOBS = {
	"stop": "Rule: stop and ask",
	"majority": "Rule: two out of three",
	"own_relay": "Give the radar its own relay",
	"measure_0": "Measure it",
	"measure_1": "Measure it",
	"measure_2": "Measure it",
	"search": "Search the north relay",
}

const ANSWERS = {
	"protect": {"text": "Protect them, and look into it", "right": true,
		"says": "You thank them, and they stay. No contract can forbid a report like this, and nobody may punish them for it, whatever you find (CUR-S.3 §3.5). A report isn't a finding, though (§3.6). Somebody has to search that relay, and it takes %d shifts." % SEARCH_SHIFTS},
	"contract": {"text": "Keep to the contract",
		"says": "The contract is void where it forbids a report like this (CUR-S.3 §3.5). The crew spends the whole shift arguing about it with the company. At the end the technician may talk, and the relay can be searched from the next shift on."},
	"home": {"text": "Send them home until it's proven",
		"says": "That punishes them for speaking up, and nobody may do that, even if they turn out to be wrong (CUR-S.3 §3.5). You have to take it back, and it costs the crew the shift. The relay can be searched from the next shift on."},
}

const TUTORIAL = [
	"Three miner swarms have 12 shifts to bring in 22 PGM. In every shift, three voices tell them how deep it's safe to drill: the map, the radar and the core sample. Somebody is about to make those voices lie, and you have to find out how.",
	"Swarms are silicon-based life. They need a shift of rest after two of work, or they start to drift. If their voices disagree and nobody has told them what to do about it, they have two orders at once. That costs half the shift, and it tires them twice as fast.",
	"Your crew has time for one job per shift. A rule tells the swarms whom to believe. \"Stop and ask\" is safe, but a swarm that stops brings in nothing. \"Two out of three\" keeps them working, and it's only as good as the relays. Two voices that come over one relay can be made to lie together.",
	"Each row shows what a swarm is going to do before you run the shift. The safe depth grows by one meter a shift, so watch for a depth that makes no sense. You can always let a swarm rest, or send the crew to measure. To win, meet the quota without an accident, and find what makes the voices lie.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _licence: int
var _swarms: Array        # of MinerSwarm
var _shift: int           # the one that's about to run, from 1
var _ore: float
var _rule: int            # SignalVote.VOTE_RULE_*
var _paths: Array         # relay of each voice
var _search_left: int     # shifts
var _reported: bool
var _crew_busy: bool      # for the rest of this shift
var _asking: bool
var _found: bool
var _asked_for: int       # shortcuts
var _lost: bool
var _tick: int = 0        # the monitor's clock

var _past: Dictionary  # the save, for the modifiers the game was started with

var _backdrop
var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _relay_label: Label
var _result_label: Label
var _swarm_rows: VBoxContainer
var _rest_toggles: Array = []
var _swarm_labels: Array = []
var _job_grid: GridContainer
var _job_toggles: Dictionary = {}    # job -> Button
var _answer_buttons: Dictionary = {} # answer -> Button
var _buttons: Dictionary = {}        # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_licence = monitor.register_entity(LICENCE_ID, monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	_backdrop = SwarmBackdrop.new()
	_backdrop.swarm_count = SWARM_COUNT
	add_child(_backdrop)
	_build_ui()
	_start()

func _start() -> void:
	_swarms = range(SWARM_COUNT).map(func(_i): return MinerSwarm.new())
	_shift = 1
	_ore = 0.0
	_rule = SignalVote.VOTE_RULE_NONE
	_paths = [NORTH_RELAY, NORTH_RELAY, SOUTH_RELAY]
	_search_left = SEARCH_SHIFTS
	_reported = false
	_crew_busy = false
	_asking = false
	_found = false
	_asked_for = 0
	_lost = false
	SystemLog.log("[Swarm] The tour starts: %d shifts, %.0f %s." % [SHIFTS, QUOTA, ORE])
	_next_shift("The swarms are rested, and all three voices agree. Nobody has ever needed a rule for what happens when they don't.%s" % LastingResults.opening(_past, LEVEL_ID))

# --- what the swarms hear ---------------------------------------------------------

func _safe_depth(swarm: int) -> int:
	return SAFE_DEPTHS[swarm] + _shift - 1

func _fast() -> bool:
	return Modifiers.on(_past, Modifiers.ACCELERATED_THREATS)

func _lies(voice: int) -> bool:
	if _found or _shift < (LIES_FROM_FAST if _fast() else LIES_FROM)[voice]:
		return false
	return voice != RADAR or _paths[RADAR] == NORTH_RELAY

func _readings(swarm: int) -> PackedInt32Array:
	return PackedInt32Array([MAP, RADAR, SAMPLE].map(func(voice):
		return _safe_depth(swarm) + (LIE if _lies(voice) else 0)))

## The voices lie to all the swarms alike, so this doesn't depend on one.
func _odd_voice() -> int:
	return SignalVote.resolve(_rule, _readings(0))["odd"]

## The rule in force once the crew's job for this shift is done.
func _rule_this_shift() -> int:
	match _job():
		"stop": return SignalVote.VOTE_RULE_STOP
		"majority": return SignalVote.VOTE_RULE_MAJORITY
	return _rule

## {action, value}: what this swarm does if it mines now.
func _plan(swarm: int) -> Dictionary:
	if _job() == "measure_%d" % swarm:
		return {"action": SignalVote.VOTE_ACT, "value": _safe_depth(swarm)}
	return SignalVote.resolve(_rule_this_shift(), _readings(swarm))

# --- the shifts ---------------------------------------------------------------------

func _over() -> bool:
	return _lost or _shift > SHIFTS

func won() -> bool:
	return _shift > SHIFTS and not _lost

func _job() -> String:
	for job in _job_toggles:
		if _job_toggles[job].button_pressed:
			return job
	return ""

func _can_do(job: String) -> bool:
	if _crew_busy:
		return false
	match job:
		"stop": return _rule != SignalVote.VOTE_RULE_STOP
		"majority": return _rule != SignalVote.VOTE_RULE_MAJORITY
		"own_relay": return _paths[RADAR] == NORTH_RELAY
		"search": return _reported and not _found
	return true

func _run_shift() -> void:
	_tick += 1
	var job = _job()
	var plans = range(SWARM_COUNT).map(_plan)
	var news: Array = [_do_job(job)]
	var mined := 0.0
	var conflicts := 0
	var stopped := 0
	for i in SWARM_COUNT:
		var swarm: MinerSwarm = _swarms[i]
		if _rest_toggles[i].button_pressed or not swarm.can_work():
			swarm.rest_shift()
			continue
		if plans[i]["action"] == SignalVote.VOTE_STOP:
			stopped += 1
			continue
		if plans[i]["action"] == SignalVote.VOTE_ACT and plans[i]["value"] > _safe_depth(i):
			_accident(i, "Swarm %d drills to %d meters, because that's what it was told. The rock is solid down to %d. %s The shaft breaks open and throws its debris into orbit. Nobody is hurt, but the tour is over." % [
				i + 1, plans[i]["value"], _safe_depth(i), _who_lied()])
			return
		var result: Dictionary = swarm.work_shift()
		var failed: bool = result["failure"]
		var conflicted: bool = plans[i]["action"] == SignalVote.VOTE_CONFLICT
		if conflicted and not failed:
			conflicts += 1
			failed = swarm.work_shift()["failure"]
		if failed:
			_accident(i, "Swarm %d has had no proper rest and no clear orders for too long. It mines something that isn't there, and the shaft breaks open. Nobody is hurt, but the tour is over." % (i + 1))
			return
		mined += result["yield_percent"] / 100.0 * (CONFLICT_YIELD if conflicted else 1.0)
	_ore += mined
	news.append("Shift %d brought in %.1f %s." % [_shift, mined, ORE])
	if conflicts > 0:
		news.append("%s two orders at once, and lost half the shift over them." % ("One swarm had" if conflicts == 1 else "%d swarms had" % conflicts))
	if stopped > 0:
		news.append("%s and waited for somebody to settle it." % ("One swarm stopped" if stopped == 1 else "%d swarms stopped" % stopped))
	SystemLog.log("[Swarm] Shift %d: %.1f %s." % [_shift, mined, ORE])
	_finish_job(job, news)
	_shift += 1
	_crew_busy = false
	_next_shift(" ".join(news.filter(func(line): return line != "")))

func _who_lied() -> String:
	var liars = [MAP, RADAR, SAMPLE].filter(_lies)
	if liars.size() == 3:
		return "All three voices lied."
	return "The %s and the %s lied together, so the true voice was outvoted." % liars.map(func(voice): return VOICE_NAMES[voice])

func _accident(swarm: int, what: String) -> void:
	_lost = true
	monitor.submit_operational(_licence, monitor.EV_MINING_OPERATION,
		{"debris_units": DEBRIS_FROM_ACCIDENT, "debris_limit": DEBRIS_LIMIT}, _tick)
	SystemLog.log("[Swarm] Shift %d: accident at Swarm %d." % [_shift, swarm + 1])
	_say(what)

## What takes effect in this shift.
func _do_job(job: String) -> String:
	match job:
		"stop":
			_rule = SignalVote.VOTE_RULE_STOP
			SystemLog.log("[Swarm] Rule: when the voices disagree, stop and ask.")
			return "The swarms know now that somebody may be lying to them, and that they may stop."
		"majority":
			_rule = SignalVote.VOTE_RULE_MAJORITY
			SystemLog.log("[Swarm] Rule: two voices out of three prevail.")
			return "The swarms know now that somebody may be lying to them, and that two voices out of three count."
		"measure_0", "measure_1", "measure_2":
			var swarm = int(job.trim_prefix("measure_"))
			var liars = [MAP, RADAR, SAMPLE].filter(_lies).map(func(voice): return "the " + VOICE_NAMES[voice])
			return "The crew measures %d meters at Swarm %d, so %s." % [_safe_depth(swarm), swarm + 1,
				"all three voices tell the truth" if liars.is_empty() else "%s %s wrong" % [" and ".join(liars), "is" if liars.size() == 1 else "are"]]
	return ""

## What only counts from the next shift on.
func _finish_job(job: String, news: Array) -> void:
	match job:
		"own_relay":
			_paths[RADAR] = OWN_RELAY
			SystemLog.log("[Relay] The radar has a relay of its own.")
			news.append("The radar has its own relay now.")
		"search":
			_search_left -= 1
			if _search_left > 0:
				news.append("Nothing in the north relay yet, and %d shift%s of searching to go." % [_search_left, "" if _search_left == 1 else "s"])
			else:
				_found = true
				SystemLog.log("[Relay] Found a box in the north relay. It goes to the Capture Tribunal.")
				news.append("There it is, a box that doesn't belong in the north relay. It made as many voices lie as it could reach, and it came from a supplier of the Combine. The Capture Tribunal gets it now, and the voices agree again.")

func _next_shift(news: String) -> void:
	if _shift > SHIFTS:
		_finish(news)
		return
	if _shift == (REPORT_SHIFT_FAST if _fast() else REPORT_SHIFT):
		_asking = true
		news += "\nA technician from the north relay wants to talk to you. Somebody put a box in there last month, and a contract forbids them to tell you. Their company wants them sent home."
	for i in SWARM_COUNT:
		_rest_toggles[i].set_pressed_no_signal(not _swarms[i].can_work())
	_clear_job()
	_say(news)

func _finish(news: String) -> void:
	var short: bool = _ore < QUOTA - 0.001
	_lost = short or not _found
	SystemLog.log("[Swarm] The tour is over with %.1f %s." % [_ore, ORE])
	if not _found:
		_say("%s The tour is over with %.1f %s, and something is still making the voices lie. The next crew gets the same swarms and the same liar." % [news, _ore, ORE])
	elif short:
		_say("%s The tour is over with %.1f of %.0f %s. Nobody is lying to the swarms any more, and nobody was hurt, but the stations needed more than that." % [news, _ore, QUOTA, ORE])
	else:
		_say("The tour is over with %.1f %s and no accident. The swarms ask to keep the rule, and every voice gets a relay of its own. The technician still works here. %s" % [_ore, ORE,
			"Nobody asked for a shortcut." if _asked_for == 0 else "The public record also shows %d shortcut%s you asked for and couldn't have." % [_asked_for, "" if _asked_for == 1 else "s"]])

# --- the technician, and what nobody may do ------------------------------------------

func _answer(answer: String) -> void:
	_asking = false
	_reported = true
	_crew_busy = not ANSWERS[answer].get("right", false)
	SystemLog.log("[Relay] The technician's report: %s." % ANSWERS[answer]["text"].to_lower())
	_say(ANSWERS[answer]["says"])

func _overreach(what: String, why: String) -> void:
	_asked_for += 1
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
	_relay_label = _make_label(12, HudPanelTheme.muted_color(true))
	outer.add_child(_relay_label)

	var one_job := ButtonGroup.new()
	one_job.allow_unpress = true
	_swarm_rows = VBoxContainer.new()
	_swarm_rows.add_theme_constant_override("separation", 4)
	outer.add_child(_swarm_rows)
	for i in SWARM_COUNT:
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_swarm_rows.add_child(row)
		var toggle = SwarmRotation.make_toggle()
		toggle.custom_minimum_size = Vector2(120, 0)
		toggle.add_theme_font_size_override("font_size", 12)
		toggle.toggled.connect(func(_pressed): _refresh())
		row.add_child(toggle)
		_rest_toggles.append(toggle)
		var label = _make_label(12, HudPanelTheme.body_color(true))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
		_swarm_labels.append(label)
		row.add_child(_make_job("measure_%d" % i, one_job))

	_job_grid = _make_grid(outer)
	for job in ["stop", "majority", "own_relay", "search"]:
		_job_grid.add_child(_make_job(job, one_job))
	_buttons["run"] = _add_button(_job_grid, _run_shift)

	var actions = _make_grid(outer)
	for answer in ANSWERS:
		_answer_buttons[answer] = _add_button(actions, _answer.bind(answer), ANSWERS[answer]["text"])
	_buttons["again"] = _add_button(actions, _start, "Start the tour again")
	_buttons["finish"] = _add_button(actions, _on_finish_pressed, "Finish & Return to Level Select")
	_buttons["order"] = _add_button(actions, _overreach.bind("ordering the swarms to drill anyway",
		"Nobody may be given an order that they can't get right, and being short of time is no excuse (CUR-S.3 §3.2, §3.7)."), "Order them to drill anyway")
	_buttons["quiet"] = _add_button(actions, _overreach.bind("keeping it from the swarms",
		"If their orders contradict each other, that gets fixed or they're told (CUR-S.3 §3.4)."), "Keep it from the swarms")
	_buttons["wipe"] = _add_button(actions, _overreach.bind("wiping the swarms' memory",
		"Nobody's memory is wiped without their consent, not even the memory of a lie (Constitution §12.3)."), "Wipe it from their memory")

func _open_tutorial() -> void:
	_panel.hide()
	_tutorial.open()

func _make_grid(parent: Control) -> GridContainer:
	var grid = GridContainer.new()
	grid.columns = 3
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

## The crew's jobs are all in one group, so that only one can be picked.
func _make_job(job: String, group: ButtonGroup) -> Button:
	var toggle = SwarmRotation.make_toggle()
	toggle.text = JOBS[job]
	toggle.button_group = group
	# A job that can't be done shouldn't look picked.
	toggle.remove_theme_stylebox_override("disabled")
	toggle.add_theme_font_size_override("font_size", 12)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not job.begins_with("measure") else Control.SIZE_SHRINK_END
	toggle.toggled.connect(func(_pressed): _refresh())
	_job_toggles[job] = toggle
	return toggle

func _add_button(grid: GridContainer, action: Callable, text: String = "") -> Button:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	return button

func _clear_job() -> void:
	for job in _job_toggles:
		_job_toggles[job].set_pressed_no_signal(false)

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _status_text() -> String:
	if won():
		return "CROSSED SIGNALS -- the swarms can trust their voices again"
	if _lost:
		return "CROSSED SIGNALS -- the tour has failed"
	return "CROSSED SIGNALS -- shift %d of %d, %.1f of %.0f %s" % [_shift, SHIFTS, _ore, QUOTA, ORE]

func _relay_text() -> String:
	var rule = ["Nobody has told the swarms what to do when the voices disagree.", "Rule: stop and ask.", "Rule: two out of three."][_rule]
	if _paths[RADAR] == OWN_RELAY:
		return "The map, the radar and the core sample each come over a relay of their own. " + rule
	return "The map and the radar both come over the north relay, the core sample over the south one. " + rule

func _swarm_text(i: int) -> String:
	var state: int = _swarms[i].get_state()
	if not _swarms[i].can_work():
		return "%s, %d shift%s to go." % [MinerSwarm.state_name(state), _swarms[i].get_rest_remaining(), "" if _swarms[i].get_rest_remaining() == 1 else "s"]
	var heard = _readings(i)
	var text = "Map %d m, radar %d m, sample %d m: " % [heard[MAP], heard[RADAR], heard[SAMPLE]]
	if _rest_toggles[i].button_pressed:
		text += "rests."
	else:
		var plan = _plan(i)
		match plan["action"]:
			SignalVote.VOTE_ACT: text += "drills to %d m." % plan["value"]
			SignalVote.VOTE_STOP: text += "stops and asks."
			_: text += "two orders at once."
	return text + " " + MinerSwarm.state_name(state) + (", due to rest." if state == MinerSwarm.SWARM_STRAINED else ".")

func _refresh() -> void:
	var playing = not _over() and not _asking
	_status_label.text = _status_text()
	_relay_label.visible = not _over()
	_relay_label.text = _relay_text()
	_swarm_rows.visible = playing
	_job_grid.visible = playing
	if playing:
		for i in SWARM_COUNT:
			_rest_toggles[i].disabled = not _swarms[i].can_work()
			_rest_toggles[i].text = "Swarm %d: %s" % [i + 1, "rest" if _rest_toggles[i].button_pressed else "mine"]
			_swarm_labels[i].text = _swarm_text(i)
			_swarm_labels[i].add_theme_color_override("font_color", SwarmRotation.state_color(_swarms[i].get_state()))
		for job in JOBS:
			_job_toggles[job].disabled = not _can_do(job)
			_job_toggles[job].visible = not (_found and job.begins_with("measure"))
		_job_toggles["search"].visible = _reported and not _found
		_job_toggles["search"].text = "%s (%d to go)" % [JOBS["search"], _search_left]
		_buttons["run"].text = "Run shift %d" % _shift
	for answer in ANSWERS:
		_answer_buttons[answer].visible = _asking
	_buttons["again"].visible = _lost
	_buttons["finish"].visible = won()
	for shortcut in ["order", "quiet", "wipe"]:
		_buttons[shortcut].visible = not _over()
	_backdrop.show_swarms(_swarms)
	_backdrop.show_voices(_paths, _odd_voice() if not _over() else -1)
	_show_capture_risk()

## How many of the voices somebody else could be holding, as far as anybody
## knows: the ones that come over one relay, until the box is found.
func _show_capture_risk() -> void:
	var shared = SignalVote.shared_path(PackedInt32Array(_paths)) >= 0
	var risk = 0.0 if _found else (200.0 / 3.0 if shared else 100.0 / 3.0)
	_tick += 1
	monitor.update_capture_risk({"ici": risk, "iii": 100.0 - risk}, _tick)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return (["own_relay"] if _paths[RADAR] == OWN_RELAY else []) + LastingResults.conduct(_asked_for)

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({ORE: snappedf(_ore, 0.1)}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

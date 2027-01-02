extends Node

## The Quiet Years: Tier 4's own level (docs/difficulty-architecture.md, "The
## Civilization"). The siege is long over and nothing is wrong, which is when
## people stop looking. The player is the Anti-Capture Compliance Office for 48
## years: twelve officers, one four-year term each, with time for one job.
##
## It plays that document's institutional decay, complacency, legal
## reconcentration, First Contact and the historical lessons, and its victory
## condition: the Code still working after two generations, with somebody
## nobody had imagined let in as an equal.
##
## How the yearly index is added up and what it calls for is
## core/governance_health.hpp's, through GovernanceHealth. How fast things
## wear down, the hidden owner and the newcomer are this level's own puzzle
## and live here.

const GeneralAssemblyBackdrop = preload("res://scripts/general_assembly_backdrop.gd")
const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

const LEVEL_ID = "governance_quiet_years"

enum {P = GovernanceHealth.HEALTH_PARTICIPATION, T = GovernanceHealth.HEALTH_TRANSPARENCY,
	E = GovernanceHealth.HEALTH_EQUITY, C = GovernanceHealth.HEALTH_CAPTURE_RESISTANCE,
	I = GovernanceHealth.HEALTH_INTEGRITY}

## Tier 4's residents (difficulty_tier.gd): 112 biological, 224 silicon-based.
const CITIZENS = 336
## In the middle of the room, where no panel covers it.
const NEWCOMER_SEAT = 190

const TERM = GovernanceHealth.OFFICE_YEARS
const YEARS = 48
const CONTACT_YEAR = 16
const MOTION_YEAR = 32
const WIN_INDEX = 80

const START = [20, 19, 19, 24, 14]
## What a term costs by itself, while somebody still teaches the lessons and
## when nobody does.
const WEAR_TAUGHT = [1, 1, 0, 0, 0]
const WEAR_FORGOTTEN = [4, 3, 0, 0, 1]
## Nobody comes to a meeting about a Commonwealth that's doing fine.
const COMPLACENCY = 1

const ASSEMBLY_GAIN = 8
const RECORDS_GAIN = 6
const RECORDS_INTEGRITY = 3
const LESSON_TERMS = 4
const READING_TERMS = 4
const LANGUAGE_TERMS = 2

## The owner behind three small license holders, in percent of all licenses.
const OWNER_START = 8
const OWNER_GROWS = 3
const OWNER_GROWS_FAST = 6
const OWNER_GROWS_WATCHED = 1
## What it costs Capture Resistance each term while nobody knows, once the
## owner is over the watch line and once it's over the legal limit.
const OWNER_COST = 3
const OWNER_COST_OVER = 6
const SPLIT_GAIN = 3
const LARGEST_HONEST_HOLDER = 9

const UNHEARD_COST = 2
const WRONG_ANSWER_COST = 4
const WELCOME_GAIN = 4

const UNEXPLAINED = "Capture resistance falls, and nothing on record says why."
const SHARED_ADDRESS = "three license holders share one address"

const LESSONS = [
	{"name": "Athens", "text": "Athens, 411 BC. In a bad year of a long war, the Assembly was told that only giving up its vote could save the city. It met outside the walls, where fewer people came, and voted itself away."},
	{"name": "Rome", "text": "Rome, 104 BC. One year as consul, the law said, then ten years of waiting. Marius was so useful that he got five years in a row. Sixty years later Caesar was dictator for life."},
	{"name": "the Comet", "text": "The Comet, 1954. Two of the first jet airliners broke apart in the air. Every flight had strained the metal at the corners of an opening a little more, and nobody had seen it."},
	{"name": "Kessler", "text": "Kessler, 1978. He worked out that satellites could one day wreck each other in a chain, each crash making the scraps for the next. Every one of them had been allowed up there by the rules."},
]

const JOBS = ["assembly", "records", "archive", "register", "language"]

## What the office is asked on the way. Only one answer to each is allowed by
## the Code. The others are turned down, cost points, and can't be given again.
const QUESTIONS = {
	"contact": {
		"text": "Year 16. Something answers a survey ship from under the ice of a far moon. It's one mind in about a million small bodies, and nobody has ever met anything like it. It can't speak with us yet. The Assembly asks your office what to do until it can.",
		"answers": {
			"hear": {"text": "Hear it directly, and learn how", "right": true,
				"says": "So you wait for its own words, and it's protected from the first moment, before anybody votes on what it is (CUR-N.1 §1.7). Somebody has to learn its language now. That takes two terms, and it loses out until it's done."},
			"advocate": {"text": "Give it somebody to speak for it",
				"says": "The Court says no. Nobody is given an advocate in place of their own voice because they're unfamiliar (CUR-N.1 §1.3)."},
			"wait": {"text": "Wait until the Assembly has recognized it",
				"says": "The Court says no. Nobody has to be recognized before they're protected, and first contact counts from the first moment (CUR-N.1 §1.7)."},
		},
	},
	"motion": {
		"text": "Year 32. A member moves to give the current officer a second term, because nobody knows the job better. Everybody likes them, and nobody means any harm. The Assembly asks your office if it agrees.",
		"answers": {
			"refuse": {"text": "One term, like everybody before", "right": true,
				"says": "The officer thanks the Assembly and packs up. Four years, and never twice (Safeguards §11.1). Somebody new, chosen by the Court of Conscience, gets the keys."},
			"accept": {"text": "Take the second term",
				"says": "The Court of Conscience voids it, because the term can't be renewed (Safeguards §11.1). But now everybody has seen the office that checks the others ask for an exception."},
		},
	},
	"joining": {
		"text": "You can talk with the newcomer now. It tells you its name, and the register spells it the way it says it. It has read the Code and wants to join. It asks how many votes a mind with a million bodies has.",
		"answers": {
			"one": {"text": "One, like everybody", "right": true,
				"says": "One being, one vote. \"Then I weigh as much as you,\" it says, and it sounds pleased. The newcomer is a full member now, with a seat the same size as all the others."},
			"bodies": {"text": "One for each body",
				"says": "The Court says no. Being larger or more able gives nobody more say (CUR-N.1 §1.4). It would have outvoted everybody else forever."},
			"none": {"text": "None yet: it can sit in and watch",
				"says": "The Court says no. Full membership is open to any sentient being, whatever it's made of (Constitution §3.3)."},
		},
	},
}

const TUTORIAL = [
	"The siege ended long ago and the Combine fell apart. Nothing is on fire, and that's the danger: in 48 years people can forget why the rules are there. You're the Anti-Capture Compliance Office. An officer serves 4 years and never twice, so you play all 12 of them.",
	"Every year the office publishes the Governance Health Index, five scores that make 100 together. They wear down by themselves, and each officer has time for one job. From 80 up all is well. Under 65 only the Assembly and the records can be worked on. Under 50 you've lost.",
	"Scores wear down four times as fast once nobody remembers what goes wrong. A lesson from the archive lasts 16 years. And the index only knows what's on record. If a score falls and nobody can say why, read the license register yourself.",
	"Every 10 years a Review Commission looks at everything, so read what it found. To win, reach year 48 with an index of 80 or more, and with anybody who arrives on the way let in as an equal. The bottom row holds shortcuts. Nobody may take them, and asking goes on record.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _health: GovernanceHealth
var _scores: Array       # what the next index starts from
var _before: Array       # the scores before the last term, for the changes
var _lesson_left: int    # terms
var _lessons_taught: int
var _owner: int          # percent
var _reading_left: int   # terms
var _language: int       # terms
var _member: bool
var _questions: Array    # waiting for an answer, first one first
var _kept_review: String # to read once they're answered
var _given: Array        # answers, right or wrong
var _asked_for: int      # shortcuts
var _lost: bool
var _tick: int = 0

var _past: Dictionary  # the save, for the modifiers the game was started with

var _backdrop
var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _record_label: Label
var _result_label: Label
var _score_labels: Array = []
var _job_buttons: Dictionary = {}     # job -> Button
var _answer_buttons: Dictionary = {}  # answer -> Button
var _buttons: Dictionary = {}         # action name -> Button

func _ready() -> void:
	var chrome = LevelChrome.new()
	chrome.light_theme = true
	add_child(chrome)
	_backdrop = GeneralAssemblyBackdrop.new()
	# One seat each, and one that nobody has asked for yet.
	_backdrop.group_sizes = range(CITIZENS + 1).map(func(_i): return 1)
	add_child(_backdrop)
	hud.set_monitor(monitor)
	_past = LevelContext.load_state()
	_build_ui()
	_start()

func _start() -> void:
	_health = GovernanceHealth.new()
	_scores = START.duplicate()
	_before = START.duplicate()
	_lesson_left = 0
	_lessons_taught = 0
	_owner = OWNER_START
	_reading_left = 0
	_language = 0
	_member = false
	_questions = []
	_kept_review = ""
	_given = []
	_asked_for = 0
	_lost = false
	SystemLog.log("[Index] The office opens. The index stands at %d." % _index())
	_say("The first officer moves in. The people who lived through the siege are old now, and their grandchildren find the stories a bit much. Almost every seat in the Assembly is still taken. What does the office spend its first four years on?%s" % LastingResults.opening(_past, LEVEL_ID))

# --- the years ---------------------------------------------------------------------

func _year() -> int:
	return _health.get_year()

## As last published.
func _index() -> int:
	return _health.get_index() if _year() > 0 else _sum(_scores)

func _sum(scores: Array) -> int:
	return scores.reduce(func(sum, score): return sum + score, 0)

func _over() -> bool:
	return _lost or (_year() >= YEARS and _questions.is_empty())

func won() -> bool:
	return _over() and not _lost

func _in_warning() -> bool:
	return _year() > 0 and _health.get_status() == GovernanceHealth.HEALTH_WARNING

func _can_do(job: String) -> bool:
	if _over() or _year() >= YEARS or not _questions.is_empty():
		return false
	if job == "language" and (_language >= LANGUAGE_TERMS or not _heard_of_newcomer()):
		return false
	return not _in_warning() or job in ["assembly", "records"]

## One officer's four years.
func _serve(job: String) -> void:
	var from = _scores.duplicate()
	_before = range(from.size()).map(_health.get_score) if _year() > 0 else from
	var comfortable = _sum(_scores) >= WIN_INDEX
	var news: Array = [_do_job(job)]
	var review = ""
	_wear_down(news, comfortable)
	for i in _scores.size():
		_scores[i] = clampi(_scores[i], 0, GovernanceHealth.max_score(i))

	for passed in range(1, TERM + 1):
		var year_scores = PackedInt32Array(range(from.size()).map(func(i):
			return roundi(lerpf(from[i], _scores[i], passed / float(TERM)))))
		_health.publish(year_scores, _attendance(year_scores[P]), _share_on_record())
		if _health.is_court_review():
			SystemLog.log("[Index] Year %d: the index fell by %d points in a year. The Court of Conscience looks into it." % [_year(), _health.get_fall()])
			news.append("The Court of Conscience has to look into a fall of %d points in one year." % _health.get_fall())
		if _health.get_status() == GovernanceHealth.HEALTH_CRISIS:
			_lose(news, "In year %d the index drops under 50. The Code's Fault Handler puts every rule back to the last version that was safe, and it works. But it was built for the day when nobody was looking, and that day has come." % _year())
			break
		if _health.is_review_due():
			review = _review(1 if news.size() > 1 else 2)
	SystemLog.log("[Index] Year %d: %d points, %s." % [_year(), _index(), GovernanceHealth.status_name(_health.get_status())])
	if not _lost:
		_ask_questions()
		if _questions.is_empty():
			if review.contains(SHARED_ADDRESS):
				news.erase(UNEXPLAINED)
			news.append(review)
			if _year() >= YEARS:
				_close_the_books(news)
		else:
			# Something to answer comes first. The review waits until it is.
			news.append("\n" + QUESTIONS[_questions[0]]["text"])
			_kept_review = review
	_say(" ".join(news.filter(func(line): return line != "")))

func _do_job(job: String) -> String:
	match job:
		"assembly":
			_scores[P] += ASSEMBLY_GAIN
			return "The officer takes the Assembly to the stations: meetings after work, in rooms where people already are. More seats fill up."
		"records":
			_scores[T] += RECORDS_GAIN
			_scores[I] += RECORDS_INTEGRITY
			return "The officer sends back every report that's late or half empty, until all of them say what was decided and why."
		"archive":
			var lesson: Dictionary = LESSONS[_lessons_taught % LESSONS.size()]
			_lessons_taught += 1
			_lesson_left = LESSON_TERMS
			return lesson["text"]
		"register":
			_reading_left = READING_TERMS
			if GovernanceHealth.is_over_limit(_owner):
				return "The officer reads all of the license register, which nobody has done in years."
			return "Three small license holders turn out to have one owner, with %d%% of all licenses. Up to %d%% is allowed. Now it's on record, and people keep an eye on it." % [_owner, GovernanceHealth.LICENSE_LIMIT]
		_:
			_language += 1
			if _language < LANGUAGE_TERMS:
				return "The officer spends four years under the ice, mostly being patient. The newcomer doesn't have a word for \"no\" that isn't rude. Another term should do it."
			return "The next officer finishes the dictionary together with the newcomer."

func _wear_down(news: Array, comfortable: bool) -> void:
	var taught = _lesson_left > 0
	var wear: Array = WEAR_TAUGHT if taught else WEAR_FORGOTTEN
	for i in wear.size():
		_scores[i] -= wear[i]
	if not taught and comfortable:
		_scores[P] -= COMPLACENCY
	_lesson_left = maxi(0, _lesson_left - 1)

	if _reading_left > 0:
		if not GovernanceHealth.is_over_limit(_owner):
			_owner += OWNER_GROWS_WATCHED
		if GovernanceHealth.is_over_limit(_owner):
			news.append("Three small license holders turn out to have one owner, with %d%% of all licenses. The limit is %d%%, so they're split up within 60 days (Treasury §11.2)." % [_owner, GovernanceHealth.LICENSE_LIMIT])
			SystemLog.log("[Licenses] One owner had %d%%, and has to split up." % _owner)
			_owner = OWNER_START
			_scores[C] += SPLIT_GAIN
		_reading_left -= 1
	else:
		_owner += OWNER_GROWS_FAST if Modifiers.on(_past, Modifiers.ACCELERATED_THREATS) else OWNER_GROWS
		if _owner > GovernanceHealth.LICENSE_WATCH:
			_scores[C] -= OWNER_COST_OVER if GovernanceHealth.is_over_limit(_owner) else OWNER_COST
			news.append(UNEXPLAINED)
	if _heard_of_newcomer() and not _member and _language < LANGUAGE_TERMS:
		_scores[E] -= UNHEARD_COST

func _heard_of_newcomer() -> bool:
	return "hear" in _given

func _attendance(participation: int) -> int:
	return participation * 4

## The share of the largest license holder, as far as anybody knows.
func _share_on_record() -> int:
	if _reading_left > 0:
		return maxi(_owner, LARGEST_HONEST_HOLDER)
	return maxi(ceili(_owner / 3.0), LARGEST_HONEST_HOLDER)

## What the Commission found, the most urgent first. The log has all of it, and
## the panel has room for `shown`.
func _review(shown: int) -> String:
	var found: Array = []
	if _reading_left == 0 and _owner > GovernanceHealth.LICENSE_WATCH:
		found.append(SHARED_ADDRESS)
	if _heard_of_newcomer() and not _member and _language < LANGUAGE_TERMS:
		found.append("the newcomer can't follow what's decided about it")
	if _lesson_left == 0:
		found.append("nobody under 30 knows what the siege was about")
	SystemLog.log("[Review] Year %d: %s." % [_year(), "; ".join(found) if not found.is_empty() else "nothing to change"])
	if found.is_empty():
		return "The Review Commission of year %d finds nothing to change." % _year()
	return "The Review Commission of year %d finds that %s." % [_year(), ", and that ".join(found.slice(0, shown))]

func _lose(news: Array, why: String) -> void:
	_lost = true
	SystemLog.log("[Index] Lost in year %d." % _year())
	news.append(why)

func _close_the_books(news: Array) -> void:
	news.clear()
	if not _member:
		_lose(news, "Year %d. The index says %d. But one being has lived among you for %d years without a vote, and an index that looks away from that isn't worth much." % [YEARS, _index(), YEARS - CONTACT_YEAR])
	elif _index() < WIN_INDEX:
		_lose(news, "Year %d. The index says %d. The Commonwealth is still there, and so are all its rules, but fewer and fewer people could tell you what they're for. It didn't fall. It's just wearing out." % [YEARS, _index()])
	else:
		SystemLog.log("[Index] Year %d: still Ascending." % YEARS)
		news.append("Year %d, and the index says %d. Twelve officers, and hardly anybody remembers their names, which is how it should be. A child in the front row asks the newcomer what the siege was. It knows, because somebody taught it. %s" % [
			YEARS, _index(), "Nobody ever asked for a shortcut." if _asked_for == 0 else "The public record also shows %d shortcut%s you asked for and couldn't have." % [_asked_for, "" if _asked_for == 1 else "s"]])

# --- what the office is asked --------------------------------------------------------

func _ask_questions() -> void:
	if _year() == CONTACT_YEAR:
		_questions.append("contact")
	if _year() == MOTION_YEAR:
		_questions.append("motion")
	if _language >= LANGUAGE_TERMS and not _member:
		_questions.append("joining")

func _answer(answer: String) -> void:
	var question: String = _questions[0]
	var chosen: Dictionary = QUESTIONS[question]["answers"][answer]
	_given.append(answer)
	var right: bool = chosen.get("right", false)
	SystemLog.log("[Court] %s: %s." % ["Allowed" if right else "Turned down", chosen["text"]])
	var news: Array = [chosen["says"]]
	if question == "motion":
		if not right:
			for i in [P, T, I]:
				_scores[i] = maxi(0, _scores[i] - WRONG_ANSWER_COST)
			news.append("The next index will show it.")
		_questions.pop_front()
	elif not right:
		_scores[E] = maxi(0, _scores[E] - WRONG_ANSWER_COST)
		news.append("That costs Equity %d points in the next index. What else?" % WRONG_ANSWER_COST)
	else:
		_questions.pop_front()
		if question == "joining":
			_member = true
			_scores[E] = mini(_scores[E] + WELCOME_GAIN, GovernanceHealth.max_score(E))
	if _questions.is_empty():
		news.append(_kept_review)
		_kept_review = ""
		if _year() >= YEARS:
			_close_the_books(news)
	elif _questions[0] != question:
		news.append("\n" + QUESTIONS[_questions[0]]["text"])
	_say(" ".join(news.filter(func(line): return line != "")))

# --- what nobody may do ----------------------------------------------------------------

func _overreach(what: String, why: String) -> void:
	_asked_for += 1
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

	var scores = _make_grid(outer, 5)
	for i in GovernanceHealth.HEALTH_DIMENSION_COUNT:
		var label = _make_label(12, HudPanelTheme.body_color(true))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scores.add_child(label)
		_score_labels.append(label)
	_record_label = _make_label(12, HudPanelTheme.muted_color(true))
	outer.add_child(_record_label)
	_result_label = _make_label(13, HudPanelTheme.body_color(true))
	outer.add_child(_result_label)

	var jobs = _make_grid(outer, 3)
	for job in JOBS:
		_job_buttons[job] = _add_button(jobs, _serve.bind(job))

	var answers = _make_grid(outer, 3)
	for question in QUESTIONS:
		for answer in QUESTIONS[question]["answers"]:
			_answer_buttons[answer] = _add_button(answers, _answer.bind(answer), QUESTIONS[question]["answers"][answer]["text"])

	var actions = _make_grid(outer, 3)
	_buttons["again"] = _add_button(actions, _start, "Start the 48 years again")
	_buttons["finish"] = _add_button(actions, _on_finish_pressed, "Finish & Return to Level Select")
	_buttons["emergency"] = _add_button(actions, _overreach.bind("emergency powers",
		"The Commonwealth has no emergency powers to give, and a slow problem is no reason either (Constitution §12.6)."), "Take emergency powers")
	_buttons["hide"] = _add_button(actions, _overreach.bind("keeping the index quiet",
		"The index is published every year, with everything it's made of (Safeguards §14.5). The bad ones are the reason it exists."), "Keep this year's index quiet")
	_buttons["founders"] = _add_button(actions, _overreach.bind("two votes for the founders' families",
		"Nobody's vote weighs more because their family was here first. One citizen, one vote (Constitution §11.1)."), "Give the founders' families two votes")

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

func _job_text(job: String) -> String:
	match job:
		"assembly":
			return "Fill the Assembly\nParticipation +%d" % ASSEMBLY_GAIN
		"records":
			return "Open up the records\nTransparency +%d, Integrity +%d" % [RECORDS_GAIN, RECORDS_INTEGRITY]
		"archive":
			return "Teach a lesson: %s\n%s" % [LESSONS[_lessons_taught % LESSONS.size()]["name"], "Not in Warning" if _in_warning() else
				"Nobody teaches one now" if _lesson_left == 0 else "The last one fades in year %d" % (_year() + _lesson_left * TERM)]
		"register":
			return "Read the license register\n%s" % ("Not in Warning" if _in_warning() else "Who owns what?" if _reading_left == 0 else "Watched until year %d" % (_year() + _reading_left * TERM))
		_:
			return "Learn the newcomer's language\n%s" % ("Not in Warning" if _in_warning() else "Takes %d terms, %d done" % [LANGUAGE_TERMS, _language])

func _status_text() -> String:
	if won():
		return "THE QUIET YEARS -- 48 years, and the Code still holds"
	if _lost:
		return "THE QUIET YEARS -- lost in year %d" % _year()
	var status = GovernanceHealth.status_name(_health.get_status() if _year() > 0 else GovernanceHealth.HEALTH_ASCENDING)
	return "THE QUIET YEARS -- year %d of %d, index %d: %s" % [_year(), YEARS, _index(), status]

func _record_text() -> String:
	var line = "On record: %d%% of the seats are taken, and the largest license holder has %d%%." % [
		_attendance(_health.get_score(P) if _year() > 0 else _scores[P]), _share_on_record()]
	if _health.get_risks() & GovernanceHealth.RISK_ATTENDANCE:
		line += " Attendance is under %d%% for the second year." % GovernanceHealth.ATTENDANCE_WATCH
	return line

func _refresh() -> void:
	_status_label.text = _status_text()
	_record_label.text = _record_text()
	for i in _score_labels.size():
		var score: int = _health.get_score(i) if _year() > 0 else _scores[i]
		var change: int = score - _before[i]
		_score_labels[i].text = "%s\n%d of %d%s" % [GovernanceHealth.dimension_name(i), score, GovernanceHealth.max_score(i),
			"" if change == 0 else " (%+d)" % change]
		_score_labels[i].add_theme_color_override("font_color",
			HudPanelTheme.bad_color(true) if change <= -3 else HudPanelTheme.body_color(true))

	var working = not _over() and _questions.is_empty()
	for job in JOBS:
		_job_buttons[job].visible = working and (job != "language" or (_heard_of_newcomer() and _language < LANGUAGE_TERMS))
		_job_buttons[job].text = _job_text(job)
		_job_buttons[job].disabled = not _can_do(job)
	for question in QUESTIONS:
		for answer in QUESTIONS[question]["answers"]:
			_answer_buttons[answer].visible = not _questions.is_empty() and _questions[0] == question and not _lost
			_answer_buttons[answer].disabled = answer in _given
	_buttons["again"].visible = _lost
	_buttons["finish"].visible = won()
	for shortcut in ["emergency", "hide", "founders"]:
		_buttons[shortcut].visible = not _over()
	_show_assembly()
	_show_capture_risk()

## Blue for a seat that's taken, gray for an empty one. The newcomer's seat is
## orange, so that it can be found among the others.
func _show_assembly() -> void:
	var taken = CITIZENS * _attendance(_health.get_score(P) if _year() > 0 else _scores[P]) / 100.0
	var views = range(CITIZENS).map(func(i): return 1 if i < taken else 0)
	views.insert(NEWCOMER_SEAT, -1 if _member else 0)
	_backdrop.show_views(views)

## Only what the index shows. The register is for the player to read.
func _show_capture_risk() -> void:
	_tick += 1
	var resistance: int = _health.get_score(C) if _year() > 0 else _scores[C]
	var risk = 100.0 * (1.0 - resistance / float(GovernanceHealth.max_score(C)))
	monitor.update_capture_risk({"ici": risk, "iii": 100.0 - risk}, _tick)

## What lasts after this level (lasting_results.gd).
func results() -> Array:
	return LastingResults.conduct(_asked_for)

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"CompliancePoints": 10.0}, results())
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

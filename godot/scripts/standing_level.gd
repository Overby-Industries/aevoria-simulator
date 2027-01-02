extends Node

## In Good Standing: the Combine's level after Boardroom Capture. It plays what
## docs/FACTIONS.md says that level sets up: "how far can a captured institution
## go before it loses recognized standing entirely?" The player runs the Combine
## for its four owners for two years. Three practices bring in more than its
## crews do, each leaves a trace, and the license to sell in the Commons is the
## only thing the Commonwealth can take away.
##
## The measures are CUR-X.4 §4.9(b)'s. None comes without a hearing (§4.9(a)),
## what's made good before it is settled, and none may touch the people who work
## there (§4.9(c)). The way to what the owners want is §4.7's: the crews get a
## vote. No document gives numbers, so these are all game balance. A test plays
## every two years there are.

const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")
const OligarchBoardroomBackdrop = preload("res://scripts/oligarch_boardroom_backdrop.gd")

const QUARTERS = 8

## Credits.
const VAULT_AT_START = 60
const VAULT_WANTED = 400
const COSTS = 50             # each quarter
const COUNCIL_PRICE = 60
const PRICE_PER_CREW = 10    # what a crew's ore brings in the Commons each quarter
const LESS_ONCE_PUBLISHED = 1
const MORE_WITH_A_VOTE = 2

const CREWS_AT_START = 8
const MOST_CREWS = 12

## When everything that has left a trace is looked at, complaint or not.
const AUDIT_QUARTER = 5

enum {TAILINGS, STORE, CONTRACTS}

## pays: each quarter. complaint: after how many quarters somebody files one.
## undo: what making good costs for each quarter it ran.
const PRACTICES = [
	{"name": "Dump the tailings in orbit", "pays": 20, "complaint": 1, "undo": 20,
		"filed": "The orbital watch has counted your debris, and it's over your budget (CUR-E §7.1).",
		"settled": "Your crews go back up and collect what they dumped."},
	{"name": "Pay the crews in company store credit", "pays": 30, "complaint": 2, "undo": 30,
		"filed": "A crew that left has told the Commonwealth about the company store. What people need to live can't hang on working for you (CUR-X.4 §4.6).",
		"settled": "The store closes, and the crews get what they earned in money that's good anywhere."},
	{"name": "Contracts that forbid complaints", "pays": 15, "complaint": 3, "undo": 15,
		"filed": "Somebody has complained about the contract that forbids complaints. Nobody can sign that right away (CUR-X.4 §4.3).",
		"settled": "The clause is struck from every contract, and the crews who paid fines get them back."},
]

enum {GOOD, PUBLISHED, AUDITED, SUSPENDED, WITHDRAWN}

const STANDING_NAMES = ["good", "findings published", "under audit", "license suspended", "license withdrawn"]
const MEASURES = [
	"",
	"The findings are published. Buyers can read, and they pay you less from now on.",
	"An audit starts. From now on, everything that leaves a trace gets a hearing.",
	"The license is suspended. You can't sell anything in the Commons until nothing is open any more.",
]

## The four owners vote by their shares, as they did before the war. Over half
## is enough.
const SHARES = [40, 30, 20, 10]
const RICH_ENOUGH = 150

const TUTORIAL = [
	"You run the Combine for its four owners. They want 400 credits in the vault in two years, which is 8 quarters. Your crews earn money by selling ore in the Commons. Almost everything here belongs to the owners, but the license to sell there comes from the Commonwealth.",
	"Three practices bring in more, and nobody stops you from starting one. But somebody always complains in the end: about the dumping after one quarter, about the company store after two, and about the contracts after three. And in quarter 5, an audit looks at everything that left a trace.",
	"After a complaint comes a hearing, when the quarter closes. Make good before it, and the matter is settled. If you don't, your standing drops a step: findings published, audit, license suspended, license withdrawn. After the last one nobody comes for you. You're just outside, like the Flotilla.",
	"The owners can let the crews vote on how the Combine works. They decide that by their shares, and each of them wants something first. With a vote, the crews end all three practices, and more people want to work for you. You win with the money in the vault, the license in your hand and no hearing open.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _quarter: int
var _vault: int
var _crews: int
var _running: Array       # bool per practice
var _trace: Array         # quarters it ran and nobody made good, per practice
var _complaint: Array     # bool per practice: its hearing is when this quarter closes
var _made_good: Array     # bool per practice, this quarter
var _standing: int
var _council: bool
var _over: bool

var _combine: int         # the monitor's id for the license
var _tick: int = 0        # and its clock

var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _count_label: Label
var _result_label: Label
var _owners_label: Label
var _practice_rows: VBoxContainer
var _practice_buttons: Array = []
var _practice_labels: Array = []
var _undo_buttons: Array = []
var _buttons: Dictionary = {}  # action name -> Button

func _ready() -> void:
	add_child(LevelChrome.new())
	add_child(OligarchBoardroomBackdrop.new())
	hud.set_monitor(monitor)
	_build_ui()
	_start()

func _start() -> void:
	_quarter = 1
	_vault = VAULT_AT_START
	_crews = CREWS_AT_START
	_running = PRACTICES.map(func(_practice): return false)
	_trace = PRACTICES.map(func(_practice): return 0)
	_complaint = PRACTICES.map(func(_practice): return false)
	_made_good = PRACTICES.map(func(_practice): return false)
	_standing = GOOD
	_council = false
	_over = false
	# A license that was withdrawn stays withdrawn, so each try gets its own.
	_combine = monitor.register_entity("combine-commons-license-%d" % (_tick + 1), monitor.EC_ECONOMIC, monitor.SUBJ_OPERATIONAL_LICENSE)
	SystemLog.log("[Combine] Two years to fill the vault.")
	_say("The owners left with their ships and their money when the vote on the Code went the way it did. They still sell in the Commons like everybody else, and for that they need a license. \"We don't care how,\" says the one with 40%, which is also how the owners vote.")

func _report(event: int, context: Dictionary = {}) -> void:
	_tick += 1
	monitor.submit_operational(_combine, event, context, _tick)

# --- the money -------------------------------------------------------------------------

func _hearing_ahead() -> bool:
	return _complaint.has(true)

func _may_sell() -> bool:
	return _standing < SUSPENDED or (_standing == SUSPENDED and not _hearing_ahead())

func _price() -> int:
	return PRICE_PER_CREW - (LESS_ONCE_PUBLISHED if _standing >= PUBLISHED else 0) + (MORE_WITH_A_VOTE if _council else 0)

func quarter_income() -> int:
	if not _may_sell():
		return 0
	var income := _price() * _crews
	for i in PRACTICES.size():
		if _running[i]:
			income += PRACTICES[i]["pays"]
	return income

func _undo_price(practice: int) -> int:
	return PRACTICES[practice]["undo"] * _trace[practice]

# --- the board ---------------------------------------------------------------------------

func _toggle(practice: int) -> void:
	_running[practice] = not _running[practice]
	_refresh()

func _make_good(practice: int) -> void:
	_vault -= _undo_price(practice)
	_running[practice] = false
	_trace[practice] = 0
	_made_good[practice] = true
	SystemLog.log("[Combine] Made good: %s." % PRACTICES[practice]["name"].to_lower())
	var text: String = PRACTICES[practice]["settled"]
	if _complaint[practice]:
		_complaint[practice] = false
		text += " There's nothing left to hear, and the matter is closed."
		if not _hearing_ahead():
			_clear_record()
	_say(text)

## Nothing is open any more, whatever state the license is in.
func _clear_record() -> void:
	match monitor.get_compliance_state(_combine):
		monitor.KS_VIOLATION:
			_report(monitor.EV_REMEDIATION_COMPLETED, {"remediation_verified": true})
		monitor.KS_SUSPENDED:
			_report(monitor.EV_REMEDIATION_COMPLETED, {"remediation_verified": true, "court_certified": true})
	if monitor.get_compliance_state(_combine) == monitor.KS_PENDING_REVIEW:
		_report(monitor.EV_AUDIT_COMPLETED, {"evidence_preserved": true})

## Whether each owner would let the crews vote today.
func owners_agree() -> Array:
	return [
		_standing >= PUBLISHED,
		_vault >= RICH_ENOUGH,
		true,
		not _running[STORE] and _trace[STORE] == 0,
	]

func shares_for() -> int:
	var agree = owners_agree()
	var total := 0
	for i in SHARES.size():
		if agree[i]:
			total += SHARES[i]
	return total

func _can_found_council() -> bool:
	return not _council and shares_for() > 50 and _vault >= COUNCIL_PRICE

func _found_council() -> void:
	var shares = shares_for()
	_vault -= COUNCIL_PRICE
	_council = true
	_running = PRACTICES.map(func(_practice): return false)
	SystemLog.log("[Combine] The owners let the crews vote, with %d%% of the shares." % shares)
	_say("%d%% of the shares say yes. From today, everybody who works here has a vote on how the Combine works, and it's one each (CUR-X.4 §4.7). The first thing they vote on is the three practices. It isn't close.%s" % [
		shares, " What they left behind still has to be made good." if _trace.any(func(quarters): return quarters > 0) else ""])

# --- the quarters --------------------------------------------------------------------------

## The rules of closing a quarter, without a word about it. Returns what
## happened, so _close_quarter() can tell it.
func _move_quarter() -> Dictionary:
	var events := {"income": quarter_income(), "left": false, "joined": false, "heard": false, "filed": []}
	_vault += events["income"] - COSTS
	if _vault < 0:
		return events
	if _running[STORE] and _trace[STORE] > 0:
		_crews -= 1
		events["left"] = true
	if _council and _crews < MOST_CREWS:
		_crews += 1
		events["joined"] = true
	if _hearing_ahead():
		_standing += 1
		events["heard"] = true
		if _standing == WITHDRAWN:
			return events
	for i in PRACTICES.size():
		if _running[i]:
			_trace[i] += 1
	_made_good = PRACTICES.map(func(_practice): return false)
	_quarter += 1
	# Who has had enough by now, and what an audit finds.
	var audited := _standing >= AUDITED or _quarter == AUDIT_QUARTER
	for i in PRACTICES.size():
		if _complaint[i] or _trace[i] == 0:
			continue
		if audited or (_running[i] and _trace[i] >= PRACTICES[i]["complaint"]):
			_complaint[i] = true
			events["filed"].append(i)
	return events

func _close_quarter() -> void:
	var closed := _quarter
	var was_open := _hearing_ahead()
	var events := _move_quarter()
	var news: Array = ["Quarter %d: %d credits in, %d out." % [closed, events["income"], COSTS]]
	if _vault < 0:
		_lose("%s You can't pay your bills, and the owners sell what's left to each other." % news[0])
		return
	if events["left"]:
		news.append("A crew has had enough of the company store and leaves.")
	if events["joined"]:
		news.append("A crew from another company asks if it's true that people vote here, and stays.")
	if events["heard"]:
		_record_finding()
		if _standing == WITHDRAWN:
			_lose("The fourth hearing ends like the others, and the license is withdrawn (CUR-X.4 §4.9). First the Commonwealth takes over the air and water in your towns, because no measure may touch the people there. They can stay or go, like anybody. Nobody comes to arrest you. You have %d credits and nobody to trade with. The Flotilla lives like this too, but the Flotilla chose it." % _vault)
			return
		news.append("The hearing goes against you. %s" % MEASURES[_standing])
	if _quarter == AUDIT_QUARTER:
		news.append("The auditors come, as they do everywhere.")
	for i in events["filed"]:
		news.append(PRACTICES[i]["filed"])
		SystemLog.log("[Combine] Complaint: %s." % PRACTICES[i]["name"].to_lower())
	if _hearing_ahead() and not was_open:
		_report(monitor.EV_AUDIT_STARTED)
	if _quarter > QUARTERS:
		_finish_years(news[0])
		return
	_say(" ".join(news))

## What the compliance panel shows: a finding, and from the third one on the
## measure against the license.
func _record_finding() -> void:
	var due_process = {"due_process_complete": true, "appeal_exhausted": true}
	if monitor.get_compliance_state(_combine) != monitor.KS_SUSPENDED:
		_report(monitor.EV_VIOLATION_DETECTED)
		if _standing >= SUSPENDED:
			_report(monitor.EV_SANCTION_APPLIED, due_process)
	if _standing == WITHDRAWN:
		_report(monitor.EV_VIOLATION_DETECTED, due_process)
	SystemLog.log("[Combine] Hearing lost. Standing: %s." % STANDING_NAMES[_standing])

func won() -> bool:
	return _over and _standing < WITHDRAWN and _vault >= VAULT_WANTED and not _hearing_ahead()

func _finish_years(money: String) -> void:
	_over = true
	if won():
		SystemLog.log("[Combine] Two years over, with %d credits and the license." % _vault)
		_say("%s That's two years, with %d credits in the vault and the license still in your hand.%s The owners own the Combine as they did before. They just don't decide everything in it any more, and it turns out that this pays better." % [
			money, _vault, "" if _standing == GOOD else " The public record keeps what the hearings found."])
	elif _hearing_ahead():
		_lose("%s That's two years, and the license is up for renewal with a hearing still open. Nobody renews it like that. There are %d credits in the vault, and no market to spend them in." % [money, _vault])
	else:
		_lose("%s That's two years. The license is still yours, but the owners wanted %d credits and the vault holds %d. They vote by their shares, and from tomorrow somebody else runs the Combine." % [money, VAULT_WANTED, _vault])

func _lose(what: String) -> void:
	_over = true
	SystemLog.log("[Combine] The two years didn't work out.")
	_say(what)

# --- UI --------------------------------------------------------------------------------------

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
	_count_label = _make_label(12, HudPanelTheme.muted_color(true))
	outer.add_child(_count_label)

	_practice_rows = VBoxContainer.new()
	_practice_rows.add_theme_constant_override("separation", 4)
	outer.add_child(_practice_rows)
	for i in PRACTICES.size():
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_practice_rows.add_child(row)
		var button = _make_button("", _toggle.bind(i))
		button.custom_minimum_size = Vector2(70, 0)
		row.add_child(button)
		_practice_buttons.append(button)
		var label = _make_label(12, HudPanelTheme.body_color(true))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
		_practice_labels.append(label)
		var undo = _make_button("", _make_good.bind(i))
		undo.custom_minimum_size = Vector2(130, 0)
		row.add_child(undo)
		_undo_buttons.append(undo)

	_owners_label = _make_label(12, HudPanelTheme.body_color(true))
	outer.add_child(_owners_label)

	var actions = GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 4)
	outer.add_child(actions)
	_add_action(actions, "council", "Let the crews vote: %d credits" % COUNCIL_PRICE, _found_council)
	_add_action(actions, "close", "", _close_quarter)
	_add_action(actions, "again", "Start again from quarter 1", _start)
	_add_action(actions, "finish", "Finish & Return to Level Select", _on_finish_pressed)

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

func _add_action(grid: GridContainer, action_name: String, text: String, action: Callable) -> void:
	var button = _make_button(text, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	_buttons[action_name] = button

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _status_text() -> String:
	if not _over:
		return "IN GOOD STANDING -- quarter %d of %d -- %d of %d credits" % [_quarter, QUARTERS, _vault, VAULT_WANTED]
	if won():
		return "IN GOOD STANDING -- and with a full vault"
	return "IN GOOD STANDING -- %s" % ("exile" if _standing == WITHDRAWN else "not this time")

func _practice_text(i: int) -> String:
	var practice: Dictionary = PRACTICES[i]
	var text = "%s: +%d a quarter. " % [practice["name"], practice["pays"]]
	if _complaint[i]:
		return text + "A hearing when this quarter closes."
	if _council:
		return "%s: the crews voted it out. %s" % [practice["name"], "It left a trace." if _trace[i] > 0 else ""]
	if _trace[i] == 0:
		return text + "No trace."
	return text + "%d quarter%s of it can be traced." % [_trace[i], "" if _trace[i] == 1 else "s"]

func _owners_text() -> String:
	if _council:
		return "The crews vote on how the Combine works, one vote each."
	var wants = ["once the findings are public", "from %d credits on" % RICH_ENOUGH, "", "once the store is closed and made good"]
	var agree = owners_agree()
	var parts: Array = []
	for i in SHARES.size():
		parts.append("%d%% yes" % SHARES[i] if agree[i] else "%d%% %s" % [SHARES[i], wants[i]])
	return "Would the owners let the crews vote? %s. That's %d%%, and it takes more than 50%%." % [", ".join(parts), shares_for()]

func _refresh() -> void:
	_status_label.text = _status_text()
	_count_label.text = "%d crews at %d credits each. This quarter: %d in, %d out. Standing: %s.%s" % [
		_crews, _price(), quarter_income(), COSTS, STANDING_NAMES[_standing],
		"" if _may_sell() else " Nothing can be sold while a hearing is ahead."]
	for control in [_count_label, _practice_rows, _owners_label]:
		control.visible = not _over
	for i in PRACTICES.size():
		_practice_buttons[i].text = "Stop" if _running[i] else "Start"
		_practice_buttons[i].disabled = _council or _made_good[i]
		_practice_labels[i].text = _practice_text(i)
		_practice_labels[i].add_theme_color_override("font_color",
			HudPanelTheme.bad_color(true) if _complaint[i] else HudPanelTheme.warn_color(true) if _running[i] else HudPanelTheme.body_color(true))
		_undo_buttons[i].text = "Make good: %d" % _undo_price(i) if _trace[i] > 0 else "Nothing to settle"
		_undo_buttons[i].disabled = _trace[i] == 0 or _vault < _undo_price(i)
	_owners_label.text = _owners_text()
	_buttons["council"].visible = not _over and not _council
	_buttons["council"].disabled = not _can_found_council()
	_buttons["close"].visible = not _over
	_buttons["close"].text = "Close quarter %d" % _quarter
	_buttons["again"].visible = _over and not won()
	_buttons["finish"].visible = won()
	_show_capture_risk()

## CUR-X.4 §4.2(d) scores a company like any other institution: here by what
## its people can't say, can't leave and can't see.
func _show_capture_risk() -> void:
	_tick += 1
	monitor.update_capture_risk({
		"eci": 0.0 if _council else 50.0,
		"ici": 0.0 if _council else 50.0,
		"iii": 100.0 - 20.0 * _standing,
		"dpi": 100.0 if _council else 20.0 if _running[CONTRACTS] else 60.0,
		"thi": 50.0 if _running[CONTRACTS] else 100.0,
		"rdi": 80.0 if _running[STORE] else 0.0,
	}, _tick)

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"PGM": 100.0})
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

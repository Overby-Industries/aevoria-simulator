extends Node

## Who Would Come: the Flotilla's level after The Long Drift. It plays the
## question docs/FACTIONS.md leaves open: "what does staying permanently
## unrecognized actually cost, leg after leg?" Nobody's jurisdiction reaches the
## Flotilla, so nobody rescues it, enforces its contracts or keeps a record. The
## only thing that stands in for all of that is who remembers it.
##
## On each of eight legs somebody calls. Helping for a price pays for air and
## parts. Helping for nothing means they come when one of the five ships breaks
## down, but only for two legs, because the Flotilla moves on. The way in to the
## Commonwealth is always open, and it ends the Flotilla.
##
## The callers come from README.md's Nomads (contracts, smuggled minds, stranded
## convoys). The numbers are game balance, and a test plays every route there is.

const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const LevelTutorial = preload("res://scripts/level_tutorial.gd")
const LongDriftBackdrop = preload("res://scripts/long_drift_backdrop.gd")

const AIR_AT_START = 70
const PARTS_AT_START = 2
const PGM_AT_START = 40

const AIR_PER_LEG = 15
const AIR_SAVED_BY_THE_MIND = 5
const AIR_TANK = 10          # what one purchase brings, for AIR_PRICE
const AIR_PRICE = 10
const PART_PRICE = 25
const PARTS_PER_REPAIR = 2

## How many legs later somebody who remembers you can still reach you.
const REACH = 2
## After this many calls unanswered, nobody answers yours.
const PASSES_TOO_MANY = 2

## Which ship breaks down on which leg. The engineers know it beforehand.
const BREAKDOWNS = {3: "the Magpie", 5: "the Long Spoon", 7: "the Second Wind"}

const CRATE = 3

## air, parts: what helping takes. remembers: whether asking for nothing means
## anything to them. Whoever doesn't is only ever asked for the price.
const CALLS = [
	{"who": "the miners' camp", "air": 10, "parts": 0, "price": 20, "remembers": true,
		"call": "A miners' camp on a rock without a name. Their air plant has stopped, and nobody else is near enough to hear them.",
		"helped": "You fill their tanks, and they keep asking what you want for it until they believe you.",
		"paid": "You fill their tanks, and they count out the money on a toolbox."},
	{"who": "the Combine's tug", "air": 0, "parts": 2, "price": 40, "remembers": false,
		"call": "A tug of the Combine, with a dead drive and a captain who wants it in writing. The Combine pays for favors, and it doesn't remember any.",
		"helped": "",
		"paid": "The drive starts. The captain pays, and has forgotten your name before the lock closes."},
	{"who": "the convoy", "air": 20, "parts": 0, "price": 40, "remembers": true,
		"call": "A Commonwealth convoy with 41 people, far off its course. Their rescue is on its way, nine days out. They have air for two.",
		"helped": "They ask where they can send their thanks. Nowhere, you say. They write down the names of your ships anyway.",
		"paid": "Their captain pays without a word about the price. It's the Commonwealth's money, and there will be a form."},
	{"who": "the mind from the crate", "air": 0, "parts": 0, "price": 60, "remembers": true,
		"call": "A broker of the Combine has put a sealed crate in your hold: 60 PGM when it's delivered, and no questions. Now something in it is asking you one. It's a silicon-based mind, sold as equipment, and it wants to know where it's going.",
		"helped": "You open the crate. In the Commonwealth nobody can own a mind. Out here there was nobody to say so but you. They've plotted courses for the Combine for years, and they know a shorter way to everywhere.",
		"paid": "You deliver the crate. The contract is the contract, and there's no court out here to ask about it. But crews talk."},
	{"who": "the smugglers", "air": 0, "parts": 1, "price": 20, "remembers": true,
		"call": "Two smugglers with one engine between them, and it's the wrong one. They'd rather not say what they're carrying.",
		"helped": "They give you a radio channel that isn't on any chart, and tell you to use it.",
		"paid": "They pay in coins from three places that don't exist any more, and it adds up."},
	{"who": "the Combine's outpost", "air": 20, "parts": 0, "price": 20, "remembers": false,
		"call": "An outpost of the Combine, two weeks behind on its air because somebody saved money. The people there didn't decide that.",
		"helped": "",
		"paid": "The company pays what it must, and the people at the lock say thank you when the camera turns away."},
	{"who": "the survey ship", "air": 0, "parts": 1, "price": 40, "remembers": true,
		"call": "A Commonwealth survey ship with a stuck antenna. It can hear everybody and nobody can hear it, except you, because you're close.",
		"helped": "The antenna turns. The first thing they send is a question: does anybody ever come for you?",
		"paid": "The antenna turns. The first thing they send is your receipt."},
	{"who": "the family", "air": 20, "parts": 0, "price": 30, "remembers": true,
		"call": "A family ship, four grown-ups and eleven children, flying like you do, only alone. They have air for a day, and what they have to pay with is on the table before you ask.",
		"helped": "They can never pay you back, because this is your last leg. They fly behind you, where the children can see your lights.",
		"paid": "They pay, and it's most of what they have. They fly behind you, where the children can see your lights."},
]

enum {FLYING, ARRIVED, STRANDED, FOUND}

const TUTORIAL = [
	"You lead the Nomad Flotilla: five ships, and a winter port eight legs away. The two panels above stay empty all the way, because they only show who belongs to somebody. Nobody can take anything from you out here. Nobody comes when you call, either.",
	"On every leg, somebody calls you. If you help, you can ask for money or for nothing. Money buys air and parts. Who got your help for nothing remembers it. You can also fly past, but word gets around: after two times, nobody answers your own calls any more.",
	"Your engineers know that a ship will break down on legs 3, 5 and 7. You can fix it with 2 parts. Or you call somebody who remembers you, and then you're even. They can only reach you for two more legs after you've helped them, because you keep moving.",
	"Every leg takes 15 air. The Commonwealth would come for you at any time and ask for no money. But then you've been found, and you're one of them. You win by bringing all five ships to port on your own.",
]

@onready var monitor: CURComplianceMonitor = $CURComplianceMonitor
@onready var hud = $CurHud

var _leg: int             # 1 to 8
var _air: int
var _parts: int
var _pgm: int
var _answered: bool       # this leg's call
var _broken: bool         # this leg's ship, until it's fixed
var _friends: Array       # legs on which somebody was helped for nothing, oldest first
var _passes: int
var _mind: bool           # the mind from the crate flies with you
var _asked: bool          # one press short of calling the Commonwealth
var _ending: int
var _tick: int = 0

var _tutorial
var _panel: PanelContainer
var _status_label: Label
var _supplies_label: Label
var _result_label: Label
var _friends_label: Label
var _ship_label: Label
var _buttons: Dictionary = {}  # action name -> Button

func _ready() -> void:
	add_child(LevelChrome.new())
	add_child(LongDriftBackdrop.new())
	hud.set_monitor(monitor)
	_build_ui()
	_start()

func _start() -> void:
	_leg = 0
	_air = AIR_AT_START
	_parts = PARTS_AT_START
	_pgm = PGM_AT_START
	_friends = []
	_passes = 0
	_mind = false
	_ending = FLYING
	SystemLog.log("[Flotilla] Five ships leave. Nobody writes it down.")
	_arrive()
	_say("Eight legs to the winter port. " + CALLS[0]["call"])

# --- the rules -----------------------------------------------------------------------

func _arrive() -> void:
	_leg += 1
	_answered = false
	_asked = false
	_broken = BREAKDOWNS.has(_leg)
	# Whoever was helped longer ago than that can't reach you any more.
	_friends = _friends.filter(func(leg): return _leg - leg <= REACH)

func _call() -> Dictionary:
	return CALLS[_leg - 1]

func air_per_leg() -> int:
	return AIR_PER_LEG - (AIR_SAVED_BY_THE_MIND if _mind else 0)

func _can_help() -> bool:
	return not _answered and _air >= _call()["air"] and _parts >= _call()["parts"]

func _help(for_money: bool) -> void:
	_answered = true
	_air -= _call()["air"]
	_parts -= _call()["parts"]
	if not for_money:
		_friends.append(_leg)
		_mind = _mind or _leg == CRATE + 1
		return
	_pgm += _call()["price"]
	# Delivering somebody gets around like flying past somebody.
	if _leg == CRATE + 1:
		_passes += 1

func _pass_by() -> void:
	_answered = true
	_passes += 1

## Who comes if you call now: the one who can't reach you much longer, and never
## the one you're just helping. 0 is nobody.
func _who_comes() -> int:
	if _passes >= PASSES_TOO_MANY:
		return 0
	for leg in _friends:
		if leg < _leg:
			return leg
	return 0

func _fix_with_parts() -> void:
	_parts -= PARTS_PER_REPAIR
	_broken = false

func _call_a_friend() -> void:
	_friends.erase(_who_comes())
	_broken = false

func _buy_air() -> void:
	_pgm -= AIR_PRICE
	_air += AIR_TANK

func _buy_part() -> void:
	_pgm -= PART_PRICE
	_parts += 1

func _can_fly() -> bool:
	return _answered and not _broken and _air >= air_per_leg()

func _fly_on() -> void:
	_air -= air_per_leg()
	if _leg == CALLS.size():
		_ending = ARRIVED
	else:
		_arrive()

## Nothing left to do that gets all five ships off this leg.
func stranded() -> bool:
	if not _answered:
		return false
	var money := _pgm
	if _broken and _who_comes() == 0:
		money -= maxi(0, PARTS_PER_REPAIR - _parts) * PART_PRICE
	money -= ceili(maxi(0, air_per_leg() - _air) / float(AIR_TANK)) * AIR_PRICE
	return money < 0

func won() -> bool:
	return _ending == ARRIVED

# --- what the buttons do --------------------------------------------------------------

func _on_help(for_money: bool) -> void:
	_help(for_money)
	if _leg == CRATE + 1:
		SystemLog.log("[Flotilla] Leg %d: %s." % [_leg, "delivered the crate" if for_money else "opened the crate"])
	else:
		SystemLog.log("[Flotilla] Leg %d: helped %s, %s." % [_leg, _call()["who"], "for %d PGM" % _call()["price"] if for_money else "for nothing"])
	_tell(_call()["paid" if for_money else "helped"])

func _on_pass() -> void:
	_pass_by()
	SystemLog.log("[Flotilla] Leg %d: flew past %s." % [_leg, _call()["who"]])
	_tell("You fly past. Somebody else gets there in time, and tells everybody who didn't."
		if _passes < PASSES_TOO_MANY else
		"You fly past again. Now everybody out here knows that about you, and nobody will answer when you call.")

func _on_fix() -> void:
	_fix_with_parts()
	_tell("Your engineers are done by morning, and %s flies again." % BREAKDOWNS[_leg])

func _on_call_friend() -> void:
	var who: String = CALLS[_who_comes() - 1]["who"]
	_call_a_friend()
	SystemLog.log("[Flotilla] Leg %d: %s came." % [_leg, who])
	_tell("You call, and somebody comes: %s. They stay until %s flies again and don't want anything for it. Now you're even." % [who, BREAKDOWNS[_leg]])

func _on_buy(what: Callable) -> void:
	what.call()
	if stranded():
		_tell(_result_label.text)
	else:
		_refresh()

func _on_fly() -> void:
	_fly_on()
	if _ending == ARRIVED:
		SystemLog.log("[Flotilla] Winter port. All five ships.")
		_say(_arrival())
		return
	var news: String = _call()["call"]
	if _broken:
		news = "%s has broken down, as your engineers said. %s" % [_capital(BREAKDOWNS[_leg]), news]
	_say(news)

func _tell(text: String) -> void:
	if stranded():
		_ending = STRANDED
		SystemLog.log("[Flotilla] Stranded on leg %d." % _leg)
		text += " But now you can't get all five ships off this leg, with %d air, %d parts and %d PGM. You call on every channel you know, and nobody's coming. %s" % [
			_air, _parts, _pgm, "They've heard how you answer." if _passes >= PASSES_TOO_MANY else "Nobody near enough owes you anything."]
	_say(text)

func _arrival() -> String:
	var text := "The winter port, and all five ships. Nobody writes it down, so you tell each other."
	if _mind:
		text += " The mind from the crate picks a name here, and doesn't say what it was before."
	if _friends.has(CALLS.size()):
		text += " The family's ship comes in behind you. Next year there are six of you."
	return text + (" You never flew past anybody, and they know that out here." if _passes == 0 else " Somebody at the bar remembers who you flew past.") + " That's all the protection there is for people who belong to nobody: somebody has to remember them."

func _on_call_commonwealth() -> void:
	if not _asked:
		_asked = true
		_say("The Commonwealth would be here tomorrow, whoever you are. But it can't help somebody it can't find. Once it has found you, you're inside its law, with everything that protects and everything it asks. There's no way to be outside again on the day after. Press once more if that's what you want.")
		return
	_ending = FOUND
	_tick += 1
	var flotilla = monitor.register_entity("nomad-flotilla-%d" % _tick, monitor.EC_CIVIC, monitor.SUBJ_INFRASTRUCTURE, "Nomad Flotilla")
	monitor.submit_operational(flotilla, monitor.EV_CERTIFICATION_GRANTED, {"rights_certified": true}, _tick)
	SystemLog.log("[Flotilla] Registered. That's the first time anybody has written it down.")
	_say("They come in the morning with air, parts and a doctor, and there's no bill. Everybody on your ships gets a vote, and it counts as much as anybody's. Look at the panels: you're on them now. Everybody is safe, and there's no Flotilla any more.")

## The panels above can't forget anybody they've shown, so after that the whole
## level starts over.
func _on_again() -> void:
	if _ending == FOUND and get_tree().current_scene == self:
		get_tree().reload_current_scene()
	else:
		_start()

static func _capital(text: String) -> String:
	return text[0].to_upper() + text.substr(1)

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
	_supplies_label = _make_label(12, HudPanelTheme.muted_color(true))
	outer.add_child(_supplies_label)
	_friends_label = _make_label(12, HudPanelTheme.body_color(true))
	outer.add_child(_friends_label)
	_ship_label = _make_label(12, HudPanelTheme.body_color(true))
	outer.add_child(_ship_label)

	var actions = GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 4)
	outer.add_child(actions)
	_add_action(actions, "give", _on_help.bind(false))
	_add_action(actions, "sell", _on_help.bind(true))
	_add_action(actions, "fix", _on_fix)
	_add_action(actions, "friend", _on_call_friend)
	_add_action(actions, "air", _on_buy.bind(_buy_air))
	_add_action(actions, "part", _on_buy.bind(_buy_part))
	_add_action(actions, "pass", _on_pass)
	_add_action(actions, "fly", _on_fly)
	_add_action(actions, "commonwealth", _on_call_commonwealth)
	_add_action(actions, "again", _on_again)
	_add_action(actions, "finish", _on_finish_pressed)
	_buttons["air"].text = "Buy %d air: %d PGM" % [AIR_TANK, AIR_PRICE]
	_buttons["part"].text = "Buy a part: %d PGM" % PART_PRICE
	_buttons["pass"].text = "Fly past them"
	_buttons["again"].text = "Start again from leg 1"
	_buttons["finish"].text = "Finish & Return to Level Select"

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

func _add_action(grid: GridContainer, action_name: String, action: Callable) -> void:
	var button = _make_button("", action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(button)
	_buttons[action_name] = button

func _say(text: String) -> void:
	_result_label.text = text
	_refresh()

func _status_text() -> String:
	match _ending:
		ARRIVED:
			return "WHO WOULD COME -- winter port, all five ships"
		STRANDED:
			return "WHO WOULD COME -- stranded on leg %d" % _leg
		FOUND:
			return "WHO WOULD COME -- found"
	return "WHO WOULD COME -- leg %d of %d" % [_leg, CALLS.size()]

func _friends_text() -> String:
	if _passes >= PASSES_TOO_MANY:
		return "Who would come if you called? Nobody, since you flew past too often."
	var names: Array = []
	for leg in _friends:
		var more: int = REACH - (_leg - leg)
		names.append("%s (%s)" % [CALLS[leg - 1]["who"], "this leg only" if more == 0 else "until leg %d" % (leg + REACH)])
	var text = "Who would come if you called? %s." % (", ".join(names) if names else "Nobody")
	return text + (" One more call unanswered, and that's over." if _passes == PASSES_TOO_MANY - 1 else "")

func _ship_text() -> String:
	if _broken:
		return "%s can't fly until somebody fixes it." % _capital(BREAKDOWNS[_leg])
	for leg in BREAKDOWNS:
		if leg > _leg:
			return "All five ships fly. The next breakdown is on leg %d." % leg
	return "All five ships fly, and they should hold until the port."

func _takes(call: Dictionary) -> String:
	if call["air"] > 0:
		return " (takes %d air)" % call["air"]
	return " (takes %d part%s)" % [call["parts"], "" if call["parts"] == 1 else "s"] if call["parts"] > 0 else ""

func _refresh() -> void:
	var call := _call()
	var flying := _ending == FLYING
	var crate := _leg == CRATE + 1
	_status_label.text = _status_text()
	_supplies_label.text = "%d air, %d part%s, %d PGM. Every leg takes %d air." % [_air, _parts, "" if _parts == 1 else "s", _pgm, air_per_leg()]
	_friends_label.text = _friends_text()
	_ship_label.text = _ship_text()
	_ship_label.add_theme_color_override("font_color", HudPanelTheme.bad_color(true) if _broken else HudPanelTheme.body_color(true))
	for label in [_supplies_label, _friends_label, _ship_label]:
		label.visible = flying

	_buttons["give"].text = "Let them out" if crate else "Help, and ask for nothing" + _takes(call)
	_buttons["sell"].text = "Deliver the crate: %d PGM" % call["price"] if crate else "Help for %d PGM%s" % [call["price"], _takes(call)]
	_buttons["give"].visible = flying and not _answered and call["remembers"]
	_buttons["sell"].visible = flying and not _answered
	_buttons["pass"].visible = flying and not _answered and not crate
	for action in ["give", "sell"]:
		_buttons[action].disabled = not _can_help()
	_buttons["fix"].text = "Fix it yourselves: %d parts" % PARTS_PER_REPAIR
	_buttons["fix"].visible = flying and _broken
	_buttons["fix"].disabled = _parts < PARTS_PER_REPAIR
	_buttons["friend"].text = "Call %s" % CALLS[_who_comes() - 1]["who"] if _who_comes() > 0 else "Call for help: nobody would come"
	_buttons["friend"].visible = flying and _broken
	_buttons["friend"].disabled = _who_comes() == 0
	_buttons["air"].visible = flying
	_buttons["air"].disabled = _pgm < AIR_PRICE
	_buttons["part"].visible = flying
	_buttons["part"].disabled = _pgm < PART_PRICE
	_buttons["fly"].text = "Fly on: %d air" % air_per_leg()
	_buttons["fly"].visible = flying
	_buttons["fly"].disabled = not _can_fly()
	_buttons["commonwealth"].text = "Yes, let them find us" if _asked else "Call the Commonwealth"
	_buttons["commonwealth"].visible = flying or _ending == STRANDED
	_buttons["again"].visible = _ending in [STRANDED, FOUND]
	_buttons["finish"].visible = won()

func _on_finish_pressed() -> void:
	LevelContext.finish_current_level({"PGM": 100.0})
	get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn")

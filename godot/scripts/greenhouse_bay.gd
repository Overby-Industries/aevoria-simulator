extends "res://scripts/farm/greenhouse.gd"

## Greenhouse Bay: Aevoria Space Station Farming's bay (farm/greenhouse.gd)
## as a room on the faction's station. The faction's banked H2O fills its
## tank, every harvest is banked as Food and completes the level, and the
## farm is kept in the faction's save. What came over from the farming game
## and what stayed behind is in docs/GREENHOUSE.md.
##
## The farm's clock only runs while you're in the room. Leave, and it waits.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const Supplies = preload("res://scripts/greenhouse_supplies.gd")

const WATER_STEP := 10.0         # H2O for one press of the smaller button
const LOW_TANK := 0.05           # share of the tank below which the crew asks for water before anything else
const SAVE_SECONDS := 5.0

## Off in the tests, which must not touch a player's save: the state then
## stays in `state`.
var use_save := true
var state := {}

var _commons_label: Label
var _draw_button: Button
var _fill_button: Button
var _welcome: Control
var _since_save := 0.0

func _ready() -> void:
	if use_save:
		state = FactionHomeBase.load_state(_faction_id())
	var first_visit = not Supplies.has_bay(state)
	var chrome = LevelChrome.new()
	chrome.show_vci = false
	chrome.light_theme = true      # the glass panels can't be read against the window and the pale deck
	add_child(chrome)
	# The panel on the left is longer here than in the training, so the crew
	# member stands a little further in, clear of it.
	astronaut_pos = Vector3(-1.5, 0.0, 1.6)
	super()
	bay.day_changed.connect(func(_day): Supplies.recycle(bay))
	_toast.position.y = 165      # under the cycle readout
	if first_visit:
		_show_welcome()

func _exit_tree() -> void:
	_save()
	super()

func _process(delta: float) -> void:
	super(delta)
	_since_save += delta
	if _since_save >= SAVE_SECONDS:
		_save()

func _open_bay() -> FarmBay:
	return Supplies.open_bay(state)

## "" when the scene is opened directly, like level_chrome.gd's own fallback.
func _faction_id() -> String:
	return LevelContext.current_faction_id if LevelContext.current_faction_id != "" else LevelCatalog.AEVORIA_COMMONWEALTH

# ---- supplies ----

## Changes the faction's save, with `change` given the state to work on. The
## farm goes into the same write, so the two can't come apart. Reading it
## first keeps what other code saved meanwhile (a supply cycle, say).
func _update_save(change: Callable) -> void:
	if use_save:
		state = FactionHomeBase.load_state(_faction_id())
	change.call()
	Supplies.keep_bay(state, bay)
	if use_save:
		FactionHomeBase.save_state(state)
	_since_save = 0.0

func _save() -> void:
	_update_save(func(): pass)

func action_draw_water(amount: float) -> float:
	var moved = [0.0]
	_update_save(func(): moved[0] = Supplies.draw_water(state, bay, amount))
	if moved[0] > 0.0:
		_say("Added %.0f H2O to the tank" % moved[0])
	_refresh_hud()
	return moved[0]

func _harvest_text(harvest: Dictionary) -> String:
	var food = [0.0]
	_update_save(func():
		food[0] = Supplies.bank_harvest(state, bay, harvest)
		var level = LevelContext.current_level_id
		if level != "" and not state["completed_levels"].has(level):
			state["completed_levels"].append(level))
	return "%s: %s Food for the Commons" % [super(harvest), FactionHomeBase.amount_text(food[0])]

# ---- the HUD ----

func _build_hud() -> void:
	super()
	_left_box.add_child(HSeparator.new())
	_label(_left_box, "From the Commons", 12, COL_LABEL)
	_commons_label = _label(_left_box, "")
	var water = HBoxContainer.new()
	_left_box.add_child(water)
	_draw_button = _button(water, "Add %.0f H2O" % WATER_STEP, func(): action_draw_water(WATER_STEP))
	_fill_button = _button(water, "Fill the tank", func(): action_draw_water(INF))
	for button in [_draw_button, _fill_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_left_box.add_child(HSeparator.new())
	# The bay is a room inside the Hangar Deck and has a card of its own on
	# Level Select, so there are two ways back.
	_button(_left_box, "Back to Hangar Deck", func(): get_tree().change_scene_to_file("res://scenes/MainHangarDeck.tscn"))
	_button(_left_box, "Back to Level Select", func(): get_tree().change_scene_to_file("res://scenes/LevelSelect.tscn"))

func _refresh_hud() -> void:
	super()
	if _commons_label == null:
		return
	var banked = float(state["resources"].get("H2O", 0.0))
	var full: bool = bay.get_setting("tank_l") >= bay.get_setting("tank_capacity_l")
	_commons_label.text = "H2O %s     Food %s" % [FactionHomeBase.amount_text(banked), FactionHomeBase.amount_text(float(state["resources"].get("Food", 0.0)))]
	for button in [_draw_button, _fill_button]:
		button.disabled = banked <= 0.0 or full
		button.tooltip_text = "The tank is full." if full else ("No H2O banked. Mine a comet for more." if banked <= 0.0 else "1 H2O is 1 litre in the tank.")

## The crew's first concern: nothing grows for long on a dry tank.
func urgent_notes() -> Array:
	if bay.get_setting("tank_l") >= LOW_TANK * float(bay.get_setting("tank_capacity_l")):
		return []
	if float(state["resources"].get("H2O", 0.0)) > 0.0:
		return [{"key": "tank", "text": "The water tank is nearly empty. Press Add H2O on the left to bring some in from the Commons."}]
	return [{"key": "tank", "text": "The water tank is nearly empty, and the Commons has no H2O left. We need to mine a comet."}]

## The crew keeps quiet while the welcome is up.
func voice_held() -> bool:
	return _welcome != null

## On a faction's first visit, offers the training. The clock waits for it.
func _show_welcome() -> void:
	bay.paused = true
	_welcome = ColorRect.new()
	_welcome.color = Color(0, 0, 0, 0.55)
	_welcome.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.add_child(_welcome)
	var centre = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_welcome.add_child(centre)
	var box = _panel(centre)
	_label(box, "FIRST TIME IN THE GREENHOUSE?", 16, COL_AMBER)
	var text = _label(box, "The crew can show you how to sow, water and harvest. It takes about two minutes, in a practice bay that doesn't touch your supplies.")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(440, 0)
	var row = HBoxContainer.new()
	box.add_child(row)
	_button(row, "Start the training", func(): get_tree().change_scene_to_file(TRAINING_SCENE))
	_button(row, "Skip it", close_welcome)

func close_welcome() -> void:
	_welcome.queue_free()
	_welcome = null
	bay.paused = false

extends CanvasLayer

## The New Game window on Level Select: choose a difficulty tier, read what it
## starts with, start. If there's a saved game it asks once more before
## replacing it. It only reports the choice; level_select.gd writes the save.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

signal picked(tier: int, modifiers: Array)

## Set both before add_child().
var tier: int = 0
var replaces_save: bool = false

var _confirming: bool = false
var _tier_buttons: Array = []
var _modifier_buttons: Dictionary = {}  # modifier -> Button
var _detail: Label
var _start_button: Button
var _back_button: Button

func _ready() -> void:
	layer = 10  # above every docked HUD panel

	# Dims the screen behind and keeps clicks from reaching it.
	var shade = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)

	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.theme_type_variation = "AevoriaPanel"
	center.add_child(panel)
	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	panel.add_child(outer)

	outer.add_child(_make_label("NEW GAME", 16))
	outer.add_child(_make_label("Choose where the Commonwealth's story starts.", 13))
	for i in DifficultyTier.TIERS.size():
		var button = _make_button(DifficultyTier.title(i), _select.bind(i))
		button.toggle_mode = true
		_tier_buttons.append(button)
		outer.add_child(button)
	outer.add_child(HSeparator.new())
	_detail = _make_label("", 13)
	# Room for the longest tier, so the window doesn't jump between them. Wide,
	# because every modifier that's on adds a line and the game is 720 high.
	_detail.custom_minimum_size = Vector2(640, 190)
	outer.add_child(_detail)

	outer.add_child(_make_label("Make it harder:", 13))
	var modifier_grid = GridContainer.new()
	modifier_grid.columns = 4
	outer.add_child(modifier_grid)
	for modifier in Modifiers.ALL:
		var button = _make_button(Modifiers.ALL[modifier]["name"], func(): _select(tier))
		button.toggle_mode = true
		button.tooltip_text = Modifiers.ALL[modifier]["effect"]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_modifier_buttons[modifier] = button
		modifier_grid.add_child(button)

	var row = HBoxContainer.new()
	outer.add_child(row)
	_start_button = _make_button("", _on_start)
	_back_button = _make_button("", _on_back)
	for button in [_start_button, _back_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	_refresh()

func _modifiers() -> Array:
	return _modifier_buttons.keys().filter(func(modifier):
		return _modifier_buttons[modifier].button_pressed and DifficultyTier.modifier_applies(modifier, tier))

func _select(new_tier: int) -> void:
	tier = new_tier
	_confirming = false
	_refresh()

func _on_start() -> void:
	if replaces_save and not _confirming:
		_confirming = true
		_refresh()
		return
	picked.emit(tier, _modifiers())

func _on_back() -> void:
	if _confirming:
		_confirming = false
		_refresh()
		return
	queue_free()

func _refresh() -> void:
	for i in _tier_buttons.size():
		_tier_buttons[i].set_pressed_no_signal(i == tier)
	for modifier in _modifier_buttons:
		_modifier_buttons[modifier].disabled = not DifficultyTier.modifier_applies(modifier, tier)
	if _confirming:
		_detail.text = "This replaces your saved Commonwealth game: its resources, stations, ships in service and finished levels.\n\nYour ship designs and the other factions' games stay."
		_start_button.text = "Replace my saved game"
		_back_button.text = "Go back"
	else:
		_detail.text = "%s\n\n%s" % [DifficultyTier.situation(tier), DifficultyTier.summary(tier, _modifiers())]
		_start_button.text = "Start at Tier %d" % tier
		_back_button.text = "Cancel"

func _make_label(text: String, font_size: int) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("1a1f26"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_button(text: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.theme_type_variation = "AevoriaButton"
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	return button

extends PanelContainer

## A short "how to play" that stands where a governance level's own panel
## will be: a few texts, Next, and Skip. The level hides its panel while this
## one is up and shows it again on `finished`.
##
## It only shows text. Nothing in a level may depend on it having been read.

const HudPanelTheme = preload("res://scripts/hud_panel_theme.gd")

signal finished

## Set before add_child().
var steps: Array = []

var _step: int
var _header: Label
var _text: Label
var _next_button: Button
var _skip_button: Button

func _ready() -> void:
	theme = ThemeBootstrap.theme
	theme_type_variation = "AevoriaPanel"
	# Same spot and width as the level's own panel.
	custom_minimum_size = Vector2(700, 0)
	position = Vector2(20, 280)

	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)
	_header = _make_label(14, HudPanelTheme.header_color(true))
	outer.add_child(_header)
	_text = _make_label(14, HudPanelTheme.body_color(true))
	outer.add_child(_text)
	var row = HBoxContainer.new()
	outer.add_child(row)
	_next_button = _make_button(_on_next)
	row.add_child(_next_button)
	_skip_button = _make_button(close)
	_skip_button.text = "Skip"
	row.add_child(_skip_button)
	# Wrapped text only knows its height once it has a width, which is after
	# this. A panel grows by itself but has to be told to shrink, so tell it
	# whenever the height it needs changes.
	minimum_size_changed.connect(reset_size)
	open()

func open() -> void:
	show()
	_show_step(0)

func close() -> void:
	hide()
	finished.emit()

func _on_next() -> void:
	if _step + 1 < steps.size():
		_show_step(_step + 1)
	else:
		close()

func _show_step(step: int) -> void:
	_step = step
	var last = step == steps.size() - 1
	_header.text = "HOW TO PLAY -- %d of %d" % [step + 1, steps.size()]
	_text.text = steps[step]
	_next_button.text = "Start" if last else "Next"
	_skip_button.visible = not last

func _make_label(font_size: int, color: Color) -> Label:
	var label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _make_button(action: Callable) -> Button:
	var button = Button.new()
	button.theme_type_variation = "AevoriaButton"
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	return button

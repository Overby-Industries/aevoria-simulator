extends CanvasLayer

## The window on Level Select that asks the First Contact question that's due
## (first_contact.gd), and saves what the player answers. It stays until the
## question is settled, and then reports closed.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const FirstContact = preload("res://scripts/first_contact.gd")
const LastingResults = preload("res://scripts/lasting_results.gd")

signal closed

## Set before add_child().
var faction_id: String

var _answer_buttons: Array = []
var _close_button: Button
var _question: Label
var _says: Label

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
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)

	var number = FirstContact.due(FactionHomeBase.load_state(faction_id))
	var question: Dictionary = FirstContact.QUESTIONS[number]
	outer.add_child(_make_label("FIRST CONTACT -- %d of %d" % [number + 1, FirstContact.QUESTIONS.size()], 16))
	_question = _make_label(question["text"], 13)
	_question.custom_minimum_size = Vector2(520, 0)
	outer.add_child(_question)
	for i in question["answers"].size():
		var button = _make_button(question["answers"][i]["text"], _on_answer.bind(i))
		_answer_buttons.append(button)
		outer.add_child(button)
	_says = _make_label("", 13)
	# Room for the longest reply, so the buttons stay where they are.
	_says.custom_minimum_size = Vector2(520, 110)
	outer.add_child(_says)
	_close_button = _make_button("Back to Level Select", func():
		closed.emit()
		queue_free())
	_close_button.disabled = true
	outer.add_child(_close_button)
	SystemLog.log("[First Contact] The voice: question %d of %d." % [number + 1, FirstContact.QUESTIONS.size()])

func _on_answer(choice: int) -> void:
	var state = FactionHomeBase.load_state(faction_id)
	_says.text = FirstContact.answer(state, choice)
	FactionHomeBase.save_state(state)
	_answer_buttons[choice].disabled = true
	if FirstContact.due(state) != -1:
		SystemLog.log("[First Contact] The Court turned down \"%s\"." % _answer_buttons[choice].text)
		return
	SystemLog.log("[First Contact] Answered: \"%s\"." % _answer_buttons[choice].text)
	for button in _answer_buttons:
		button.disabled = true
	_close_button.disabled = false
	for result in LastingResults.of_level(state, FirstContact.ID):
		SystemLog.log("What lasts: %s (%s)" % [result["text"], LastingResults.effect_text(result)])
		_says.text += "\n%s (%s)" % [result["text"], LastingResults.effect_text(result)]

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

extends Node3D

## The Repair Bay: where a built ship that failed gets put right
## (infrastructure_condition.gd). Every ship providing shelter, power,
## sanitation, healthcare or comms stands on a pad, lit by how it's doing. A
## failed one is repaired first and reinforced after, in the order FOUNDATION-013
## sets: continuity is restored before anyone looks for the cause.
##
## Shared by all three factions, like the other production bays.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const InfrastructureCondition = preload("res://scripts/infrastructure_condition.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const STATE_NOTES = {
	VitalServiceUnit.SERVICE_RUNNING: "Working.",
	VitalServiceUnit.SERVICE_FAILED: "Down. It provides nothing until it's repaired.",
	VitalServiceUnit.SERVICE_RESTORED: "Working again, but the cause is still there.",
	VitalServiceUnit.SERVICE_REINFORCED: "Cause fixed. It can ride out one missed upkeep.",
}

const STATE_COLORS = {
	VitalServiceUnit.SERVICE_RUNNING: Color("7dffb0"),
	VitalServiceUnit.SERVICE_FAILED: Color("ff5a5a"),
	VitalServiceUnit.SERVICE_RESTORED: Color("ffe07a"),
	VitalServiceUnit.SERVICE_REINFORCED: Color("4ad6ff"),
}

## What needs fixing comes first.
const STATE_ORDER = [
	VitalServiceUnit.SERVICE_FAILED,
	VitalServiceUnit.SERVICE_RESTORED,
	VitalServiceUnit.SERVICE_RUNNING,
	VitalServiceUnit.SERVICE_REINFORCED,
]

const ROOM_HALF_WIDTH := 9.0
const ROOM_NEAR_Z := 16.0  # past the camera, so the floor doesn't end in view
const ROOM_FAR_Z := -9.0
const ROOM_HEIGHT := 7.0
const PADS_PER_ROW := 4
const MAX_PADS := 8  # more ships than this still get their row in the list

@onready var camera: Camera3D = $Camera3D

## Tests hand in a save of their own here before add_child(). It's then used
## as is and never written to disk.
var test_state: Dictionary = {}

var _faction_id: String
var _state: Dictionary
var _resources_label: Label
var _list: VBoxContainer
var _pads: Node3D

func _ready() -> void:
	_faction_id = LevelContext.current_faction_id
	if _faction_id == "":
		_faction_id = LevelCatalog.AEVORIA_COMMONWEALTH
	# Before loading the save: this is what catches up the supply cycles, so
	# it can be what makes a ship fail.
	add_child(LevelChrome.new())
	_state = FactionHomeBase.load_state(_faction_id) if test_state.is_empty() else test_state
	_build_room()
	_pads = Node3D.new()
	add_child(_pads)
	_build_ui()
	_refresh()
	camera.make_current()

func _on_repair(ship_id: String) -> void:
	_fix(ship_id, InfrastructureCondition.repair, "%s is working again.")

func _on_reinforce(ship_id: String) -> void:
	_fix(ship_id, InfrastructureCondition.reinforce, "Found why %s failed, and reinforced it.")

func _fix(ship_id: String, step: Callable, message: String) -> void:
	if test_state.is_empty():
		_state = FactionHomeBase.load_state(_faction_id)
	if step.call(_state, ship_id):
		SystemLog.log("[Vital Continuity] " + message % ship_id)
		if test_state.is_empty():
			FactionHomeBase.save_state(_state)
			if LevelContext.current_level_id != "":
				FactionHomeBase.mark_level_complete(_faction_id, LevelContext.current_level_id)
	_refresh()

func _refresh() -> void:
	var steel := float(_state["resources"].get(InfrastructureCondition.PARTS, 0.0))
	var score := InfrastructureCondition.recovery_score(_state)
	var recovery = "nothing has failed yet" if score < 0.0 else "%d / 100" % roundi(score)
	_resources_label.text = "Commons -- Steel: %.1f\nRecovery capability: %s" % [steel, recovery]

	for child in _list.get_children():
		child.queue_free()
	for child in _pads.get_children():
		child.queue_free()

	var ship_ids = InfrastructureCondition.ship_ids(_state)
	if ship_ids.is_empty():
		_list.add_child(_make_label("No ships to look after yet. Save one from the Assembly Bay with a habitat, power, sanitation, medical or comms part, and it shows up here.", 12))
	var shown := 0
	for service_state in STATE_ORDER:
		for ship_id in ship_ids:
			if InfrastructureCondition.unit(_state, ship_id).get_state() != service_state:
				continue
			_list.add_child(_make_row(ship_id, service_state, steel))
			if shown < MAX_PADS:
				_add_ship(shown, service_state)
			shown += 1

func _make_row(ship_id: String, service_state: int, steel: float) -> VBoxContainer:
	var row = VBoxContainer.new()
	row.name = ship_id.validate_node_name()
	var title = _make_label("%s (%s)" % [ship_id, ", ".join(InfrastructureCondition.categories_of(_state, ship_id))], 13)
	row.add_child(title)
	var status = _make_label("%s -- %s" % [VitalServiceUnit.state_name(service_state), STATE_NOTES[service_state]], 12)
	status.add_theme_color_override("font_color", STATE_COLORS[service_state])
	row.add_child(status)

	if service_state == VitalServiceUnit.SERVICE_FAILED:
		row.add_child(_make_fix_button("Repair", InfrastructureCondition.REPAIR_COST, steel, _on_repair.bind(ship_id)))
	elif service_state == VitalServiceUnit.SERVICE_RESTORED:
		row.add_child(_make_fix_button("Fix the cause", InfrastructureCondition.REINFORCE_COST, steel, _on_reinforce.bind(ship_id)))
	return row

func _make_fix_button(text: String, cost: float, steel: float, action: Callable) -> Button:
	var button = Button.new()
	button.name = "FixButton"
	button.text = "%s (%.0f Steel)" % [text, cost]
	button.disabled = not FactionHomeBase.holds({"Steel": steel}, "Steel", cost)
	if button.disabled:
		button.tooltip_text = "Need %.0f Steel banked (have %.1f). The Refinery Bay smelts it from PGM." % [cost, steel]
	button.pressed.connect(action)
	return button

# --- UI -------------------------------------------------------------------------

func _build_ui() -> void:
	var canvas = CanvasLayer.new()
	add_child(canvas)

	var panel = PanelContainer.new()
	panel.theme = ThemeBootstrap.theme
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(20, 20)
	canvas.add_child(panel)

	var outer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)

	outer.add_child(_make_label("REPAIR BAY", 16))
	_resources_label = _make_label("", 12)
	outer.add_child(_resources_label)
	outer.add_child(HSeparator.new())

	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(360, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	outer.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)

	outer.add_child(HSeparator.new())
	var nav_row = HBoxContainer.new()
	outer.add_child(nav_row)
	for target in [["Back to Hangar Deck", "MainHangarDeck"], ["Back to Level Select", "LevelSelect"]]:
		var button = Button.new()
		button.text = target[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/%s.tscn" % target[1]))
		nav_row.add_child(button)

func _make_label(text: String, font_size: int) -> Label:
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

# --- room -----------------------------------------------------------------------

func _build_room() -> void:
	var palette = FactionVisuals.backdrop_palette(_faction_id)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = palette["fog"]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = palette["light"]
	env.ambient_light_energy = 0.35
	env.glow_enabled = false
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Dark enough for the glass panels to read against, with a little of the
	# faction's own color, like the Electrolysis Bay.
	var wall = Color("14171c").lerp(palette["wall"], 0.18)
	var floor_color = Color("0c0e12").lerp(palette["floor"], 0.18)
	var depth := ROOM_NEAR_Z - ROOM_FAR_Z
	var mid_z := (ROOM_NEAR_Z + ROOM_FAR_Z) * 0.5
	_add_box(Vector3(ROOM_HALF_WIDTH * 2.0, 0.2, depth), Vector3(0, -1.1, mid_z), floor_color)
	_add_box(Vector3(ROOM_HALF_WIDTH * 2.0, 0.2, depth), Vector3(0, ROOM_HEIGHT - 1.0, mid_z), wall)
	_add_box(Vector3(ROOM_HALF_WIDTH * 2.0, ROOM_HEIGHT, 0.3), Vector3(0, ROOM_HEIGHT * 0.5 - 1.0, ROOM_FAR_Z), wall)
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.3, ROOM_HEIGHT, depth), Vector3(side * ROOM_HALF_WIDTH, ROOM_HEIGHT * 0.5 - 1.0, mid_z), wall)

func _add_box(size: Vector3, at: Vector3, color: Color) -> void:
	var box = SimpleShapes.make_mesh_instance({"shape": "box", "size": size, "albedo_color": color})
	box.position = at
	add_child(box)

## One ship on its pad: a plain hull with a lit band in its state's color.
## A failed one sits lower and tilted, so it stands out without the color.
func _add_ship(index: int, service_state: int) -> void:
	var color: Color = STATE_COLORS[service_state]
	var failed := service_state == VitalServiceUnit.SERVICE_FAILED
	var at := Vector3((index % PADS_PER_ROW - 1.5) * 2.6, -1.0, -int(index / PADS_PER_ROW) * 3.6)

	var pad = SimpleShapes.make_mesh_instance({
		"shape": "cylinder", "radius": 1.05, "height": 0.12, "albedo_color": Color("3a4049"),
	})
	pad.position = at + Vector3(0, 0.06, 0)
	_pads.add_child(pad)

	var ship := Node3D.new()
	ship.position = at + Vector3(0, 0.85 if failed else 1.15, 0)
	ship.rotation_degrees = Vector3(0, 0, 14.0 if failed else 0.0)
	_pads.add_child(ship)
	ship.add_child(SimpleShapes.make_mesh_instance({
		"shape": "capsule", "radius": 0.5, "height": 1.7, "albedo_color": Color("aab2bd"),
	}))
	ship.add_child(SimpleShapes.make_mesh_instance({
		"shape": "cylinder", "radius": 0.53, "height": 0.22, "albedo_color": color,
		"emission_color": color, "emission_energy": 1.4,
	}))

	var light = SimpleShapes.make_point_light(color, 1.0, 3.5)
	light.position = at + Vector3(0, 1.4, 1.2)
	_pads.add_child(light)

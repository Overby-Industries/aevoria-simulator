extends Node3D

## Decorative 3D backdrop for ShortageLevel ("Seventy-Two Hours"): the
## station's water plant. The glass tank shows what's left, with a red ring at
## the level where life support loses pressure. Three green lamps are the vital
## services and three blue ones the uses a council may ration. The ice hauler
## waits behind the window until it has fuel. shortage_level.gd drives it all
## through show_state().
##
## Same construction as mine_tunnel_backdrop.gd: SimpleShapes primitives, its
## own environment, and a fixed camera the geometry is hand-placed for.

const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const ROOM_HALF_WIDTH := 9.0
const ROOM_NEAR_Z := 8.0
const ROOM_FAR_Z := -12.0
const CEILING_HEIGHT := 7.0

const TANK_BASE := Vector3(6.0, 0.3, -7.0)
const TANK_RADIUS := 1.5
const TANK_HEIGHT := 4.4
const WINDOW_CENTER := Vector3(1.6, 4.3, ROOM_FAR_Z + 0.25)
const WINDOW_SIZE := Vector2(4.2, 2.4)

const WATER_COLOR := Color("2f9be0")
const VITAL_COLOR := Color("4fd18b")
const USE_COLOR := Color("5fb8ff")
const RATIONED_COLOR := Color("ffb347")
const FAILED_COLOR := Color("d8483e")
const FRAME_COLOR := Color("c9ced6")
const SPACE_COLOR := Color("0d1018")

var _palette: Dictionary
var _water: MeshInstance3D
var _mark: MeshInstance3D
var _vital_lamps: Array = []  # materials
var _use_lamps: Array = []
var _hauler: Node3D

func _ready() -> void:
	_palette = FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	_build_environment()
	_build_camera()
	_build_room()
	_build_tank()
	_build_window()
	_build_lamps()

## `full` and `mark` are fractions of the tank. `mark` is 0 once life support
## has first call on the water. `rationed` is one bool per rationed lamp.
func show_state(full: float, mark: float, failed: bool, rationed: Array, hauler_docked: bool) -> void:
	_water.visible = full > 0.0
	_water.scale.y = maxf(full, 0.01)
	_water.position.y = TANK_BASE.y + TANK_HEIGHT * full * 0.5
	_mark.visible = mark > 0.0
	_mark.position.y = TANK_BASE.y + TANK_HEIGHT * mark
	for lamp in _vital_lamps:
		_light(lamp, FAILED_COLOR if failed else VITAL_COLOR)
	for i in _use_lamps.size():
		_light(_use_lamps[i], RATIONED_COLOR if rationed[i] else USE_COLOR)
	_hauler.visible = hauler_docked

func _light(lamp: StandardMaterial3D, color: Color) -> void:
	lamp.albedo_color = color
	lamp.emission = color

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.66, 0.69, 0.74)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.9, 0.94)
	env.ambient_light_energy = 0.85
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = env.background_color
	env.fog_density = 0.015
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 2.2, 8.0)
	camera.fov = 60.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 2.6, -12.0), Vector3.UP)
	camera.current = true

func _build_room() -> void:
	var depth := ROOM_NEAR_Z - ROOM_FAR_Z
	var middle_z := (ROOM_NEAR_Z + ROOM_FAR_Z) * 0.5
	_add_box(Vector3(ROOM_HALF_WIDTH * 2.0, 0.2, depth), Vector3(0.0, -0.1, middle_z), _palette["floor"])
	_add_box(Vector3(ROOM_HALF_WIDTH * 2.0, CEILING_HEIGHT, 0.4), Vector3(0.0, CEILING_HEIGHT * 0.5, ROOM_FAR_Z), _palette["wall"])
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.3, CEILING_HEIGHT, depth), Vector3(side * ROOM_HALF_WIDTH, CEILING_HEIGHT * 0.5, middle_z), _palette["wall"])
	var key = SimpleShapes.make_point_light(_palette["light"], 2.4, 14.0)
	key.position = Vector3(2.5, 5.5, -2.0)
	add_child(key)

func _build_tank() -> void:
	_water = _add_cylinder(TANK_RADIUS * 0.94, TANK_HEIGHT, TANK_BASE + Vector3(0.0, TANK_HEIGHT * 0.5, 0.0), WATER_COLOR)
	_mark = _add_cylinder(TANK_RADIUS * 1.02, 0.08, TANK_BASE, FAILED_COLOR)
	# Foot, lid and four posts stand for the tank, so the water needs no glass.
	_add_cylinder(TANK_RADIUS * 1.15, 0.3, TANK_BASE - Vector3(0.0, 0.15, 0.0), FRAME_COLOR)
	_add_cylinder(TANK_RADIUS * 1.15, 0.3, TANK_BASE + Vector3(0.0, TANK_HEIGHT + 0.15, 0.0), FRAME_COLOR)
	for i in 4:
		var angle = PI * 0.25 + i * PI * 0.5
		_add_cylinder(0.07, TANK_HEIGHT, TANK_BASE + Vector3(
			cos(angle) * TANK_RADIUS * 1.06, TANK_HEIGHT * 0.5, sin(angle) * TANK_RADIUS * 1.06), FRAME_COLOR)

func _build_window() -> void:
	_add_box(Vector3(WINDOW_SIZE.x + 0.4, WINDOW_SIZE.y + 0.4, 0.1), WINDOW_CENTER, FRAME_COLOR)
	_add_box(Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.1), WINDOW_CENTER + Vector3(0.0, 0.0, 0.05), SPACE_COLOR)
	_hauler = Node3D.new()
	_hauler.position = WINDOW_CENTER + Vector3(0.0, 0.0, 0.3)
	add_child(_hauler)
	# An engine block, two empty ice tanks and a cab.
	for part in [[Vector3(0.6, 0.7, 0.2), -1.3, Color("7d8794")], [Vector3(0.8, 1.0, 0.2), -0.5, FRAME_COLOR],
			[Vector3(0.8, 1.0, 0.2), 0.4, FRAME_COLOR], [Vector3(0.5, 0.5, 0.2), 1.15, _palette["accent"]]]:
		var box = SimpleShapes.make_mesh_instance({"shape": "box", "size": part[0], "albedo_color": part[2]})
		box.position.x = part[1]
		_hauler.add_child(box)

func _build_lamps() -> void:
	for i in 6:
		var color = VITAL_COLOR if i < 3 else USE_COLOR
		var lamp = SimpleShapes.make_mesh_instance({
			"shape": "sphere", "radius": 0.18, "albedo_color": color,
			"emission_color": color, "emission_energy": 1.4,
		})
		lamp.position = WINDOW_CENTER + Vector3((i - 2.5) * 0.75, WINDOW_SIZE.y * 0.5 + 0.6, 0.2)
		add_child(lamp)
		(_vital_lamps if i < 3 else _use_lamps).append(lamp.material_override)

func _add_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	return _place({"shape": "box", "size": size, "albedo_color": color}, at)

func _add_cylinder(radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	return _place({"shape": "cylinder", "radius": radius, "height": height, "albedo_color": color}, at)

func _place(recipe: Dictionary, at: Vector3) -> MeshInstance3D:
	var mesh = SimpleShapes.make_mesh_instance(recipe)
	mesh.position = at
	add_child(mesh)
	return mesh

extends Node3D

## Decorative 3D backdrop for MisinformationLevel ("Twenty-Four Hours"): the
## hall where the station's public notices go up. The three screens are the
## three reports going round, amber until the council has answered them. Each
## figure is twenty citizens, blue at the fountain or amber and standing back
## from it. misinformation_level.gd drives it all through show_state().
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

const SCREENS_CENTER := Vector3(3.6, 4.6, ROOM_FAR_Z + 0.3)
const FOUNTAIN := Vector3(4.2, 0.0, -6.5)
const CITIZENS_PER_FIGURE := 20

const WATER_COLOR := Color("2f9be0")
const OPEN_COLOR := Color("ffb347")
const ANSWERED_COLOR := Color("4fd18b")
const FRAME_COLOR := Color("c9ced6")

var _palette: Dictionary
var _screens: Array = []  # materials, one per report
var _figures: Array = []
var _citizens: int

func _init(citizens: int) -> void:
	_citizens = citizens

func _ready() -> void:
	_palette = FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	_build_environment()
	_build_camera()
	_build_room()
	_build_screens()
	_build_fountain()

## `answered` is one bool per report.
func show_state(answered: Array, refusing: int) -> void:
	for i in _screens.size():
		var color = ANSWERED_COLOR if answered[i] else OPEN_COLOR
		_screens[i].albedo_color = color
		_screens[i].emission = color
	var back = ceili(float(refusing) / CITIZENS_PER_FIGURE)
	for i in _figures.size():
		var away = i < back
		var angle = TAU * i / _figures.size()
		_figures[i].position = FOUNTAIN + Vector3(cos(angle), 0.0, sin(angle)) * (3.1 if away else 1.6) + Vector3(0.0, 0.5, 0.0)
		_figures[i].material_override.albedo_color = OPEN_COLOR if away else WATER_COLOR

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
	key.position = Vector3(3.0, 5.5, -2.0)
	add_child(key)

func _build_screens() -> void:
	for i in 3:
		var at = SCREENS_CENTER + Vector3((i - 1) * 2.1, 0.0, 0.0)
		_add_box(Vector3(1.9, 1.3, 0.1), at, FRAME_COLOR)
		var screen = SimpleShapes.make_mesh_instance({
			"shape": "box", "size": Vector3(1.7, 1.1, 0.1), "albedo_color": OPEN_COLOR,
			"emission_color": OPEN_COLOR, "emission_energy": 0.5,
		})
		screen.position = at + Vector3(0.0, 0.0, 0.05)
		add_child(screen)
		_screens.append(screen.material_override)

func _build_fountain() -> void:
	_add_cylinder(1.0, 0.5, FOUNTAIN + Vector3(0.0, 0.25, 0.0), FRAME_COLOR)
	_add_cylinder(0.85, 0.1, FOUNTAIN + Vector3(0.0, 0.5, 0.0), WATER_COLOR)
	_add_cylinder(0.12, 1.1, FOUNTAIN + Vector3(0.0, 0.95, 0.0), FRAME_COLOR)
	for i in ceili(float(_citizens) / CITIZENS_PER_FIGURE):
		var figure = SimpleShapes.make_mesh_instance({
			"shape": "capsule", "radius": 0.2, "height": 1.0, "albedo_color": WATER_COLOR})
		add_child(figure)
		_figures.append(figure)

func _add_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	return _place({"shape": "box", "size": size, "albedo_color": color}, at)

func _add_cylinder(radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	return _place({"shape": "cylinder", "radius": radius, "height": height, "albedo_color": color}, at)

func _place(recipe: Dictionary, at: Vector3) -> MeshInstance3D:
	var mesh = SimpleShapes.make_mesh_instance(recipe)
	mesh.position = at
	add_child(mesh)
	return mesh

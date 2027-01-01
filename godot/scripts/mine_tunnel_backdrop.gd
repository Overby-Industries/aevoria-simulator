extends Node3D

## Decorative 3D backdrop for CrisisLevel ("Forty-Eight Hours"): the mine
## tunnel seen from the station side of the bulkhead. Twelve lamps, one per
## miner, are amber while that miner is inside and green once they're out.
## crisis_level.gd drives them through show_out(), and the bulkhead and power
## line through show_isolated() and show_powered().
##
## Same construction and bright Commonwealth look as archive_core_backdrop.gd:
## SimpleShapes primitives, its own environment, and a fixed camera the
## geometry is hand-placed for.

const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const ROOM_HALF_WIDTH := 9.0
const ROOM_NEAR_Z := 8.0
const ROOM_FAR_Z := -12.0
const CEILING_HEIGHT := 7.0

const TUNNEL_CENTER := Vector3(3.2, 2.1, ROOM_FAR_Z + 0.3)
const TUNNEL_SIZE := Vector2(5.0, 4.2)
const LAMPS := 12
const INSIDE_COLOR := Color("ffb347")
const OUT_COLOR := Color("4fd18b")
const LOST_COLOR := Color("4a505c")
const DARK_COLOR := Color("1b1e26")

var _palette: Dictionary
var _lamps: Array = []  # materials, one per miner
var _doors: Array = []
var _power_line: StandardMaterial3D

func _ready() -> void:
	_palette = FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	_build_environment()
	_build_camera()
	_build_room()
	_build_tunnel()
	show_out(0)
	show_isolated(false)
	show_powered(false)

## The first `out` lamps are green. With `over`, whoever is left goes dark.
func show_out(out: int, over: bool = false) -> void:
	for i in _lamps.size():
		var color = OUT_COLOR if i < out else (LOST_COLOR if over else INSIDE_COLOR)
		_lamps[i].albedo_color = color
		_lamps[i].emission = color
		_lamps[i].emission_enabled = i < out or not over

func show_isolated(isolated: bool) -> void:
	for i in _doors.size():
		var side = -1.0 if i == 0 else 1.0
		var open_by = 0.0 if isolated else TUNNEL_SIZE.x * 0.42
		_doors[i].position.x = TUNNEL_CENTER.x + side * (TUNNEL_SIZE.x * 0.25 + open_by)

func show_powered(powered: bool) -> void:
	_power_line.emission_enabled = powered
	_power_line.albedo_color = _palette["accent"] if powered else LOST_COLOR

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
	key.position = Vector3(1.5, 5.5, -2.0)
	add_child(key)

func _build_tunnel() -> void:
	_add_box(Vector3(TUNNEL_SIZE.x, TUNNEL_SIZE.y, 0.1), TUNNEL_CENTER, DARK_COLOR)
	for i in 2:
		_doors.append(_add_box(Vector3(TUNNEL_SIZE.x * 0.5, TUNNEL_SIZE.y, 0.16),
			TUNNEL_CENTER + Vector3(0.0, 0.0, 0.16), Color("9aa2af")))
	# The frame stands proud of the doors, so they slide behind it.
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.4, TUNNEL_SIZE.y + 0.4, 0.5),
			TUNNEL_CENTER + Vector3(side * (TUNNEL_SIZE.x * 0.5 + 0.2), 0.2, 0.3), Color("c9ced6"))
	_add_box(Vector3(TUNNEL_SIZE.x + 0.8, 0.4, 0.5),
		TUNNEL_CENTER + Vector3(0.0, TUNNEL_SIZE.y * 0.5 + 0.2, 0.3), Color("c9ced6"))

	var line = _add_box(Vector3(TUNNEL_SIZE.x + 0.8, 0.1, 0.06),
		TUNNEL_CENTER + Vector3(0.0, TUNNEL_SIZE.y * 0.5 + 0.2, 0.58), _palette["accent"], 1.6)
	_power_line = line.material_override
	for i in LAMPS:
		var lamp = SimpleShapes.make_mesh_instance({
			"shape": "sphere", "radius": 0.16, "albedo_color": INSIDE_COLOR,
			"emission_color": INSIDE_COLOR, "emission_energy": 1.4,
		})
		lamp.position = TUNNEL_CENTER + Vector3(
			(i - (LAMPS - 1) * 0.5) * (TUNNEL_SIZE.x + 0.4) / LAMPS, TUNNEL_SIZE.y * 0.5 + 0.8, 0.3)
		add_child(lamp)
		_lamps.append(lamp.material_override)

func _add_box(size: Vector3, at: Vector3, color: Color, emission: float = 0.0) -> MeshInstance3D:
	var recipe = {"shape": "box", "size": size, "albedo_color": color}
	if emission > 0.0:
		recipe["emission_color"] = color
		recipe["emission_energy"] = emission
	var box = SimpleShapes.make_mesh_instance(recipe)
	box.position = at
	add_child(box)
	return box

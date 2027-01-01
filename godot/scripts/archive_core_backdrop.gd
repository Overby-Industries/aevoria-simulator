extends Node3D

## Decorative 3D backdrop for DecommissionLevel ("Graceful Decommissioning"):
## the station's archive core. The mind being retired is the tall lit column
## in the middle of the gap between the HUD panels; its successor is the
## smaller one behind it, dark until the memory transfer. decommission_level.gd
## drives both through show_successor() and show_node_off(), so the room shows
## where the case stands.
##
## Same construction and bright Commonwealth look as standing_review_backdrop.gd:
## SimpleShapes primitives, its own environment, and a fixed camera the
## geometry is hand-placed for.

const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const ROOM_HALF_WIDTH := 9.0
const ROOM_NEAR_Z := 8.0
const ROOM_FAR_Z := -12.0
const CEILING_HEIGHT := 7.0

const NODE_POSITION := Vector3(0.9, 0.0, -3.5)
const SUCCESSOR_POSITION := Vector3(3.6, 0.0, -6.5)
const COLUMN_COLOR := Color("1b1e26")
const UNLIT_COLOR := Color("4a505c")
const RING_TURN_SPEED := 0.25  # radians a second

var _palette: Dictionary
var _node_rings: Array = []
var _successor_rings: Array = []
var _node_light: OmniLight3D
var _successor_light: OmniLight3D

func _ready() -> void:
	_palette = FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	_build_environment()
	_build_camera()
	_build_room()
	_node_light = _build_core(NODE_POSITION, 4.6, 0.8, 6, _node_rings)
	_successor_light = _build_core(SUCCESSOR_POSITION, 3.6, 0.6, 5, _successor_rings)
	_set_lit(_successor_rings, _successor_light, false)

func _process(delta: float) -> void:
	for rings in [_node_rings, _successor_rings]:
		for i in rings.size():
			if rings[i]["lit"]:
				rings[i]["pivot"].rotate_y(RING_TURN_SPEED * delta * (1.0 if i % 2 == 0 else -1.0))

func show_successor() -> void:
	_set_lit(_successor_rings, _successor_light, true)

func show_node_off() -> void:
	_set_lit(_node_rings, _node_light, false)

func _set_lit(rings: Array, light: OmniLight3D, lit: bool) -> void:
	light.visible = lit
	for ring in rings:
		ring["lit"] = lit
		for material in ring["materials"]:
			material.emission_enabled = lit
			material.albedo_color = _palette["accent"] if lit else UNLIT_COLOR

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
		# Storage racks along both walls: the archive the node looks after.
		for z in [4.0, 0.5, -3.0, -6.5, -10.0]:
			_add_box(Vector3(0.9, 4.6, 2.0), Vector3(side * (ROOM_HALF_WIDTH - 0.7), 2.3, z), Color("c9ced6"))

	var key = SimpleShapes.make_point_light(_palette["light"], 2.4, 14.0)
	key.position = Vector3(0.0, 5.5, 1.0)
	add_child(key)

func _add_box(size: Vector3, at: Vector3, color: Color) -> void:
	var box = SimpleShapes.make_mesh_instance({"shape": "box", "size": size, "albedo_color": color})
	box.position = at
	add_child(box)

## A dark column on a plinth with glowing rings of memory blocks around it.
## Fills `rings` with {pivot, materials, lit} and returns the core's light.
func _build_core(at: Vector3, height: float, radius: float, ring_count: int, rings: Array) -> OmniLight3D:
	var plinth = SimpleShapes.make_mesh_instance({
		"shape": "cylinder", "radius": radius * 1.7, "height": 0.3, "albedo_color": Color("c9ced6"),
	})
	plinth.position = at + Vector3(0.0, 0.15, 0.0)
	add_child(plinth)

	var column = SimpleShapes.make_mesh_instance({
		"shape": "cylinder", "radius": radius, "height": height, "albedo_color": COLUMN_COLOR,
	})
	column.position = at + Vector3(0.0, 0.3 + height * 0.5, 0.0)
	add_child(column)

	for i in ring_count:
		var pivot := Node3D.new()
		pivot.position = at + Vector3(0.0, 0.3 + height * (i + 0.5) / ring_count, 0.0)
		add_child(pivot)
		var materials: Array = []
		for block in 10:
			var mesh = SimpleShapes.make_mesh_instance({
				"shape": "box", "size": Vector3(radius * 0.42, height * 0.07, 0.12),
				"albedo_color": _palette["accent"],
				"emission_color": _palette["accent"], "emission_energy": 1.6,
			})
			var angle := TAU * block / 10.0
			mesh.position = Vector3(sin(angle), 0.0, cos(angle)) * (radius + 0.06)
			mesh.rotation.y = angle
			pivot.add_child(mesh)
			materials.append(mesh.material_override)
		rings.append({"pivot": pivot, "materials": materials, "lit": true})

	var light = SimpleShapes.make_point_light(_palette["accent"], 1.8, 5.0)
	light.position = at + Vector3(0.0, height * 0.5, radius + 1.0)
	add_child(light)
	return light

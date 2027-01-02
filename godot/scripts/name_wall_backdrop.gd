extends Node3D

## Backdrop for Drawn by Lot: the public list of citizens as a wall of name
## plates, one for every name on it. A name that's struck off goes dark, and a
## name that's drawn lights up.
##
## Lit like the other Commonwealth rooms, with a camera that never moves. The
## plates are one MultiMesh, as in general_assembly_backdrop.gd.

const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const COLUMNS := 12  # no wider, or the panels on the right cover it
const PLATE_SIZE := Vector3(0.34, 0.15, 0.08)
const SPACING := Vector2(0.44, 0.25)
const WALL_LEFT := 0.3
const WALL_TOP := 6.3
const WALL_Z := -5.0

const NAME_COLOR := Color("8b929c")
const STRUCK_COLOR := Color("3a3e46")
const DRAWN_COLOR := Color("2f6fe0")
const ASIDE_COLOR := Color("d9772b")

## Set before add_child(): how many names the list can have at most.
var plates: int = 0

var _plates: MultiMesh

func _ready() -> void:
	var palette := FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.66, 0.69, 0.74)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.9, 0.94)
	env.ambient_light_energy = 0.7
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var key := SimpleShapes.make_point_light(palette["light"], 1.2, 18.0)
	key.position = Vector3(4.0, 5.0, 2.0)
	add_child(key)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 2.6, 7.0)
	camera.fov = 55.0
	add_child(camera)
	camera.current = true

	_add_box(Vector3(40.0, 0.2, 24.0), Vector3(0.0, -0.1, -2.0), palette["floor"])
	_add_box(Vector3(40.0, 12.0, 0.2), Vector3(0.0, 6.0, WALL_Z - 0.2), palette["wall"])
	_build_plates()

func _add_box(size: Vector3, at: Vector3, color: Color) -> void:
	var box := SimpleShapes.make_mesh_instance({"shape": "box", "size": size, "albedo_color": color})
	box.position = at
	add_child(box)

func _build_plates() -> void:
	var box := BoxMesh.new()
	box.size = PLATE_SIZE
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	box.material = material
	_plates = MultiMesh.new()
	_plates.transform_format = MultiMesh.TRANSFORM_3D
	_plates.use_colors = true
	_plates.mesh = box
	_plates.instance_count = plates
	for i in plates:
		var at := Vector3(WALL_LEFT + (i % COLUMNS) * SPACING.x, WALL_TOP - (i / COLUMNS) * SPACING.y, WALL_Z)
		_plates.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _plates
	add_child(instance)

## Places on the list from 0, as CitizenDraw has them.
func show_list(listed: int, drawn: Array, aside: Array = []) -> void:
	for i in plates:
		var color := NAME_COLOR if i < listed else STRUCK_COLOR
		if i in aside:
			color = ASIDE_COLOR
		elif i in drawn:
			color = DRAWN_COLOR
		_plates.set_instance_color(i, color)

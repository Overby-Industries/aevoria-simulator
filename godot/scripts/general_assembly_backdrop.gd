extends Node3D

## Backdrop for the General Assembly level: a half-circle of seats, one for
## every citizen, around the speaker's floor. Every seat is the same size,
## and its color is that citizen's view: gray until their group is heard,
## then blue for yes and orange for no.
##
## Lit and built like the other Commonwealth rooms (governance_chamber_
## backdrop.gd, docs/GRAPHICS_GUIDE.md System 2), with a camera that never
## moves. The seats are one MultiMesh, so 260 of them cost one draw call.

const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const ROWS := 9
const FIRST_ROW_RADIUS := 5.0
const ROW_SPACING := 1.3
const ROW_RISE := 0.55
const SEAT_SIZE := Vector3(0.42, 0.55, 0.42)
const FLOOR_CENTER := Vector3(1.5, 0.0, -6.0)

const UNKNOWN_COLOR := Color("8b929c")
const YES_COLOR := Color("2f6fe0")
const NO_COLOR := Color("d9772b")

## Set before add_child(): how many seats each group fills, left to right.
var group_sizes: Array = []

var _palette: Dictionary
var _seats: MultiMesh

func _ready() -> void:
	_palette = FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	_build_environment()
	_build_camera()
	_build_room()
	_build_seats()

## One entry per group: 1 yes, -1 no, 0 not known.
func show_views(views: Array) -> void:
	var seat := 0
	for group in group_sizes.size():
		var color: Color = [UNKNOWN_COLOR, YES_COLOR, NO_COLOR][views[group]]
		for i in group_sizes[group]:
			_seats.set_instance_color(seat, color)
			seat += 1

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.66, 0.69, 0.74)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.9, 0.94)
	env.ambient_light_energy = 0.7
	env.glow_enabled = false
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var key := SimpleShapes.make_point_light(_palette["light"], 1.4, 26.0)
	key.position = FLOOR_CENTER + Vector3(0.0, 8.0, 3.0)
	add_child(key)

func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(1.5, 6.5, 9.0)
	camera.fov = 60.0
	add_child(camera)
	camera.look_at(FLOOR_CENTER + Vector3(0.0, 1.0, -3.0), Vector3.UP)
	camera.current = true

func _build_room() -> void:
	var ground := SimpleShapes.make_mesh_instance({
		"shape": "box", "size": Vector3(50.0, 0.2, 40.0), "albedo_color": _palette["floor"],
	})
	ground.position = Vector3(0.0, -0.1, -8.0)
	add_child(ground)

	var podium := SimpleShapes.make_mesh_instance({
		"shape": "cylinder", "radius": 2.2, "height": 0.3, "albedo_color": Color("1b1e26"),
	})
	podium.position = FLOOR_CENTER + Vector3(0.0, 0.15, 0.0)
	add_child(podium)

	var ring := SimpleShapes.make_mesh_instance({
		"shape": "cylinder", "radius": 2.35, "height": 0.1, "albedo_color": _palette["accent"],
		"emission_color": _palette["accent"], "emission_energy": 1.4,
	})
	ring.position = FLOOR_CENTER + Vector3(0.0, 0.06, 0.0)
	add_child(ring)

## Seats fill the half-circle a slice at a time, so each group sits together
## whatever its size.
func _build_seats() -> void:
	var places: Array = []  # [angle, row]
	var radii := range(ROWS).map(func(row): return FIRST_ROW_RADIUS + row * ROW_SPACING)
	var total: int = group_sizes.reduce(func(sum, size): return sum + size, 0)
	var radius_sum: float = radii.reduce(func(sum, radius): return sum + radius, 0.0)
	var left := total
	for row in ROWS:
		var count := roundi(total * radii[row] / radius_sum) if row < ROWS - 1 else left
		left -= count
		for i in count:
			places.append([PI * (i + 0.5) / count, row])
	places.sort()

	var box := BoxMesh.new()
	box.size = SEAT_SIZE
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	box.material = material
	_seats = MultiMesh.new()
	_seats.transform_format = MultiMesh.TRANSFORM_3D
	_seats.use_colors = true
	_seats.mesh = box
	_seats.instance_count = total
	for i in total:
		var angle: float = PI - places[i][0]  # left to right, seen from the floor's near side
		var row: int = places[i][1]
		var offset: Vector3 = Vector3(cos(angle), 0.0, -sin(angle)) * radii[row]
		offset.y = row * ROW_RISE + SEAT_SIZE.y * 0.5
		_seats.set_instance_transform(i, Transform3D(Basis(Vector3.UP, angle - PI * 0.5), FLOOR_CENTER + offset))
		_seats.set_instance_color(i, UNKNOWN_COLOR)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _seats
	add_child(instance)

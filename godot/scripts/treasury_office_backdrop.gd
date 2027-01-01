extends Node3D

## Decorative 3D backdrop for FinePrintLevel ("The Fine Print"): the platform's
## treasury. The gold stack is the money and the red one beside it is the debt.
## Through the window are the refinery, dark until it's built, and the supply
## ships: the first turns red when the Combine buys it, the second comes once
## it's signed. fine_print_level.gd drives it all through show_state().
##
## Same construction as water_plant_backdrop.gd: SimpleShapes primitives, its
## own environment, and a fixed camera the geometry is hand-placed for.

const FactionVisuals = preload("res://scripts/faction_visuals.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")

const ROOM_HALF_WIDTH := 9.0
const ROOM_NEAR_Z := 8.0
const ROOM_FAR_Z := -12.0
const CEILING_HEIGHT := 7.0

const DESK_CENTER := Vector3(5.3, 0.6, -6.5)
const DESK_SIZE := Vector3(3.2, 1.2, 2.0)
const STACK_OFFSET := 0.6
const COIN_RADIUS := 0.45
const COIN_HEIGHT := 0.14
## Coins in a stack as tall as the Combine's whole loan.
const COINS := 16
const MAX_COINS := 24
const WINDOW_CENTER := Vector3(1.6, 4.3, ROOM_FAR_Z + 0.25)
const WINDOW_SIZE := Vector2(5.0, 2.6)

const MONEY_COLOR := Color("e2b33c")
const DEBT_COLOR := Color("c23b32")
const OURS_COLOR := Color("5fb8ff")
const FRIEND_COLOR := Color("4fd18b")
const DARK_COLOR := Color("2a303b")
const FRAME_COLOR := Color("c9ced6")
const SPACE_COLOR := Color("0d1018")
const DESK_COLOR := Color("6b4a32")

var _palette: Dictionary
var _money: Array = []  # coins, bottom first
var _debt: Array = []
var _refinery_lamps: Array = []  # materials
var _supplier: StandardMaterial3D
var _second_supplier: Node3D

func _ready() -> void:
	_palette = FactionVisuals.backdrop_palette(LevelCatalog.AEVORIA_COMMONWEALTH)
	_build_environment()
	_build_camera()
	_build_room()
	_build_desk()
	_build_window()

## `money` and `debt` are fractions of the Combine's loan.
func show_state(money: float, debt: float, refinery: bool, second_supplier: bool, supplier_bought: bool) -> void:
	_show_stack(_money, money)
	_show_stack(_debt, debt)
	for lamp in _refinery_lamps:
		_light(lamp, MONEY_COLOR if refinery else DARK_COLOR)
	_light(_supplier, DEBT_COLOR if supplier_bought else OURS_COLOR)
	_second_supplier.visible = second_supplier

func _show_stack(coins: Array, amount: float) -> void:
	var count = ceili(amount * COINS)
	for i in coins.size():
		coins[i].visible = i < count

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

func _build_desk() -> void:
	_add_box(DESK_SIZE, DESK_CENTER, DESK_COLOR)
	var top := DESK_CENTER.y + DESK_SIZE.y * 0.5
	for i in MAX_COINS:
		var y := top + COIN_HEIGHT * (i + 0.5)
		# A hair thinner than its slot, so the coins read as separate.
		_money.append(_add_cylinder(COIN_RADIUS, COIN_HEIGHT * 0.94, Vector3(DESK_CENTER.x - STACK_OFFSET, y, DESK_CENTER.z), MONEY_COLOR))
		_debt.append(_add_cylinder(COIN_RADIUS, COIN_HEIGHT * 0.94, Vector3(DESK_CENTER.x + STACK_OFFSET, y, DESK_CENTER.z), DEBT_COLOR))

func _build_window() -> void:
	_add_box(Vector3(WINDOW_SIZE.x + 0.4, WINDOW_SIZE.y + 0.4, 0.1), WINDOW_CENTER, FRAME_COLOR)
	_add_box(Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.1), WINDOW_CENTER + Vector3(0.0, 0.0, 0.05), SPACE_COLOR)
	# The refinery: three towers on a deck, with a lamp on each.
	var base := WINDOW_CENTER + Vector3(-1.3, -WINDOW_SIZE.y * 0.5, 0.25)
	_add_box(Vector3(2.0, 0.2, 0.2), base + Vector3(0.0, 0.1, 0.0), Color("7d8794"))
	for i in 3:
		var height: float = [1.1, 1.6, 0.8][i]
		var x := (i - 1) * 0.6
		_add_box(Vector3(0.4, height, 0.2), base + Vector3(x, 0.2 + height * 0.5, 0.0), Color("59626f"))
		_refinery_lamps.append(_add_lamp(base + Vector3(x, 0.35 + height, 0.05)))
	var ship = _build_ship(WINDOW_CENTER + Vector3(1.3, 0.55, 0.3), OURS_COLOR)
	_supplier = ship.get_child(1).material_override
	_second_supplier = _build_ship(WINDOW_CENTER + Vector3(1.3, -0.6, 0.3), FRIEND_COLOR)

## An engine block and a cargo box in the supplier's color.
func _build_ship(at: Vector3, color: Color) -> Node3D:
	var ship := Node3D.new()
	ship.position = at
	add_child(ship)
	for part in [[Vector3(0.5, 0.45, 0.2), -0.75, {"albedo_color": Color("7d8794")}],
			[Vector3(1.1, 0.65, 0.2), 0.1, {"albedo_color": color, "emission_color": color, "emission_energy": 0.5}],
			[Vector3(0.3, 0.35, 0.2), 0.85, {"albedo_color": FRAME_COLOR}]]:
		var box = SimpleShapes.make_mesh_instance({"shape": "box", "size": part[0]}.merged(part[2]))
		box.position.x = part[1]
		ship.add_child(box)
	return ship

func _add_lamp(at: Vector3) -> StandardMaterial3D:
	return _place({
		"shape": "sphere", "radius": 0.12, "albedo_color": DARK_COLOR,
		"emission_color": DARK_COLOR, "emission_energy": 1.4,
	}, at).material_override

func _add_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	return _place({"shape": "box", "size": size, "albedo_color": color}, at)

func _add_cylinder(radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	return _place({"shape": "cylinder", "radius": radius, "height": height, "albedo_color": color}, at)

func _place(recipe: Dictionary, at: Vector3) -> MeshInstance3D:
	var mesh = SimpleShapes.make_mesh_instance(recipe)
	mesh.position = at
	add_child(mesh)
	return mesh

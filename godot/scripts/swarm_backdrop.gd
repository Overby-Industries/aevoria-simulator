extends Node3D

## The space behind the swarm levels: one asteroid, and every swarm a ring of
## pods around it that glows with its condition. swarm_rotation.gd and
## crossed_signals.gd both use it.
##
## With `voice_paths` set, it also shows what the swarms listen to: a relay
## for each path, and a line from it to the asteroid for each voice. Two
## voices over one relay are two lines from the same place.

const ResourceNodeCatalog = preload("res://scripts/resource_node_catalog.gd")
const SimpleShapes = preload("res://scripts/simple_shapes.gd")
const SpaceEnvironment = preload("res://scripts/space_environment.gd")
const Starfield = preload("res://scripts/starfield.gd")

const STATE_GLOW = {
	MinerSwarm.SWARM_RESTED: Color("7dffb0"),
	MinerSwarm.SWARM_WORKING: Color("7dffb0"),
	MinerSwarm.SWARM_STRAINED: Color("ffe07a"),
	MinerSwarm.SWARM_DRIFTING: Color("ffa04a"),
	MinerSwarm.SWARM_HALLUCINATING: Color("ff5a5a"),
	MinerSwarm.SWARM_HALTED: Color("6a2020"),
	MinerSwarm.SWARM_CONSOLIDATING: Color("5a8cff"),
}

const PODS_PER_SWARM = 6
const RELAY_POSITIONS = [Vector3(0.6, 4.0, -1.0), Vector3(3.4, -2.2, 0.5), Vector3(3.6, 2.8, -1.0)]
const VOICE_COLOR = Color("5a8cff")
const ODD_VOICE_COLOR = Color("ff9a3c")

## Set before add_child().
var swarm_count: int = 3

var _asteroid: MeshInstance3D
var _orbits: Array = []  # one Node3D per swarm, holding its pods
var _pod_materials: Array = []
var _moving: Array = []
var _relays: Node3D

func _ready() -> void:
	add_child(SpaceEnvironment.build())
	Starfield.spawn(self)

	var recipe = ResourceNodeCatalog.ASTEROID_RECIPE.duplicate()
	recipe["seed"] = 7
	_asteroid = SimpleShapes.make_mesh_instance({
		"shape": "sphere", "radius": 1.6, "radial_segments": 20, "rings": 12,
		"albedo_texture": ProceduralArtGenerator.new().generate_procedural_texture(recipe, 256, 256),
	})
	_asteroid.scale = Vector3(1.2, 0.85, 1.0)
	add_child(_asteroid)

	for i in swarm_count:
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("20262e")
		material.emission_enabled = true
		material.emission_energy_multiplier = 1.4
		_pod_materials.append(material)
		_moving.append(false)

		var orbit := Node3D.new()
		orbit.rotation_degrees = Vector3(18.0 * (i - 1), 0, 14.0 * (i - 1))
		add_child(orbit)
		_orbits.append(orbit)
		for p in PODS_PER_SWARM:
			var pod = SimpleShapes.make_mesh_instance({"shape": "box", "size": Vector3(0.16, 0.12, 0.22)})
			pod.material_override = material
			# Bunched together rather than spread round the whole ring, so
			# three swarms read as three groups.
			var angle = TAU * i / swarm_count + 0.22 * p
			pod.position = Vector3(cos(angle), 0.12 * sin(p * 2.4), sin(angle)) * (2.5 + 0.3 * i)
			orbit.add_child(pod)

func _process(delta: float) -> void:
	_asteroid.rotate_y(delta * 0.05)
	for i in _orbits.size():
		if _moving[i]:
			_orbits[i].rotate_object_local(Vector3.UP, delta * (0.35 - 0.06 * i))

## Only a swarm that could be mining moves.
func show_swarms(swarms: Array) -> void:
	for i in swarms.size():
		_pod_materials[i].emission = STATE_GLOW[swarms[i].get_state()]
		_moving[i] = swarms[i].can_work()

## One line per voice, from the relay in RELAY_POSITIONS that carries it.
## `odd` is the voice that says something else than the others, or -1.
func show_voices(paths: Array, odd: int) -> void:
	if _relays != null:
		_relays.queue_free()
	_relays = Node3D.new()
	add_child(_relays)
	var lines_at := {}
	for voice in paths.size():
		var path: int = paths[voice]
		var relay: Vector3 = RELAY_POSITIONS[path]
		if not lines_at.has(path):
			lines_at[path] = 0
			var box = SimpleShapes.make_mesh_instance({
				"shape": "box", "size": Vector3(0.5, 0.3, 0.3), "albedo_color": Color("8b929c"),
				"emission_color": Color("39424e"), "emission_energy": 1.0,
			})
			box.position = relay
			_relays.add_child(box)
		var offset := Vector3(0.28 * lines_at[path], 0.0, 0.0)
		lines_at[path] += 1
		_add_line(relay + offset, offset, ODD_VOICE_COLOR if voice == odd else VOICE_COLOR)

func _add_line(from: Vector3, to: Vector3, color: Color) -> void:
	var line = SimpleShapes.make_mesh_instance({
		"shape": "box", "size": Vector3(0.035, 0.035, from.distance_to(to)), "albedo_color": color,
		"emission_color": color, "emission_energy": 1.2,
	})
	_relays.add_child(line)
	line.look_at_from_position((from + to) * 0.5, to, Vector3.RIGHT)

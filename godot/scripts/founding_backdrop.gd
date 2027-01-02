extends Node3D

## Backdrop for Day One: six places on the ground at night, after the war.
## Each one is a handful of houses and a lamp, and the lamp says how it is:
## dark while the place is broken, amber once it runs again, blue for yes and
## orange for no. The station is the one light above them.
##
## Hand-placed for a camera that never moves, in the strip that the level's
## panel leaves free on the right (docs/GRAPHICS_GUIDE.md, System 2).

const SimpleShapes = preload("res://scripts/simple_shapes.gd")
const SpaceEnvironment = preload("res://scripts/space_environment.gd")
const Starfield = preload("res://scripts/starfield.gd")

enum {BROKEN, RUNNING, YES, NO}

const LAMP_COLORS = {
	BROKEN: Color("3a2a26"),
	RUNNING: Color("ffc46b"),
	YES: Color("4f8dff"),
	NO: Color("ff8a3c"),
}
const PLACES = [
	Vector3(1.2, 0.0, 0.5), Vector3(4.6, 0.0, 0.0), Vector3(2.6, 0.0, -3.0),
	Vector3(6.4, 0.0, -3.4), Vector3(1.4, 0.0, -7.0), Vector3(5.2, 0.0, -7.6),
]
const HOUSES = [
	[Vector3(-0.7, 0, 0.1), Vector3(0.6, 0.45, 0.5)], [Vector3(0.1, 0, -0.5), Vector3(0.45, 0.8, 0.45)],
	[Vector3(0.8, 0, 0.0), Vector3(0.7, 0.35, 0.5)], [Vector3(-0.2, 0, 0.6), Vector3(0.4, 0.3, 0.4)],
]

var _windows: Array = []  # one material per place
var _lamps: Array = []    # one light per place

func _ready() -> void:
	add_child(SpaceEnvironment.build())
	Starfield.spawn(self)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 4.6, 8.5)
	camera.fov = 60.0
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.2, -4.0), Vector3.UP)
	camera.current = true

	var ground := SimpleShapes.make_mesh_instance({
		"shape": "box", "size": Vector3(70.0, 0.2, 40.0), "albedo_color": Color("2b2622"),
	})
	ground.position = Vector3(0.0, -0.1, -8.0)
	add_child(ground)

	var moonlight := DirectionalLight3D.new()
	moonlight.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	moonlight.light_color = Color("9fb4d8")
	moonlight.light_energy = 0.35
	add_child(moonlight)

	var station := SimpleShapes.make_mesh_instance({
		"shape": "sphere", "radius": 0.16, "emission_color": Color("dfe9ff"), "emission_energy": 2.5,
	})
	station.position = Vector3(4.2, 7.4, -14.0)
	add_child(station)
	for i in PLACES.size():
		_build_place(i)

## `states` has one of the four states for each place.
func show_places(states: Array) -> void:
	for i in states.size():
		var color: Color = LAMP_COLORS[states[i]]
		_windows[i].emission = color
		_windows[i].albedo_color = color.darkened(0.6)
		_lamps[i].light_color = color
		_lamps[i].light_energy = 0.25 if states[i] == BROKEN else 1.6

func _build_place(index: int) -> void:
	var place := Node3D.new()
	place.position = PLACES[index]
	# The same houses, turned, so that no two places look alike.
	place.rotation.y = index * 1.3
	add_child(place)
	var window := StandardMaterial3D.new()
	window.emission_enabled = true
	window.emission_energy_multiplier = 1.3
	_windows.append(window)
	for house in HOUSES:
		var walls := SimpleShapes.make_mesh_instance({"shape": "box", "size": house[1], "albedo_color": Color("6d665f")})
		walls.position = house[0] + Vector3(0.0, house[1].y * 0.5, 0.0)
		place.add_child(walls)
		# A band of light round the walls, just proud of them.
		var band := SimpleShapes.make_mesh_instance({
			"shape": "box", "size": Vector3(house[1].x + 0.02, 0.08, house[1].z + 0.02)})
		band.material_override = window
		band.position = house[0] + Vector3(0.0, house[1].y * 0.65, 0.0)
		place.add_child(band)
	var lamp := SimpleShapes.make_point_light(Color.WHITE, 1.0, 3.5)
	lamp.position = Vector3(0.0, 1.5, 0.3)
	place.add_child(lamp)
	_lamps.append(lamp)

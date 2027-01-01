extends RefCounted

## Helga parked on the Main Hangar Deck (hangar_backdrop.gd).

const HangarBackdrop = preload("res://scripts/hangar_backdrop.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const MainHangarDeck = preload("res://scenes/MainHangarDeck.tscn")

const US = LevelCatalog.AEVORIA_COMMONWEALTH

## The part of the window that the HUD panels leave free, measured on
## screenshots. The panels don't shrink with the window, so the small size is
## the tight one.
const CLEAR := {
	Vector2i(1920, 1200): Rect2(500, 140, 1012, 1040),
	Vector2i(1280, 720): Rect2(498, 140, 377, 580),
}

var runner

func _deck(faction_id: String) -> Node3D:
	var deck = HangarBackdrop.new(faction_id)
	runner.add_child(deck)
	return deck

## Every corner of every mesh of the parked ship, where it is in the room.
func _points(deck: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	for mesh in deck.get_node("ParkedHelga").find_children("*", "MeshInstance3D", true, false):
		for vertex in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			points.append(mesh.global_transform * vertex)
	return points

func test_only_the_commonwealth_deck_has_her() -> void:
	for faction_id in [US, LevelCatalog.OLIGARCH_COMBINE, LevelCatalog.NOMAD_FLOTILLA]:
		var deck = _deck(faction_id)
		runner.check_equal(deck.has_node("ParkedHelga"), faction_id == US, "Helga on %s's deck" % faction_id)
		deck.free()

func test_she_stands_on_the_deck_inside_the_hangar() -> void:
	var deck = _deck(US)
	runner.check(deck.get_node("ParkedHelga").find_child("Body", true, false) != null, "the imported model is in use")
	var low := INF
	var high := -INF
	var out := 0.0
	for point in _points(deck):
		low = minf(low, point.y)
		high = maxf(high, point.y)
		out = maxf(out, absf(point.x))
	runner.check(absf(low) < 0.05, "her wheels are on the floor: %.2f" % low)
	runner.check(high < HangarBackdrop.CEILING_HEIGHT - 3.0, "under the ceiling: %.2f" % high)
	runner.check(out < HangarBackdrop.HANGAR_HALF_WIDTH - 2.0, "between the ribs: %.2f" % out)
	deck.free()

func test_she_is_clear_of_the_panels() -> void:
	var deck = _deck(US)
	# Not added to the tree, so nothing in the scene runs: only its camera is read.
	var scene = MainHangarDeck.instantiate()
	var view: Camera3D = scene.get_node("Camera3D")
	for size in CLEAR:
		var viewport := SubViewport.new()
		viewport.size = size
		runner.add_child(viewport)
		var camera := Camera3D.new()
		camera.transform = view.transform
		camera.fov = view.fov
		viewport.add_child(camera)
		camera.make_current()
		var points := _points(deck)
		var shown := Rect2(camera.unproject_position(points[0]), Vector2.ZERO)
		for point in points:
			shown = shown.expand(camera.unproject_position(point))
		runner.check(CLEAR[size].encloses(shown), "at %s she covers %s, outside %s" % [size, shown, CLEAR[size]])
		runner.check(shown.size.x > CLEAR[size].size.x * 0.5, "and is big enough to see at %s: %s" % [size, shown.size])
		viewport.free()
	scene.free()
	deck.free()

extends RefCounted

## No HUD panel covers another or leaves the window, in a small window and on a
## large screen. The levels here are the Hangar Deck, whose long list reaches
## down to the system log, and a walkthrough, whose violation log reaches
## across to the cycle readout. Every resource is shown as banked, which is the
## Commons box at its tallest.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")

const SCENES = ["res://scenes/MainHangarDeck.tscn", "res://scenes/GovernanceLevel.tscn"]
const SIZES = [Vector2i(1280, 720), Vector2i(1920, 1200)]
const RESOURCES = ["CompliancePoints", "Food", "Gold", "H2O", "Nickel", "O2", "PGM", "Platinum", "Potable Water", "Regolith", "Shield Plating", "Steel", "UHPC Concrete"]

var runner

## The outermost panels: a card inside a panel is part of it.
func _panels(node: Node, found: Array) -> Array:
	for child in node.get_children():
		if child is PanelContainer:
			if child.is_visible_in_tree():
				found.append(child)
		else:
			_panels(child, found)
	return found

func _frames(count: int) -> void:
	for i in count:
		await runner.get_tree().process_frame

func _open(path: String, state: Dictionary) -> Node:
	var level = load(path).instantiate()
	runner.add_child(level)
	await _frames(4)
	runner.get_tree().call_group(FactionHomeBase.COMMONS_PANEL_GROUP, "show_state", state)
	await _frames(4)
	return level

func _close(level: Node) -> void:
	level.queue_free()
	await _frames(2)

## Checks the panels as they stand and returns where they are.
func _check_apart(level: Node, where: String) -> Array:
	var view = level.get_viewport().get_visible_rect()
	var rects = _panels(level, []).map(func(panel): return panel.get_global_rect())
	runner.check(rects.size() >= 5, "%s: the panels are up: %d" % [where, rects.size()])
	for a in rects.size():
		runner.check(view.encloses(rects[a]), "%s: %s is in the window" % [where, rects[a]])
		for b in range(a + 1, rects.size()):
			runner.check(not rects[a].intersects(rects[b]), "%s: %s and %s are apart" % [where, rects[a], rects[b]])
	return rects

func test_panels_stay_apart() -> void:
	var window = runner.get_window()
	var size_before = window.size
	var state = FactionHomeBase.new_state(LevelCatalog.AEVORIA_COMMONWEALTH)
	for resource_name in RESOURCES:
		state["resources"][resource_name] = 100.0
	for path in SCENES:
		var level_name = path.get_file().get_basename()
		var opened = {}
		for size in SIZES:
			window.size = size
			var level = await _open(path, state)
			opened[size] = _check_apart(level, "%s at %s" % [level_name, size])
			await _close(level)
		# F11 resizes the window with the level already open, and that has to
		# end up the same as opening it at that size.
		window.size = SIZES[0]
		var level = await _open(path, state)
		for size in [SIZES[1], SIZES[0]]:
			window.size = size
			await _frames(4)
			var where = "%s resized to %s" % [level_name, size]
			runner.check_equal(_check_apart(level, where), opened[size], where)
		await _close(level)
	window.size = size_before

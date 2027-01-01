extends RefCounted

## The Commons box at the top right of every level (vci_commons_panel.gd).

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const VCICommonsPanel = preload("res://scripts/vci_commons_panel.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH

var runner

func _texts(panel: Node) -> Array:
	return panel.find_children("*", "Label", true, false).map(func(label): return label.text)

func test_panel_follows_the_save() -> void:
	var panel = VCICommonsPanel.new(US)
	runner.add_child(panel)
	runner.check(panel.is_in_group(FactionHomeBase.COMMONS_PANEL_GROUP), "save_state() can reach it")
	var state = FactionHomeBase.new_state(US)
	state["resources"] = {"Food": 2.0, "PGM": 10.0}
	panel.show_state(state)
	var labels = _texts(panel).size()
	runner.check(_texts(panel).has("•  Food: 2.0"), "before: %s" % [_texts(panel)])
	state["resources"]["Food"] = 12.0
	state["resources"]["PGM"] = 0.0
	panel.show_state(state)
	runner.check(_texts(panel).has("•  Food: 12.0") and _texts(panel).has("•  PGM: 0.0"), "after: %s" % [_texts(panel)])
	runner.check(not _texts(panel).has("•  Food: 2.0"), "the old amount is gone")
	runner.check_equal(_texts(panel).size(), labels, "labels")
	panel.queue_free()
	await runner.get_tree().process_frame

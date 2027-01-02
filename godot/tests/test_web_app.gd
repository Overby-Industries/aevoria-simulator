extends RefCounted

## The website lists the game's levels on its download page (web/lib/game.json).
## These keep that list and the game the same, so a new level needs an entry.

const DifficultyTier = preload("res://scripts/difficulty_tier.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const Modifiers = preload("res://scripts/modifiers.gd")

## What the website's accounts call the factions.
const FACTIONS = {
	"commonwealth": LevelCatalog.AEVORIA_COMMONWEALTH,
	"syndicate": LevelCatalog.OLIGARCH_COMBINE,
	"nomads": LevelCatalog.NOMAD_FLOTILLA,
}

var runner

func _web(path: String) -> String:
	return FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../web").simplify_path().path_join(path))

func _game() -> Dictionary:
	return JSON.parse_string(_web("lib/game.json"))

func test_the_website_lists_every_level() -> void:
	var on_site := {}
	for level in _game()["levels"]:
		on_site[level["id"]] = [level["title"], FACTIONS[level["faction"]]]
	var in_game := {}
	for level in LevelCatalog.build_levels():
		if level["kind"] != LevelCatalog.Kind.PRODUCTION:
			in_game[level["id"]] = [level["title"], level["faction_id"]]
	runner.check_equal(on_site, in_game, "levels on the download page")

func test_the_website_knows_every_tiers_goal() -> void:
	var goals := {}
	for level in _game()["levels"]:
		if level.has("tier"):
			goals[int(level["tier"])] = level["id"]
	for tier in DifficultyTier.TIERS.size():
		runner.check_equal(goals.get(tier, ""), DifficultyTier.goal(tier), "tier %d" % tier)

func test_the_website_counts_the_harder_modes() -> void:
	runner.check(Modifiers.ALL.size() == 7 and _game()["features"].any(func(feature): return feature["title"] == "Seven harder modes"), "seven of them")

func test_the_website_uses_the_games_names() -> void:
	var names = _web("lib/factions.ts")
	for faction in [LevelCatalog.OLIGARCH_COMBINE, LevelCatalog.NOMAD_FLOTILLA]:
		runner.check(names.contains("name: '%s'" % LevelCatalog.faction_label(faction)), LevelCatalog.faction_label(faction))

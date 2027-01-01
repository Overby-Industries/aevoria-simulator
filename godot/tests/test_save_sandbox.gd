extends RefCounted

## The tests have a user:// of their own (save_sandbox.gd). A level catching up
## on missed supply cycles is what used to write to the player's save.

const FactionHomeBase = preload("res://scripts/faction_home_base.gd")
const LevelCatalog = preload("res://scripts/level_catalog.gd")
const LevelChrome = preload("res://scripts/level_chrome.gd")
const SolarSystemState = preload("res://scripts/solar_system_state.gd")

const US = LevelCatalog.AEVORIA_COMMONWEALTH

var runner

## On a machine with a saved login or ship name, these show whether user://
## moved before the autoloads looked.
func test_the_autoloads_read_none_of_the_players_files() -> void:
	runner.check_equal(AevoriaAuth.refresh_token, "", "saved login")
	runner.check_equal(PlayerProfile.active_ship_name, PlayerProfile.DEFAULT_SHIP_NAME, "saved ship name")

func test_a_level_writes_to_the_tests_own_folder() -> void:
	var faction_before = LevelContext.current_faction_id
	LevelContext.current_faction_id = US
	var three_days_ago = Time.get_unix_time_from_system() - 3.0 * SolarSystemState.SECONDS_PER_CYCLE
	SolarSystemState.save_state({"claims": {}, "cycle": 5, "last_cycle_time": three_days_ago})
	var chrome = LevelChrome.new()
	runner.add_child(chrome)

	var solar = runner.sandbox.test_dir.path_join("solar_system.json")
	var home = runner.sandbox.test_dir.path_join("factions/%s.json" % US)
	runner.check_equal(SolarSystemState.get_current_cycle(), 8, "the level caught up three days")
	runner.check(FileAccess.file_exists(solar) and FileAccess.file_exists(home), "and saved them in the tests' folder")
	runner.check_equal(runner.sandbox.changes(), [] as Array[String], "the player's folder")

	chrome.queue_free()
	await runner.get_tree().process_frame
	DirAccess.remove_absolute(solar)
	DirAccess.remove_absolute(home)
	LevelContext.current_faction_id = faction_before

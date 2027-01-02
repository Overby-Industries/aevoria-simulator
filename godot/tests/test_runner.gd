extends Node

## Headless tests for the parts of the game that break without a compile
## error: the CUR bindings, the part catalog, and the walkthrough levels.
## Run it from the repo root after building the debug library:
##
##   "<path to godot>/Godot_v4.6.3-stable_win64_console.exe" --headless --path godot res://tests/TestRunner.tscn
##
## It prints one line per test and exits 0 if everything passed, 1 if not.
## Any engine or script error raised while a test runs fails that test too
## (see ErrorTrap), because Godot itself carries on past a SCRIPT ERROR.
##
## The tests get a user:// of their own (save_sandbox.gd), so a player's save
## is neither read nor written, and the run fails if the player's folder changed.
## Godot's own log still goes there unless you add --log-file <path>.
## Headless mode uses a dummy renderer: these tests cannot see how anything
## looks on screen.

const SaveSandbox = preload("res://tests/save_sandbox.gd")

const TEST_SCRIPTS = [
	preload("res://tests/test_commons_panel.gd"),
	preload("res://tests/test_crisis.gd"),
	preload("res://tests/test_cur_bindings.gd"),
	preload("res://tests/test_decommission_level.gd"),
	preload("res://tests/test_difficulty_tiers.gd"),
	preload("res://tests/test_direct_democracy.gd"),
	preload("res://tests/test_drawn_by_lot.gd"),
	preload("res://tests/test_favors.gd"),
	preload("res://tests/test_fine_print.gd"),
	preload("res://tests/test_founding.gd"),
	preload("res://tests/test_general_assembly.gd"),
	preload("res://tests/test_greenhouse.gd"),
	preload("res://tests/test_hangar.gd"),
	preload("res://tests/test_housekeeping.gd"),
	preload("res://tests/test_hud_layout.gd"),
	preload("res://tests/test_shortage.gd"),
	preload("res://tests/test_siege.gd"),
	preload("res://tests/test_signals.gd"),
	preload("res://tests/test_misinformation.gd"),
	preload("res://tests/test_lasting_results.gd"),
	preload("res://tests/test_log_panels.gd"),
	preload("res://tests/test_modifiers.gd"),
	preload("res://tests/test_first_contact.gd"),
	preload("res://tests/test_parts.gd"),
	preload("res://tests/test_quiet_years.gd"),
	preload("res://tests/test_recovery.gd"),
	preload("res://tests/test_save_sandbox.gd"),
	preload("res://tests/test_steady_days.gd"),
	preload("res://tests/test_supply_trade.gd"),
	preload("res://tests/test_standing.gd"),
	preload("res://tests/test_swarms.gd"),
	preload("res://tests/test_treasury_vote.gd"),
	preload("res://tests/test_walkthrough_levels.gd"),
	preload("res://tests/test_web_app.gd"),
]

class ErrorTrap extends Logger:
	var _mutex := Mutex.new()
	var _errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		_errors.append("%s:%d in %s: %s" % [file, line, function, rationale if rationale != "" else code])
		_mutex.unlock()

	func take() -> Array[String]:
		_mutex.lock()
		var taken := _errors.duplicate()
		_errors.clear()
		_mutex.unlock()
		return taken

var sandbox := SaveSandbox.new()
var _trap := ErrorTrap.new()
var _failures: Array[String] = []
var _checks: int = 0

## Here and not in _ready(): the autoloads are ready before this scene is, and
## AevoriaAuth refreshes a saved login, and writes it back, as soon as it is.
func _init() -> void:
	sandbox.enter()

func _ready() -> void:
	if not sandbox.is_safe():
		printerr("No tests run: user:// could not be moved off the player's folder in time.")
		sandbox.discard()
		get_tree().quit(1)
		return
	OS.add_logger(_trap)
	_run.call_deferred()

func _run() -> void:
	var tests_run := 0
	var tests_failed := 0
	for script in TEST_SCRIPTS:
		var suite = script.new()
		suite.runner = self
		for method in suite.get_method_list():
			if not method["name"].begins_with("test_"):
				continue
			_failures.clear()
			_trap.take()
			await suite.call(method["name"])
			for error in _trap.take():
				_failures.append("engine error: " + error)
			tests_run += 1
			var label = "%s.%s" % [script.resource_path.get_file().get_basename(), method["name"]]
			if _failures.is_empty():
				print("PASS  ", label)
			else:
				tests_failed += 1
				print("FAIL  ", label)
				for failure in _failures:
					print("        ", failure)
	OS.remove_logger(_trap)
	var changes := sandbox.changes()
	if not changes.is_empty():
		tests_failed += 1
		print("FAIL  the player's folder changed during the run (or the game was open): ", sandbox.player_dir)
		for change in changes:
			print("        ", change)
	sandbox.discard()
	print("%d tests, %d checks, %d failed" % [tests_run, _checks, tests_failed])
	get_tree().quit(1 if tests_failed > 0 or tests_run == 0 else 0)

func check(condition: bool, what: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(what)

func check_equal(actual, expected, what: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [what, expected, actual])

extends RefCounted

## Keeps the tests away from the player's save. enter() moves user:// to a
## folder made for this run, so the code under test reads and writes there,
## and changes() says what became of the player's own folder in the meantime.
##
## Engine logs are the exception: Godot opens user://logs/godot.log before any
## script runs. Run with --log-file <path> to keep those out too.

const FOLDER := "Aevoria Simulator tests"

var player_dir := ""
var test_dir := ""
var _before := {}
var _late := false

## Call from the main scene's _init(), which runs before any autoload's _ready().
func enter() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	_late = root.get_children().any(func(node): return node.is_node_ready())
	player_dir = OS.get_user_data_dir()
	_before = _contents(player_dir)
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", "%s/%d" % [FOLDER, OS.get_process_id()])
	test_dir = OS.get_user_data_dir()
	discard()   # left by a run that was stopped, if its process id came round again
	DirAccess.make_dir_recursive_absolute(test_dir)

## Whether user:// is this run's own folder, and was before anything read it.
func is_safe() -> bool:
	return not _late and _is_own_folder() and DirAccess.dir_exists_absolute(test_dir) \
			and ProjectSettings.globalize_path("user://").trim_suffix("/") == test_dir

## What was added, altered or removed in the player's folder since enter().
func changes() -> Array[String]:
	var now := _contents(player_dir)
	var found: Array[String] = []
	for path in now:
		if not _before.has(path):
			found.append("added " + path)
		elif _before[path] != now[path]:
			found.append("altered " + path)
	for path in _before:
		if not now.has(path):
			found.append("removed " + path)
	return found

## Removes this run's folder, and the one over it if no other run is using it.
func discard() -> void:
	# Never anything but the folder made here, whatever enter() ended up with.
	if not _is_own_folder():
		return
	_remove(test_dir)
	DirAccess.remove_absolute(test_dir.get_base_dir())

func _is_own_folder() -> bool:
	return test_dir != player_dir and test_dir.ends_with("/%s/%d" % [FOLDER, OS.get_process_id()])

## Every file and folder in dir but Godot's logs, with each file's checksum.
func _contents(dir: String, under := "") -> Dictionary:
	var found := {}
	var access := DirAccess.open(dir.path_join(under))
	if access == null:
		return found
	access.include_hidden = true
	for file in access.get_files():
		found[under.path_join(file)] = FileAccess.get_md5(dir.path_join(under).path_join(file))
	for folder in access.get_directories():
		var path := under.path_join(folder)
		if path == "logs":
			continue
		found[path + "/"] = ""
		found.merge(_contents(dir, path))
	return found

func _remove(dir: String) -> void:
	var access := DirAccess.open(dir)
	if access == null:
		return
	access.include_hidden = true
	for file in access.get_files():
		DirAccess.remove_absolute(dir.path_join(file))
	for folder in access.get_directories():
		_remove(dir.path_join(folder))
	DirAccess.remove_absolute(dir)

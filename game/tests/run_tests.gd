extends SceneTree

# A GDScript runtime error only aborts the function it happens in, and push_error
# or an engine error aborts nothing, so without this such a test would pass.
class ScriptErrors extends Logger:
	var messages: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_ERROR:
			messages.append("%s:%d %s %s" % [file, line, code, rationale])

# A test still waiting after this many physics frames (20 s) fails, instead of hanging the run.
const TIMEOUT_FRAMES := 1200
const TEST_DIR := "user://test_tmp/"  # where Game saves while tests run

# What an aborted or careless test left under the root, where it could take the next one's input.
func _free_leftovers(keep: Array[Node]) -> void:
	for node in root.get_children():
		if node not in keep:
			node.free()

# Before each test: Game starts afresh and writes only under TEST_DIR, whatever the last test left.
func _isolate_game() -> void:
	var game := root.get_node("Game")
	game.store = SaveStore.new(TEST_DIR)
	game.settings_path = TEST_DIR + "settings.json"
	game.settings = Settings.new()
	game.apply_window = func(_full: bool): pass  # the runner's window stays as it is
	game.new_game_state_only()
	game.maps_dir = "res://data/maps/"
	game.no_scene_change = true  # the runner stays put; last_change records
	game.last_change = ""
	for slot in 3:
		DirAccess.remove_absolute(TEST_DIR + "save_%d.json" % slot)

func _run(t: Object, test_name: String, done: Array) -> void:
	await t.call(test_name)  # tests that play effects are coroutines
	done.append(true)

# The player's own files in user://, which no test may touch: name -> [contents, time].
func _player_files() -> Dictionary:
	var found := {}
	for file in DirAccess.get_files_at("user://"):
		if file.match("save_*.json") or file == "settings.json":
			var path := "user://" + file
			found[file] = [FileAccess.get_md5(path), FileAccess.get_modified_time(path)]
	return found

func _initialize() -> void:
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
	var total := 0
	var failed := 0
	var player_files := _player_files()
	var autoloads := root.get_children()
	var slow := "--slow" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	for file in DirAccess.get_files_at("res://tests"):
		if not file.match("test_*.gd"):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			print("FAIL %s: script does not load" % file)
			failed += 1
			continue
		for method in script.new().get_method_list():
			var test_name: String = method.name
			# The slow group (test_slow_*) runs only with `-- --slow`.
			if not test_name.begins_with("test_") or (test_name.begins_with("test_slow_") and not slow):
				continue
			errors.messages.clear()
			_free_leftovers(autoloads)
			_isolate_game()
			var t = script.new()
			if t.has_method("before_each"):
				t.before_each()
			var done := []
			_run(t, test_name, done)
			var frames := 0
			while done.is_empty() and frames < TIMEOUT_FRAMES:
				await physics_frame
				frames += 1
			if done.is_empty():
				t.failures.append("timed out after %d frames" % TIMEOUT_FRAMES)
			total += 1
			var problems: Array = t.failures + errors.messages
			var now := _player_files()
			if now != player_files:
				problems.append("wrote the player's save or settings file in user://")
				player_files = now
			if not problems.is_empty():
				failed += 1
				for problem in problems:
					print("FAIL %s %s: %s" % [file, test_name, problem])
	print("%d tests, %d failed" % [total, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 or total == 0 else 0)

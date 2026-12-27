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

func _run(t: Object, test_name: String, done: Array) -> void:
	await t.call(test_name)  # tests that play effects are coroutines
	done.append(true)

func _initialize() -> void:
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
	var total := 0
	var failed := 0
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
			if not test_name.begins_with("test_"):
				continue
			errors.messages.clear()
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
			if not problems.is_empty():
				failed += 1
				for problem in problems:
					print("FAIL %s %s: %s" % [file, test_name, problem])
	print("%d tests, %d failed" % [total, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 or total == 0 else 0)

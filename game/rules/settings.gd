class_name Settings
extends RefCounted

var speed := 1  # walk speed: 0 slow, 1 normal, 2 fast
var sfx := true
var fullscreen := false

# False if the file could not be written.
func save(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify({"speed": speed, "sfx": sfx,
			"fullscreen": fullscreen}))

# Defaults for whatever a missing or broken file does not give.
static func load_from(path: String) -> Settings:
	var settings := Settings.new()
	var data := SaveStore.read_json(path)
	if data.get("speed") is float:
		settings.speed = clampi(int(data.speed), 0, 2)
	if data.get("sfx") is bool:
		settings.sfx = data.sfx
	if data.get("fullscreen") is bool:
		settings.fullscreen = data.fullscreen
	return settings

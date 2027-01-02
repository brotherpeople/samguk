class_name SaveStore
extends RefCounted

# Save slots 0..2 as JSON files in one folder.

const EMPTY := "비어 있음"  # the summary of a slot without a save

var _dir: String

func _init(dir: String) -> void:
	_dir = dir

# False if the file could not be written.
func write(slot: int, data: Dictionary) -> bool:
	var file := FileAccess.open(_path(slot), FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(data))

# {} for an empty or broken slot.
func read(slot: int) -> Dictionary:
	return read_json(_path(slot))

func summary(slot: int) -> String:
	var meta = read(slot).get("meta")
	if not meta is Dictionary:
		return EMPTY
	return "%s / %s / %s" % [meta.get("chapter", ""), meta.get("place", ""), meta.get("time", "")]

# The object in a JSON file, or {} if there is none. Unlike JSON.parse_string,
# this logs no engine error on bad text.
static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data

# Value checks for data read from a file, whose types are not to be trusted.
static func is_number(value) -> bool:
	return value is float or value is int

static func is_cell(value) -> bool:
	return value is Array and value.size() == 2 and is_number(value[0]) and is_number(value[1])

static func is_strings(value) -> bool:
	return value is Array and value.all(func(x): return x is String)

func _path(slot: int) -> String:
	return _dir.path_join("save_%d.json" % slot)

class_name RulesData
extends RefCounted

var classes: Dictionary
var terrain: Dictionary
var morale: Dictionary
var flag: Dictionary
var nation: Dictionary
var misc: Dictionary

static func load_default() -> RulesData:
	var data: Dictionary = _to_ints(JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")))
	var rules := RulesData.new()
	for key in data:
		rules.set(key, data[key])
	return rules

# JSON numbers parse as float; whole ones become int so counts and costs stay integers.
static func _to_ints(value: Variant) -> Variant:
	if value is Dictionary:
		for key in value:
			value[key] = _to_ints(value[key])
	elif value is float and value == floorf(value):
		return int(value)
	return value

class_name RulesData
extends RefCounted

var classes: Dictionary
var terrain: Dictionary
var morale: Dictionary
var flag: Dictionary
var nation: Dictionary
var misc: Dictionary
var ai: Dictionary
var growth: Dictionary
var equipment: Dictionary  # from items.json
var consumables: Dictionary  # from items.json
var officers: Dictionary  # officers.json
var start_levels: Dictionary  # from items.json: officer id -> level

# Counts, costs and stats. Everything else stays float, so ratios never divide as integers.
const INT_KEYS := ["move", "range_min", "range_max", "atk", "cost", "start", "max", "hit",
		"ally_down", "kill", "waver_at", "waver_move", "min_damage", "level_mult",
		"atk_mult", "ambush_turn", "silla_archer_range", "hold_range",
		"exp_attack", "exp_down", "exp_buff", "exp_goal", "exp_level", "troops_per_level",
		"heal_morale"]

static func load_default() -> RulesData:
	var data: Dictionary = _to_ints(JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")))
	# "def" is a stat for classes but a damage multiplier for terrain, so it is not in INT_KEYS.
	for entry in data.classes.values():
		entry.def = int(entry.def)
	var rules := RulesData.new()
	for key in data:
		rules.set(key, data[key])
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	rules.equipment = items.equipment
	rules.consumables = items.consumables
	rules.start_levels = items.start.levels
	rules.officers = JSON.parse_string(FileAccess.get_file_as_string("res://data/officers.json"))
	return rules

# What the unit's equipment adds of key, 0 without.
func gear(u: Unit, key: String) -> float:
	return equipment.get(u.equip, {}).get(key, 0.0)

# JSON numbers parse as float.
static func _to_ints(data: Dictionary, all_int := false) -> Dictionary:
	for key in data:
		if data[key] is Dictionary:
			_to_ints(data[key], key == "move_cost")
		elif all_int or key in INT_KEYS:
			data[key] = int(data[key])
	return data

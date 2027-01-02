class_name GameState
extends RefCounted

# What survives a scene change and goes into a save slot.

const BAG_SIZE := 4
const KEYS := ["gold", "officers", "equip", "bag", "scene", "player_cell", "city", "open_cities",
		"chapter", "place"]

var gold: int
var officers: Array[String] = []
var levels := {}  # officer id -> int; saves before it have none, as with exp
var exp := {}  # officer id -> int, 0 to 99
var equip := {}  # officer id -> equipment id
var bag := {}  # officer id -> Array[String] of consumable ids
var scene: String
var player_cell := Vector2i(-1, -1)  # (-1, -1): the scene's default
var city: String
var open_cities: Array[String] = []
var chapter: String
var place: String
var flags: Array[String] = []  # what has happened in the story; saves before it have none

static func new_game(items: Dictionary) -> GameState:
	var state := GameState.new()
	state.gold = int(items.start.gold)
	state.officers.assign(items.start.officers)
	state.equip = items.start.equip.duplicate()
	for officer in state.officers:
		var empty: Array[String] = []
		state.bag[officer] = empty
	state._start_levels(items)
	state.scene = "prologue"
	state.city = "hanseong"
	state.chapter = "제3장 붉은 깃발을 꺾어라"
	state.place = "한성"
	return state

func to_dict() -> Dictionary:
	return {
		"gold": gold, "officers": officers.duplicate(), "equip": equip.duplicate(),
		"bag": bag.duplicate(true), "scene": scene, "player_cell": [player_cell.x, player_cell.y],
		"city": city, "open_cities": open_cities.duplicate(), "chapter": chapter, "place": place,
		"flags": flags.duplicate(), "levels": levels.duplicate(), "exp": exp.duplicate(),
	}

# null if a key is missing, a value has the wrong type or a city is not on the map. Numbers may be floats, as parsed from JSON.
static func from_dict(d: Dictionary) -> GameState:
	if not d.has_all(KEYS) or not _valid(d):
		return null
	var state := GameState.new()
	state.gold = int(d.gold)
	state.officers.assign(d.officers)
	state.equip = d.equip.duplicate()
	for officer in d.bag:
		var carried: Array[String] = []
		carried.assign(d.bag[officer])
		state.bag[officer] = carried
	state.scene = d.scene
	state.player_cell = Vector2i(int(d.player_cell[0]), int(d.player_cell[1]))
	state.city = d.city
	state.open_cities.assign(d.open_cities)
	state.chapter = d.chapter
	state.place = d.place
	state.flags.assign(d.get("flags", []))
	var items := SaveStore.read_json("res://data/items.json")
	state._start_levels(items)
	for officer in d.get("levels", {}):
		state.levels[officer] = int(d.levels[officer])
	for officer in d.get("exp", {}):
		state.exp[officer] = int(d.exp[officer])
	state.fill_officers(items)
	return state

# Adds the start officers a save from before them has not.
func fill_officers(items: Dictionary) -> void:
	for officer: String in items.start.officers:
		join(officer, items)

# Adds an officer with their start bag, equipment and level; nothing if already with the army.
func join(officer: String, items: Dictionary) -> void:
	if officer in officers:
		return
	officers.append(officer)
	if not bag.has(officer):
		var empty: Array[String] = []
		bag[officer] = empty
	if items.start.equip.has(officer):
		equip[officer] = items.start.equip[officer]
	levels[officer] = int(items.start.levels.get(officer, 1))
	exp[officer] = 0

func _start_levels(items: Dictionary) -> void:
	for officer in items.start.levels:
		levels[officer] = int(items.start.levels[officer])
		exp[officer] = 0

# Officer id -> {level, exp, equip}, for a new battle.
func officer_records() -> Dictionary:
	var records := {}
	for officer in levels:
		records[officer] = {"level": levels[officer], "exp": exp.get(officer, 0), "equip": equip.get(officer, "")}
	return records

# What BattleState.officer_records() has after a battle.
func take_officers(records: Dictionary) -> void:
	for officer in records:
		levels[officer] = records[officer].level
		exp[officer] = records[officer].exp

func set_flag(flag: String, on: bool) -> void:
	if not on:
		flags.erase(flag)
	elif flag not in flags:
		flags.append(flag)

static func _valid(d: Dictionary) -> bool:
	if not (SaveStore.is_number(d.gold) and SaveStore.is_cell(d.player_cell)
			and SaveStore.is_strings(d.officers) and SaveStore.is_strings(d.open_cities)
			and SaveStore.is_strings(d.get("flags", []))
			and d.equip is Dictionary and d.bag is Dictionary and d.bag.has_all(d.officers)):
		return false
	var saved_levels = d.get("levels", {})
	var saved_exp = d.get("exp", {})
	if not (saved_levels is Dictionary and saved_exp is Dictionary
			and saved_levels.values().all(func(x): return SaveStore.is_number(x) and x >= 1)
			and saved_exp.values().all(func(x): return SaveStore.is_number(x) and x >= 0 and x < 100)):
		return false
	for key in ["scene", "city", "chapter", "place"]:
		if not d[key] is String:
			return false
	var cities := {}
	for id in WorldMap.MAPS:
		cities.merge(SaveStore.read_json("res://data/world/%s.json" % id).cities)
	if not (cities.has(d.city) and d.open_cities.all(func(id): return cities.has(id))):
		return false
	return d.equip.values().all(func(x): return x is String) and d.bag.values().all(SaveStore.is_strings)

extends Node

# Autoload "Game": what lives across scenes, the save slots and the scene changes.

const SETTINGS_PATH := "user://settings.json"
const WORLD := "world"  # state.scene while on the city map

var state: GameState
var settings: Settings
var store: SaveStore
var settings_path := SETTINGS_PATH  # tests point it, and store, elsewhere
var items: Dictionary
var officers: Dictionary  # officers.json: id -> {name, face, cls, might, lead, int, troops}
var battle_dict := {}  # a loaded battle for the battle screen to restore; {} if none
var pending_win := ""  # the scene after the battle is won
var last_roster: Array[String] = []  # the lineup of a lost battle, for its retry; not saved
var march := {}  # {map, win, from, to} for the city map to play before that battle; {} if none
var maps_dir := "res://data/maps/"  # tests point it elsewhere
var no_scene_change := false  # tests: only record where the game would go
var last_change := ""
var apply_window: Callable = _set_window  # tests swap it: they leave the window alone

func _init() -> void:
	items = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	officers = JSON.parse_string(FileAccess.get_file_as_string("res://data/officers.json"))
	settings = Settings.load_from(settings_path)
	store = SaveStore.new("user://")
	new_game_state_only()

# A window is how the project opens, so only full screen has anything to apply.
func _ready() -> void:
	if settings.fullscreen:
		apply_window.call(true)

func new_game() -> void:
	new_game_state_only()
	goto_scene(state.scene)

func new_game_state_only() -> void:
	state = GameState.new_game(items)
	battle_dict = {}
	pending_win = ""
	last_roster = []
	march = {}

# "" or `fallback` for a figure that is not an officer.
func officer_name(id: String, fallback := "") -> String:
	return officers.get(id, {}).get("name", fallback)

# Without a cell the hero stands where the scene's data puts them.
func goto_scene(id: String, cell = null) -> void:
	state.scene = id
	state.player_cell = Vector2i(-1, -1) if cell == null else cell
	_change("res://view/scene.tscn")

func goto_world() -> void:
	state.scene = WORLD
	_change("res://view/world.tscn")

func goto_battle(_map: String, win: String) -> void:  # there is one map so far
	pending_win = win
	_change("res://view/battle.tscn")

# The army's way to a battle as its data gives it, {from, to}; {} where the player walked there.
func march_of(map: String) -> Dictionary:
	return SaveStore.read_json(maps_dir + map + ".json").get("march", {})

# To the city map, which marches the army and goes on to the battle.
func goto_march(map: String, win: String) -> void:
	march = march_of(map).merged({"map": map, "win": win})
	_change("res://view/world.tscn")

func goto_title() -> void:
	_change("res://view/title.tscn")

# battle is {} in a story scene, {map, win, state} in a battle, or {map, win, sortie: true} before
# its sortie screen.
func save(slot: int, battle: Dictionary) -> bool:
	var time := Time.get_datetime_string_from_system(false, true).left(16)  # to the minute
	return store.write(slot, {"meta": {"chapter": state.chapter, "place": state.place, "time": time},
			"state": state.to_dict(), "battle": battle})

# Takes a slot's state without changing the scene. False, changing nothing, for an empty or
# broken slot.
func read_slot(slot: int) -> bool:
	var data := store.read(slot)
	var saved = data.get("state")
	var battle = data.get("battle")
	if not saved is Dictionary or not battle is Dictionary:
		return false
	var loaded := GameState.from_dict(saved)
	if loaded == null:
		return false
	if not battle.is_empty():
		if not (battle.get("map") == "chiyang" and battle.get("win") is String):
			return false
		var sortie = battle.get("sortie")
		if not (sortie is bool and sortie):
			if not BattleState.valid_dict(battle.get("state")):
				return false
			# A unit nobody knows is from before the officers: that battle starts over.
			if not BattleState.known_units(battle.state,
					FileAccess.get_file_as_string("res://data/maps/chiyang.json")):
				battle = {"map": battle.map, "win": battle.win, "sortie": true}
	state = loaded
	battle_dict = battle
	return true

# Goes to where the slot just read was saved.
func goto_saved() -> void:
	if not battle_dict.is_empty():
		goto_battle(battle_dict.map, battle_dict.win)
	elif state.scene == WORLD:
		goto_world()
	else:
		goto_scene(state.scene, state.player_cell)

func slot_lines() -> Array[String]:
	var lines: Array[String] = []
	for slot in 3:
		lines.append("%d. %s" % [slot + 1, store.summary(slot)])
	return lines

# Pixels per frame on the city map and in battle.
func move_px() -> int:
	return [2, 4, 8][settings.speed]

func iso_step() -> Vector2i:
	return Iso.step_px(settings.speed)

# Both hold for this run even when they return false: the file was not written.
func set_speed(i: int) -> bool:
	settings.speed = i
	return settings.save(settings_path)

func toggle_sfx() -> bool:
	settings.sfx = not settings.sfx
	return settings.save(settings_path)

func toggle_fullscreen() -> bool:
	settings.fullscreen = not settings.fullscreen
	apply_window.call(settings.fullscreen)
	return settings.save(settings_path)

func _set_window(full: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full
			else DisplayServer.WINDOW_MODE_WINDOWED)

func _change(path: String) -> void:
	last_change = path
	if not no_scene_change:
		get_tree().change_scene_to_file(path)

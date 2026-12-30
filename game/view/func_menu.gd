class_name FuncMenu
extends Control

# The 기능 menu and the lists under it.

signal sound(key: String)  # for the screen's Fx: a save went through, or a slot or file failed

const BATTLE_AT := Vector2i(12, 44)  # top left of the battle's map window
const SCENE_AT := Vector2i(12, 12)  # top left of the scene window
const SPEEDS: Array[String] = ["느림", "보통", "빠름"]

var list := ListMenu.new()
var battle_save := {}  # in battle, set {map, win, state} before open(); saving stores it
var fx: Fx  # the screen's, to go dark before leaving it; none when the menu stands alone
var _at := SCENE_AT

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)

# A coroutine: "end_turn", "conditions", "saved", "loaded", "quit", or "" if closed.
func open(in_battle: bool) -> String:
	_at = BATTLE_AT if in_battle else SCENE_AT
	while true:
		var entries: Array[String] = []
		if in_battle:
			entries.append_array(["턴 종료", "승리 조건"])
		entries.append_array(["속도", "효과음 끄기" if Game.settings.sfx else "효과음 켜기",
				"저장", "불러오기", "게임 종료"])
		var index: int = await _pick(entries)
		if index < 0:
			return ""
		match entries[index]:
			"턴 종료":
				return "end_turn"
			"승리 조건":
				return "conditions"
			"속도":
				await _pick_speed()
			"저장":
				if await _save(battle_save if in_battle else {}):
					return "saved"
			"불러오기":
				if await _load():
					return "loaded"
			"게임 종료":
				await _go_dark()
				Game.goto_title()
				return "quit"
			_:
				if not Game.toggle_sfx():
					sound.emit("blocked")
	return ""

func _pick(entries: Array[String]) -> int:
	list.open(entries, _at)
	return await list.chosen

func _pick_speed() -> void:
	var entries: Array[String] = []
	for i in SPEEDS.size():
		entries.append(("▶" if i == Game.settings.speed else "  ") + SPEEDS[i])
	var speed: int = await _pick(entries)
	if speed >= 0 and not Game.set_speed(speed):
		sound.emit("blocked")

# A slot that cannot be written only sounds: the slots stay up.
func _save(battle: Dictionary) -> bool:
	while true:
		var slot: int = await _pick(Game.slot_lines())
		if slot < 0:
			return false
		if Game.save(slot, battle):
			sound.emit("accept")
			return true
		sound.emit("blocked")
	return false

# An empty or broken slot only sounds: the slots stay up.
func _load() -> bool:
	while true:
		var slot: int = await _pick(Game.slot_lines())
		if slot < 0:
			return false
		if Game.read_slot(slot):
			await _go_dark()
			Game.goto_saved()
			return true
		sound.emit("blocked")
	return false

func _go_dark() -> void:
	if fx != null:
		await fx.fade(Fx.LEVELS.size() - 1, true)

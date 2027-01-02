class_name FuncMenu
extends Control

# The 기능 menu of the battle, the 저장 and 시스템 lists of the panel, and the lists under them.

signal sound(key: String)  # for the screen's Fx: a save went through, or a slot or file failed

const BATTLE_AT := Vector2i(12, 44)  # top left of the battle's map window
const SCENE_AT := Vector2i(12, 12)  # top left of the scene window
const SPEEDS: Array[String] = ["느림", "보통", "빠름"]
const SFX := "효과음"
const SCREEN := "화면"
const TITLE := "제목으로"
const TITLE_ASK := "제목 화면으로 돌아갑니다.\n저장하지 않은 진행은 사라집니다.\n괜찮습니까?"
const OVERWRITE_ASK := "덮어쓰시겠습니까?"
const SAVED := "저장했습니다"
const SORTIE_ASK := "여기서 저장하시겠습니까?"

var list := ListMenu.new()
var ask := AskBox.new()
var battle_save := {}  # in battle, set {map, win, state} before open(); saving stores it
var fx: Fx  # the screen's, to go dark before leaving it; none when the menu stands alone
var _at := SCENE_AT

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(list)
	ask.z_index = list.z_index
	add_child(ask)

# A coroutine: "end_turn", "conditions", "saved", "loaded", "quit", or "" if closed.
func open(in_battle: bool) -> String:
	_at = BATTLE_AT if in_battle else SCENE_AT
	var keys: Array[String] = []
	if in_battle:
		keys.append_array(["턴 종료", "승리 조건"])
	keys.append_array(["속도", SFX, SCREEN, "저장", "불러오기", TITLE])
	return await _serve(keys, battle_save if in_battle else {})

# Coroutines: the panel's 저장 and 시스템. What they give back is as for open().
func open_save() -> String:
	_at = SCENE_AT
	return await _serve(["저장", "불러오기"] as Array[String], {})

func open_system() -> String:
	_at = SCENE_AT
	return await _serve(["속도", SFX, SCREEN, TITLE] as Array[String], {})

# A coroutine: the save offered before a battle, over once one is made or 아니오 is the answer.
# Closing the slots goes back to the question.
func offer_save(battle: Dictionary) -> void:
	_at = SCENE_AT
	while await ask.ask(SORTIE_ASK):
		if await _save(battle):
			return

# The list of `keys`, again after each choice that does not leave it. SFX and SCREEN read as what they
# will do.
func _serve(keys: Array[String], battle: Dictionary) -> String:
	while true:
		var entries := keys.duplicate()
		var sound_at := keys.find(SFX)
		if sound_at >= 0:
			entries[sound_at] = "효과음 끄기" if Game.settings.sfx else "효과음 켜기"
		var screen_at := keys.find(SCREEN)
		if screen_at >= 0:
			entries[screen_at] = "창 모드" if Game.settings.fullscreen else "전체 화면"
		var index: int = await _pick(entries)
		if index < 0:
			return ""
		match keys[index]:
			"턴 종료":
				return "end_turn"
			"승리 조건":
				return "conditions"
			"속도":
				await _pick_speed()
			"저장":
				if await _save(battle):
					return "saved"
			"불러오기":
				if await _load():
					return "loaded"
			TITLE:
				if await ask.ask(TITLE_ASK):
					await _go_dark()
					Game.goto_title()
					return "quit"
			SFX:
				if not Game.toggle_sfx():
					sound.emit("blocked")
			SCREEN:
				if not Game.toggle_fullscreen():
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
		if Game.store.summary(slot) != SaveStore.EMPTY and not await ask.ask(OVERWRITE_ASK):
			continue
		if Game.save(slot, battle):
			sound.emit("accept")
			await ask.tell(SAVED)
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

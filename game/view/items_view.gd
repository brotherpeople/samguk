class_name ItemsView
extends Control

# 도구 정리: an officer, one of the things he carries, then give it to another officer or throw it
# away. The right button goes one step back.

const NOTHING := "도구가 없습니다"
const FULL := "더 가질 수 없습니다"
const YES := AskBox.YES
const NO := AskBox.NO
const CLOSE := "닫기"

var list := ListMenu.new()
var message: String:  # the window waiting for a click; "" if none
	get:
		return _window.message
var question: String:  # the window waiting for 예 or 아니오; "" if none
	get:
		return _window.question

var _window := AskBox.new()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200  # above the scene and its frame
	visible = false
	add_child(list)
	add_child(_window)

# A coroutine: over when the officers' list is closed.
func open(state: GameState) -> void:
	visible = true
	while true:
		var lines: Array[String] = []
		for id in state.officers:
			lines.append(_carrier(state, id))
		lines.append(CLOSE)
		var who: int = await _pick(lines, "누구의 도구")
		if who < 0 or who == state.officers.size():
			break
		await _serve_officer(state, state.officers[who])
	visible = false

# The things of one officer, again until none is left or the list is closed.
func _serve_officer(state: GameState, officer: String) -> void:
	if state.bag[officer].is_empty():
		await _window.tell(NOTHING)
		return
	while not state.bag[officer].is_empty():
		var names: Array[String] = []
		for id: String in state.bag[officer]:
			names.append(Game.items.consumables[id].name)
		var index: int = await _pick(names, "%s의 주머니" % Game.officer_name(officer, officer))
		if index < 0:
			return
		await _serve_item(state, officer, index, names[index])

# Over when the thing is gone from the officer, or on going back from 건네기 / 버리기.
func _serve_item(state: GameState, officer: String, index: int, item: String) -> void:
	while true:
		var whose := "%s의 %s" % [Game.officer_name(officer, officer), item]
		match await _pick(["건네기", "버리기"] as Array[String], whose):
			0:
				if await _give(state, officer, index, item):
					return
			1:
				if await _window.ask("'%s'%s 버립니다. 괜찮습니까?" % [item, _object_particle(item)]):
					BagOps.drop(state, officer, index)
					return
			_:
				return

# Whether the thing was handed over; false on going back.
func _give(state: GameState, from: String, index: int, item: String) -> bool:
	var others: Array[String] = state.officers.filter(func(id): return id != from)
	while true:
		var lines: Array[String] = []
		for id in others:
			lines.append(_carrier(state, id))
		var to: int = await _pick(lines, "%s%s 누구에게?" % [item, _object_particle(item)])
		if to < 0:
			return false
		if BagOps.give(state, from, index, others[to]) == "":
			return true
		await _window.tell(FULL)
	return false

func _carrier(state: GameState, id: String) -> String:
	return "%s %d/%d" % [Game.officer_name(id, id), state.bag[id].size(), GameState.BAG_SIZE]

# 을 after a final consonant, else 를.
static func _object_particle(word: String) -> String:
	return "을" if (word.unicode_at(word.length() - 1) - 0xAC00) % 28 != 0 else "를"

func _pick(lines: Array[String], title := "") -> int:
	list.open(lines, FuncMenu.SCENE_AT, [] as Array[int], title)
	return await list.chosen

class_name ItemsView
extends Control

# 도구 정리: an officer, one of the things he carries, then give it to another officer or throw it
# away. The right button goes one step back.

signal _answered(yes: bool)

const NOTHING := "도구가 없습니다"
const FULL := "더 가질 수 없습니다"
const MESSAGE_BOX := Rect2(112, 164, 240, 40)  # in the middle of the scene window
const ASK_BOX := Rect2(88, 144, 288, 84)
const YES := Rect2(152, 184, 64, 28)
const NO := Rect2(248, 184, 64, 28)

var list := ListMenu.new()
var message := ""  # the window waiting for a click; "" if none
var question := ""  # the window waiting for 예 or 아니오; "" if none

var _mouse := Vector2(-1, -1)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200  # above the scene and its frame
	visible = false
	add_child(list)

# A coroutine: over when the officers' list is closed.
func open(state: GameState) -> void:
	visible = true
	while true:
		var lines: Array[String] = []
		for id in state.officers:
			lines.append(_carrier(state, id))
		var who: int = await _pick(lines)
		if who < 0:
			break
		await _serve_officer(state, state.officers[who])
	visible = false

# The things of one officer, again until none is left or the list is closed.
func _serve_officer(state: GameState, officer: String) -> void:
	if state.bag[officer].is_empty():
		await _tell(NOTHING)
		return
	while not state.bag[officer].is_empty():
		var names: Array[String] = []
		for id: String in state.bag[officer]:
			names.append(Game.items.consumables[id].name)
		var index: int = await _pick(names)
		if index < 0:
			return
		await _serve_item(state, officer, index, names[index])

# Over when the thing is gone from the officer, or on going back from 건네기 / 버리기.
func _serve_item(state: GameState, officer: String, index: int, item: String) -> void:
	while true:
		match await _pick(["건네기", "버리기"] as Array[String]):
			0:
				if await _give(state, officer, index):
					return
			1:
				if await _ask("'%s'%s 버립니다. 괜찮습니까?" % [item, _object_particle(item)]):
					BagOps.drop(state, officer, index)
					return
			_:
				return

# Whether the thing was handed over; false on going back.
func _give(state: GameState, from: String, index: int) -> bool:
	var others: Array[String] = state.officers.filter(func(id): return id != from)
	while true:
		var lines: Array[String] = []
		for id in others:
			lines.append(_carrier(state, id))
		var to: int = await _pick(lines)
		if to < 0:
			return false
		if BagOps.give(state, from, index, others[to]) == "":
			return true
		await _tell(FULL)
	return false

func _carrier(state: GameState, id: String) -> String:
	return "%s %d/%d" % [Game.officer_name(id), state.bag[id].size(), GameState.BAG_SIZE]

# 을 after a final consonant, else 를.
static func _object_particle(word: String) -> String:
	return "을" if (word.unicode_at(word.length() - 1) - 0xAC00) % 28 != 0 else "를"

func _pick(lines: Array[String]) -> int:
	list.open(lines, FuncMenu.SCENE_AT)
	return await list.chosen

func _tell(line: String) -> void:
	message = line
	queue_redraw()
	await _answered

func _ask(line: String) -> bool:
	question = line
	queue_redraw()
	return await _answered

func _answer(yes: bool) -> void:
	message = ""
	question = ""
	queue_redraw()
	_answered.emit(yes)  # last: the listener may put up the next window

# The lists take their own input; this is for the two windows.
func _input(event: InputEvent) -> void:
	if (message == "" and question == "") or not event is InputEventMouse:
		return
	accept_event()
	if event is InputEventMouseMotion:
		_mouse = event.position
		queue_redraw()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
	if message != "":
		if left or right:
			_answer(false)
	elif left and YES.has_point(event.position):
		_answer(true)
	elif right or left and NO.has_point(event.position):
		_answer(false)

func _draw() -> void:
	if message != "":
		draw_style_box(Hud.box_style(MESSAGE_BOX.size), MESSAGE_BOX)
		_centred(message, MESSAGE_BOX, MESSAGE_BOX.position.y + 12, Hud.Y)
	elif question != "":
		draw_style_box(Hud.box_style(ASK_BOX.size), ASK_BOX)
		_centred(question, ASK_BOX, ASK_BOX.position.y + 16, Hud.W)
		for button: Array in [[YES, "예"], [NO, "아니오"]]:
			var rect: Rect2 = button[0]
			draw_style_box(Hud.box_style(rect.size), rect)
			_centred(button[1], rect, rect.position.y + 6, Hud.Y if rect.has_point(_mouse) else Hud.W)

func _centred(line: String, area: Rect2, y: float, color: Color) -> void:
	var width := Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
	Hud.text(self, Vector2(floorf(area.get_center().x - width / 2), y), line, color)

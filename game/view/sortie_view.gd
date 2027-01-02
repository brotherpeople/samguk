class_name SortieView
extends Control

# 출진 장수 고르기: every officer on the left, the one under the mouse on the right. A click on a row
# puts the officer in or takes them out; 출진 시작 ends it. It takes every mouse event while open.

signal _started

const LEFT := Rect2(8, 8, 232, 384)
const RIGHT := Rect2(248, 8, 384, 384)
const ROW_LINE := 26
const COUNT_AT := Vector2(24, 360)
const START := Rect2(512, 352, 104, 28)
const FACE_AT := Vector2(264, 48)
const FORCED := "꼭 출진해야 합니다"
const FULL := "더 출진할 수 없습니다. 한 명을 먼저 빼 주십시오"

var picked: Array[String] = []  # who goes
var shown := ""  # the officer on the right

var _ids: Array[String] = []  # the rows
var _forced: Array = []
var _max := 0
var _state: GameState
var _mouse := Vector2(-1, -1)
var _rules := RulesData.load_default()
var _faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))
var _window := AskBox.new()
var _fx := Fx.new()  # for the sounds

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	add_child(_fx)
	add_child(_window)
	# The box is placed for the scene window; this screen is the whole 640x400.
	_window.position = (Vector2(320, 200) - AskBox.MESSAGE_BOX.get_center()).floor()

func _ready() -> void:
	_fx.setup_screen()

# A coroutine: over at 출진 시작, with those picked in the order they stand in (see in_order). `last`
# is the lineup picked at first; empty is the recommended one.
func open(info: Dictionary, state: GameState, last: Array[String] = []) -> Array[String]:
	_state = state
	_ids = state.officers.duplicate()
	_forced = info.sortie.forced
	_max = int(info.sortie.max)
	picked.assign(last if not last.is_empty() else info.sortie.recommended)
	shown = _ids[0]
	visible = true
	queue_redraw()
	await _started
	return in_order(picked, info.sortie.recommended, _ids)

# The start cells were drawn up for the recommended order: those picked from it first, in that
# order, then the others in the officers' order.
static func in_order(going: Array, recommended: Array, ids: Array) -> Array[String]:
	var out: Array[String] = []
	out.assign(recommended.filter(func(id): return id in going)
			+ ids.filter(func(id): return id in going and id not in recommended))
	return out

# Puts the officer in or takes them out. "" if that happened, else the notice now up.
func toggle(id: String) -> String:
	var refusal := ""
	if id in _forced:
		refusal = FORCED
	elif id not in picked and picked.size() >= _max:
		refusal = FULL
	if refusal != "":
		_fx.sound("blocked")
		_window.tell(refusal)  # not awaited: the next click closes it
		return refusal
	if id in picked:
		picked.erase(id)
	else:
		picked.append(id)
	_fx.sound("accept")
	queue_redraw()
	return ""

func notice_line() -> String:
	return _window.message

func count_line() -> String:
	return "출진 %d/%d" % [picked.size(), _max]

static func row_rect(i: int) -> Rect2:
	return Rect2(16, 44 + i * ROW_LINE, 216, 24)

# What the right side says about the officer shown, as in 장수 열람.
func lines() -> Array[String]:
	return OfficerView.lines_of(shown, _state, _rules)

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse:
		return
	accept_event()
	if event is InputEventMouseMotion:
		_mouse = event.position
		for i in _ids.size():
			if row_rect(i).has_point(_mouse):
				shown = _ids[i]
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if START.has_point(event.position):
			_fx.sound("accept")
			visible = false
			_started.emit()
			return
		for i in _ids.size():
			if row_rect(i).has_point(event.position):
				shown = _ids[i]
				toggle(_ids[i])
				queue_redraw()

func _draw() -> void:
	if shown == "":
		return
	draw_rect(Rect2(0, 0, 640, 400), Hud.DARK_RED)
	draw_style_box(Hud.box_style(LEFT.size), LEFT)
	draw_style_box(Hud.box_style(RIGHT.size), RIGHT)
	Hud.text(self, Vector2(24, 20), "출진 장수", Hud.C)
	for i in _ids.size():
		_draw_row(i)
	Hud.text(self, COUNT_AT, count_line(), Hud.W)
	Hud.draw_box(self, START, Hud.B)
	Hud.text(self, START.position + Vector2(20, 6), "출진 시작", Hud.Y if START.has_point(_mouse) else Hud.W)
	_draw_officer()

# One who must go is at the 0.7 level: the 0.4 one is for what cannot be used.
func row_color(i: int) -> Color:
	if _ids[i] in _forced:
		return Hud.DIM
	return Hud.Y if row_rect(i).has_point(_mouse) else Hud.W

# A filled square for an officer who goes.
func _draw_row(i: int) -> void:
	var id := _ids[i]
	var rect := row_rect(i)
	var color := row_color(i)
	var mark := Rect2(rect.position + Vector2(8, 6), Vector2(12, 12))
	draw_rect(mark, color)
	if id not in picked:
		draw_rect(mark.grow(-2), Hud.N)
	var line: String = Game.officers[id].name
	if id in _forced:
		line += " (고정)"
	Hud.text(self, rect.position + Vector2(28, 4), line, color)

func _draw_officer() -> void:
	var values := lines()
	Hud.text(self, Vector2(FACE_AT.x, 20), values[0], Hud.Y)
	var face: String = Game.officers[shown].face
	if _faces.has(face):
		draw_texture_rect_region(Hud.FACES, Rect2(FACE_AT, FrameUi.FACE_SIZE),
				Rect2(Vector2(_faces[face] * FrameUi.FACE_SIZE.x, 0), FrameUi.FACE_SIZE))
	var beside := FACE_AT.x + FrameUi.FACE_SIZE.x + 16
	for i in 3:  # class, level, experience beside the face
		Hud.text(self, Vector2(beside, FACE_AT.y + i * 24 + 6), values[1 + i], Hud.W)
	for i in 3:  # might, lead, int in a row
		Hud.text(self, Vector2(FACE_AT.x + i * 104, 144), values[4 + i], Hud.W)
	Hud.text(self, Vector2(FACE_AT.x, 172), values[7], Hud.W)
	Hud.text(self, Vector2(FACE_AT.x, 200), values[8], Hud.W)
	Hud.text(self, Vector2(FACE_AT.x, 236), "소지품", Hud.C)
	for i in range(9, values.size()):
		Hud.text(self, Vector2(FACE_AT.x + 16, 256 + (i - 9) * 20), values[i], Hud.W)

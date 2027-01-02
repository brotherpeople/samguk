class_name OfficerView
extends Control

# 장수 열람: the officers' names on the left, the chosen one on the right. While open it takes every
# mouse event; the right button or 닫기 closes it.

signal closed

const BOX := Rect2(16, 20, 432, 328)  # inside the scene window
const NAME_LINE := 20
const FACE_AT := Vector2(144, 36)
const CLOSE := Rect2(28, 316, 96, 20)

var selected := ""  # the officer shown

var _ids: Array[String] = []
var _mouse := Vector2(-1, -1)
var _rules := RulesData.load_default()
var _faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200  # above the scene and its frame
	visible = false

# A coroutine: over when the window is closed.
func open(ids: Array[String]) -> void:
	_ids = ids.duplicate()
	selected = _ids[0]
	_mouse = Vector2(-1, -1)
	visible = true
	queue_redraw()
	await closed

static func name_rect(i: int) -> Rect2:
	return Rect2(28, 36 + i * NAME_LINE, 96, NAME_LINE)

# The officer's name, class, level, experience, might, lead, int, troops, equipment, then one line
# for each thing carried.
func rows(id: String) -> Array[String]:
	return lines_of(id, Game.state, _rules)

static func lines_of(id: String, state: GameState, rules: RulesData) -> Array[String]:
	var data: Dictionary = Game.officers[id]
	var start: int = int(Game.items.start.levels.get(id, 1))
	var level: int = state.levels.get(id, start)
	var equip: String = state.equip.get(id, "")
	var item: Dictionary = Game.items.equipment.get(equip, {})
	var lines: Array[String] = [data.name, Hud.CLASS_NAMES[data.cls], "레벨 %d" % level,
			"경험치 %d" % state.exp.get(id, 0), "무력 %d" % data.might, "통솔 %d" % data.lead,
			"지력 %d" % data.int,
			# The data's troops are those of the level the officer starts at, as in the battle.
			"병력 %d" % (int(data.troops) + (level - start) * int(rules.growth.troops_per_level)),
			"장비 없음" if item.is_empty() else "장비 %s (%s)" % [item.name, item.effect]]
	for carried: String in state.bag.get(id, []):
		lines.append(Game.items.consumables.get(carried, {}).get("name", carried))
	if lines.size() == 9:
		lines.append("없음")
	return lines

func click(pos: Vector2) -> void:
	if CLOSE.has_point(pos):
		right_click()
		return
	for i in _ids.size():
		if name_rect(i).has_point(pos):
			selected = _ids[i]
			queue_redraw()

func right_click() -> void:
	if visible:
		visible = false
		closed.emit()

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse:
		return
	accept_event()
	if event is InputEventMouseMotion:
		_mouse = event.position
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			right_click()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			click(event.position)

func _draw() -> void:
	if selected == "":
		return
	draw_style_box(Hud.box_style(BOX.size), BOX)
	for i in _ids.size():
		var rect := name_rect(i)
		var color := Hud.Y if _ids[i] == selected or rect.has_point(_mouse) else Hud.W
		Hud.text(self, rect.position + Vector2(4, 2), Game.officers[_ids[i]].name, color)
	Hud.text(self, CLOSE.position + Vector2(4, 2), "닫기", Hud.Y if CLOSE.has_point(_mouse) else Hud.W)
	var face: String = Game.officers[selected].face
	if _faces.has(face):
		draw_texture_rect_region(FrameUi.FACES, Rect2(FACE_AT, FrameUi.FACE_SIZE),
				Rect2(Vector2(_faces[face] * FrameUi.FACE_SIZE.x, 0), FrameUi.FACE_SIZE))
	var lines := rows(selected)
	var beside := FACE_AT.x + FrameUi.FACE_SIZE.x + 16
	for i in 4:  # name, class, level, experience beside the face
		Hud.text(self, Vector2(beside, FACE_AT.y + i * 20 + 2), lines[i], Hud.Y if i == 0 else Hud.W)
	for i in 3:  # might, lead, int in a row
		Hud.text(self, Vector2(FACE_AT.x + i * 96, 128), lines[4 + i], Hud.W)
	Hud.text(self, Vector2(FACE_AT.x, 152), lines[7], Hud.W)
	Hud.text(self, Vector2(FACE_AT.x, 184), lines[8], Hud.W)
	Hud.text(self, Vector2(FACE_AT.x, 216), "소지품", Hud.C)
	for i in range(9, lines.size()):
		Hud.text(self, Vector2(FACE_AT.x + 16, 236 + (i - 9) * 20), lines[i], Hud.W)

class_name FrameUi
extends Node2D

# The frame of a story screen: the border around the scene window, the right panel and the bottom
# band.

signal button_pressed(which: String)  # one of BUTTONS

const WINDOW := Rect2(8, 8, 448, 352)
const PANEL := Rect2(464, 4, 172, 356)
const BAND := Rect2(4, 364, 632, 32)
const BAND_PAD := 12  # beside a band cell's text
# The panel's boxes, from the top: the hero's face, his numbers, the words that can be pressed.
const BOXES: Array[Rect2] = [Rect2(464, 4, 172, 128), Rect2(464, 136, 172, 108), Rect2(464, 248, 172, 112)]
const BUTTONS: Array[String] = ["장수", "도구", "저장", "시스템"]
const BUTTON_SIZE := Vector2(76, 44)
const FACE_SIZE := Vector2(64, 80)
const DIMMED := Color(0.4, 0.4, 0.4)  # a word that does nothing now: white at 0.4
const SHEET := preload("res://assets/story/story_ui.png")
const FACES := preload("res://assets/story/faces.png")

var _info := {}
var _hover := ""  # the word under the mouse
var _enabled := true  # whether pressing a word does anything
var _rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json"))
var _faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))

func _init() -> void:
	z_index = 100  # above the scene

# The words stand two by two in the lowest box.
static func button_rect(i: int) -> Rect2:
	return Rect2(BOXES[2].position + Vector2(10, 12) + Vector2(i % 2, i / 2) * BUTTON_SIZE, BUTTON_SIZE)

# The word at a screen position, or "".
static func button_at(pos: Vector2) -> String:
	for i in BUTTONS.size():
		if button_rect(i).has_point(pos):
			return BUTTONS[i]
	return ""

# The band's cells, "chapter", "building" and "title" from the left, each as wide as its text. The
# title takes the rest of the band, and is left out when that is too narrow; so is an empty text.
static func band_cells(chapter: String, building: String, title_width: float) -> Dictionary:
	var cells := {}
	var x := BAND.position.x
	for entry in [["chapter", chapter], ["building", building]]:
		if entry[1] == "":
			continue
		var width := _width(entry[1]) + 2 * BAND_PAD
		cells[entry[0]] = Rect2(x, BAND.position.y, width, BAND.size.y)
		x += width
	if BAND.end.x - x >= title_width + 2 * BAND_PAD:
		cells["title"] = Rect2(x, BAND.position.y, BAND.end.x - x, BAND.size.y)
	return cells

static func _width(line: String) -> float:
	return Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x

func show_info(face: String, hero: String, gold: int, level: int, place: String, chapter: String,
		building: String) -> void:
	_info = {"face": face, "name": hero, "gold": gold, "level": level, "place": place,
			"chapter": chapter, "building": building}
	queue_redraw()

# The mouse leaving the game window leaves no word lit.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_light("")

# For a window that comes up over the panel and takes the mouse.
func unlight() -> void:
	_light("")

func set_enabled(on: bool) -> void:
	if on != _enabled:
		_enabled = on
		queue_redraw()

func word_color(i: int) -> Color:
	if not _enabled:
		return DIMMED
	return Hud.Y if BUTTONS[i] == _hover else Hud.W

static func level_text(level: int) -> String:
	return "레벨 %d" % level if level >= 1 else ""

func _light(which: String) -> void:
	if which != _hover:
		_hover = which
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_light(button_at(event.position))
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var which := button_at(event.position)
	if which != "":
		get_viewport().set_input_as_handled()
		unlight()
		button_pressed.emit(which)

func _draw() -> void:
	_draw_surround()
	for box in BOXES:
		draw_style_box(Hud.box_style(box.size), box)
	for i in BUTTONS.size():
		var rect := button_rect(i)
		_centred(rect, int(rect.position.y) + 14, BUTTONS[i], word_color(i))
	var title := _sheet("title")
	var cells := band_cells(_info.get("chapter", ""), _info.get("building", ""), title.size.x)
	for cell: Rect2 in cells.values():
		draw_style_box(Hud.box_style(cell.size), cell)
	if cells.has("title"):
		var at: Vector2 = (cells.title.get_center() - title.size / 2).floor()
		draw_texture_rect_region(SHEET, Rect2(at, title.size), title)
	if _info.is_empty():
		return
	var face := Rect2(Vector2(PANEL.get_center().x - FACE_SIZE.x / 2, 18), FACE_SIZE)
	if _faces.has(_info.face):
		draw_texture_rect_region(FACES, face,
				Rect2(Vector2(_faces[_info.face] * FACE_SIZE.x, 0), FACE_SIZE))
	_centred(BOXES[0], 104, _info.name, Hud.Y)
	_centred(BOXES[1], 154, "%d G" % _info.gold, Hud.W)
	_centred(BOXES[1], 182, level_text(_info.level), Hud.W)
	_centred(BOXES[1], 210, "영토 " + _info.place, Hud.W)
	if cells.has("chapter"):
		_centred(cells.chapter, 372, _info.chapter, Hud.Y)
	if cells.has("building"):
		_centred(cells.building, 372, _info.building, Hud.W)

# Fills everything around the scene window and frames it, as the battle does around its map.
func _draw_surround() -> void:
	var frame := WINDOW.grow(2)
	draw_rect(Rect2(0, 0, 640, frame.position.y), Hud.DARK_RED)
	draw_rect(Rect2(0, frame.end.y, 640, 400 - frame.end.y), Hud.DARK_RED)
	draw_rect(Rect2(0, frame.position.y, frame.position.x, frame.size.y), Hud.DARK_RED)
	draw_rect(Rect2(frame.end.x, frame.position.y, 640 - frame.end.x, frame.size.y), Hud.DARK_RED)
	draw_rect(frame.grow(-0.5), Hud.K, false, 1.0)
	draw_rect(WINDOW.grow(0.5), Hud.Y, false, 1.0)

func _centred(area: Rect2, y: int, line: String, color: Color) -> void:
	var width := _width(line)
	Hud.text(self, Vector2(floorf(area.get_center().x - width / 2), y), line, color)

func _sheet(key: String) -> Rect2:
	var r: Array = _rects[key]
	return Rect2(r[0], r[1], r[2], r[3])

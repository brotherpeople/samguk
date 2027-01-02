class_name CountBox
extends Control

# How many of a thing: an arrow up and one down, the total, and 예. While open it takes every
# mouse event.

signal chosen(count: int)  # 0: closed without a choice

const BOX := Rect2(104, 132, 256, 96)  # in the middle of the scene window, above the words
const UP := Rect2(120, 146, 32, 28)
const DOWN := Rect2(120, 186, 32, 28)
const YES := Rect2(280, 166, 64, 28)
const LABEL := Rect2(160, 172, 112, 16)  # the count and the total stand in its middle

var count := 1

var _price := 0
var _most := 0
var _open := false
var _mouse := Vector2(-1, -1)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200  # above the scene and its frame

func open(price: int, most: int, start := 1) -> void:
	_price = price
	_most = most
	count = clampi(start, 1, most)
	_open = true
	queue_redraw()

func is_open() -> bool:
	return _open

func label() -> String:
	return "%d개 합계 %dG" % [count, count * _price]

# One more for 1, one fewer for -1, within 1 and the most.
func step(by: int) -> void:
	if _open:
		count = clampi(count + by, 1, _most)
		queue_redraw()

func confirm() -> void:
	if _open:
		_close(count)

func cancel() -> void:
	if _open:
		_close(0)

func _close(result: int) -> void:
	_open = false
	queue_redraw()
	chosen.emit(result)  # last: the listener may open the box again

func _input(event: InputEvent) -> void:
	if not _open or not event is InputEventMouse:
		return
	accept_event()
	if event is InputEventMouseMotion:
		_mouse = event.position
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT \
				or (event.button_index == MOUSE_BUTTON_LEFT and not BOX.has_point(event.position)):
			cancel()
		elif event.button_index != MOUSE_BUTTON_LEFT:
			pass
		elif UP.has_point(event.position):
			step(1)
		elif DOWN.has_point(event.position):
			step(-1)
		elif YES.has_point(event.position):
			confirm()

func _draw() -> void:
	if not _open:
		return
	draw_style_box(Hud.box_style(BOX.size), BOX)
	_arrow(UP, -1, count < _most)
	_arrow(DOWN, 1, count > 1)
	_centred(label(), LABEL, LABEL.position.y, Hud.W)
	Hud.draw_box(self, YES, Hud.B)
	_centred("예", YES, YES.position.y + 6, Hud.Y if YES.has_point(_mouse) else Hud.W)

# tip: -1 points up, 1 down.
func _arrow(rect: Rect2, tip: int, usable: bool) -> void:
	Hud.draw_box(self, rect, Hud.B)
	var color := Hud.W.darkened(0.6)  # the 0.4 level
	if usable:
		color = Hud.Y if rect.has_point(_mouse) else Hud.W
	var middle := rect.get_center()
	draw_colored_polygon(PackedVector2Array([middle + Vector2(0, 6 * tip),
			middle + Vector2(-8, -6 * tip), middle + Vector2(8, -6 * tip)]), color)

func _centred(line: String, area: Rect2, y: float, color: Color) -> void:
	var width := Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
	Hud.text(self, Vector2(floorf(area.get_center().x - width / 2), y), line, color)

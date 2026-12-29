class_name ListMenu
extends Control

# A vertical list in a thick window. While open it takes every mouse event.

signal chosen(index: int)  # -1: closed without a choice

const LINE := 20
const FRAME := 8  # the window reaches this far outside the lines
const PAD := 8  # left and right of the text
const SCREEN := Vector2i(640, 400)

var lines: Array[String] = []  # empty while closed

var _disabled: Array[int] = []
var _at := Vector2i.ZERO  # top left of the window
var _width := 0  # of a line
var _hover := -1
var _window := Hud.window_style()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200  # above the scene and its frame

# at is the top left of the window; it is moved as needed to stay on screen.
func open(new_lines: Array[String], at: Vector2i, disabled: Array[int] = []) -> void:
	lines = new_lines.duplicate()
	_disabled = disabled.duplicate()
	_hover = -1
	var widest := 0.0
	for line in lines:
		widest = maxf(widest, Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x)
	_width = ceili(widest) + PAD * 2
	var size_px := Vector2i(_width, lines.size() * LINE) + Vector2i(FRAME, FRAME) * 2
	_at = at.clamp(Vector2i.ZERO, SCREEN - size_px)
	queue_redraw()

# The window on screen.
func box() -> Rect2:
	return Rect2(_at, Vector2(_width, lines.size() * LINE) + Vector2(FRAME, FRAME) * 2)

# The line under a screen position, or -1 outside the lines.
func line_at(pos: Vector2) -> int:
	if not Rect2(_at + Vector2i(FRAME, FRAME), Vector2(_width, lines.size() * LINE)).has_point(pos):
		return -1
	return int(pos.y - _at.y - FRAME) / LINE

func click_line(i: int) -> void:
	if i >= 0 and i < lines.size() and not i in _disabled:
		_close(i)

func right_click() -> void:
	if not lines.is_empty():
		_close(-1)

func _close(index: int) -> void:
	lines = []
	queue_redraw()
	chosen.emit(index)  # last: the listener may open the list again

func _input(event: InputEvent) -> void:
	if lines.is_empty() or not event is InputEventMouse:
		return
	accept_event()
	if event is InputEventMouseMotion:
		_hover = line_at(event.position)
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT \
				or (event.button_index == MOUSE_BUTTON_LEFT and not box().has_point(event.position)):
			right_click()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			click_line(line_at(event.position))

func _draw() -> void:
	if lines.is_empty():
		return
	draw_style_box(_window, box())
	for i in lines.size():
		var color := Hud.W
		if i in _disabled:
			color = Hud.W.darkened(0.6)  # the 0.4 level
		elif i == _hover:
			color = Hud.Y
		Hud.text(self, Vector2(_at) + Vector2(FRAME + PAD, FRAME + i * LINE + 2), lines[i], color)

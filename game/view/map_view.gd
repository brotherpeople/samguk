class_name MapView
extends Control

# The clipped map window. Children of `layer` are placed in map pixels.

const ORIGIN := Vector2i(8, 40)
const VIEW := Vector2i(14, 11)
const CELL := 32
const UI := preload("res://assets/ui.png")
const FRAMES: Array[Texture2D] = [
	preload("res://assets/maps/chiyang_0.png"), preload("res://assets/maps/chiyang_1.png")]

var scroll := Vector2i.ZERO  # top left cell shown
var map_size := Vector2i(24, 16)
var layer := Node2D.new()

var _background := Sprite2D.new()
var _range := Node2D.new()
var _range_cells: Array = []
var _range_region: Rect2

func _init() -> void:
	position = ORIGIN
	size = VIEW * CELL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rect: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui.json")).range
	_range_region = Rect2(rect[0], rect[1], rect[2], rect[3])
	_background.texture = FRAMES[0]
	_background.centered = false
	_range.draw.connect(_draw_range)
	add_child(layer)
	layer.add_child(_background)
	layer.add_child(_range)

func _process(_delta: float) -> void:
	_background.texture = FRAMES[UnitSprite.idle_frame()]

func cell_to_screen(c: Vector2i) -> Vector2i:
	return ORIGIN + (c - scroll) * CELL

# The cell under a screen position, or (-1, -1) outside the map window.
func screen_to_cell(pos: Vector2) -> Vector2i:
	if not Rect2(ORIGIN, VIEW * CELL).has_point(pos):
		return Vector2i(-1, -1)
	return Vector2i(pos - Vector2(ORIGIN)) / CELL + scroll

# Scrolls only as far as needed to keep the cell in view.
func follow(c: Vector2i) -> void:
	_scroll_to(scroll.clamp(c - VIEW + Vector2i.ONE, c))

func center(c: Vector2i) -> void:
	_scroll_to(c - VIEW / 2)

func scroll_by(cells: Vector2i) -> void:
	_scroll_to(scroll + cells)

# Which way a screen position on the window's outermost cells points; ZERO elsewhere.
func edge_direction(pos: Vector2) -> Vector2i:
	var c := screen_to_cell(pos)
	if c.x < 0:
		return Vector2i.ZERO
	c -= scroll
	return Vector2i(int(c.x == VIEW.x - 1) - int(c.x == 0), int(c.y == VIEW.y - 1) - int(c.y == 0))

func _scroll_to(to: Vector2i) -> void:
	scroll = to.clamp(Vector2i.ZERO, map_size - VIEW)
	layer.position = -scroll * CELL

func show_range(cells: Dictionary) -> void:
	_range_cells = cells.keys()
	_range.queue_redraw()

func clear_range() -> void:
	show_range({})

func _draw_range() -> void:
	for c: Vector2i in _range_cells:
		_range.draw_texture_rect_region(UI, Rect2(c * CELL, Vector2(CELL, CELL)), _range_region)

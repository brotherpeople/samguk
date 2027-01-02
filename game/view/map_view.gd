class_name MapView
extends Control

# The clipped map window. Children of `layer` are placed in map pixels.

const ORIGIN := Vector2i(8, 40)
const VIEW := Vector2i(14, 11)
const CELL := 32
const FRAMES: Array[Texture2D] = [
	preload("res://assets/maps/chiyang_0.png"), preload("res://assets/maps/chiyang_1.png")]
const DARK: Array[Texture2D] = [
	preload("res://assets/maps/chiyang_dark_0.png"), preload("res://assets/maps/chiyang_dark_1.png")]

var scroll := Vector2i.ZERO  # top left cell shown
var map_size := Vector2i(24, 16)
var layer := Node2D.new()
var marks := Node2D.new()  # blocked and goal cells; the battle view keeps it above the units
var goals: Array[Vector2i] = []  # cells the victory condition asks to be reached

var _background := Sprite2D.new()
var _range := Node2D.new()
var _dim := false  # a range is shown: dark map outside it
var _lit := {}  # cells drawn bright
var _blocked: Array[Vector2i] = []

func _init() -> void:
	position = ORIGIN
	size = VIEW * CELL
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.texture = FRAMES[0]
	_background.centered = false
	_range.draw.connect(_draw_range)
	marks.draw.connect(_draw_marks)
	add_child(layer)
	layer.add_child(_background)
	layer.add_child(_range)
	layer.add_child(marks)

func _process(_delta: float) -> void:
	_show_frame()

func _show_frame() -> void:
	var texture: Texture2D = (DARK if _dim else FRAMES)[UnitSprite.idle_frame()]
	if _background.texture != texture:
		_background.texture = texture
		_range.queue_redraw()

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

# The scroll that puts c in the middle of the window, as far as the map allows.
func center_on(c: Vector2i) -> Vector2i:
	return (c - VIEW / 2).clamp(Vector2i.ZERO, map_size - VIEW)

func center(c: Vector2i) -> void:
	_scroll_to(center_on(c))

func scroll_by(cells: Vector2i) -> void:
	_scroll_to(scroll + cells)

# Whether scroll_by would move the view.
func can_scroll(cells: Vector2i) -> bool:
	return (scroll + cells).clamp(Vector2i.ZERO, map_size - VIEW) != scroll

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

func set_goals(cells: Array[Vector2i]) -> void:
	goals = cells
	marks.queue_redraw()

# Darkens the map outside `cells` and `blocked`, and brackets the blocked ones.
func show_range(cells: Dictionary, blocked: Array[Vector2i] = []) -> void:
	_dim = true
	_lit = cells.duplicate()
	for c in blocked:
		_lit[c] = true
	_blocked = blocked
	_redraw_range()

func clear_range() -> void:
	_dim = false
	_lit = {}
	_blocked = []
	_redraw_range()

func _redraw_range() -> void:
	_show_frame()
	_range.queue_redraw()
	marks.queue_redraw()

func _draw_range() -> void:
	var bright := FRAMES[UnitSprite.idle_frame()]
	for c: Vector2i in _lit:
		var cell := Rect2(c * CELL, Vector2(CELL, CELL))
		_range.draw_texture_rect_region(bright, cell, cell)

func _draw_marks() -> void:
	for c in goals:
		# A 2px line is centred on the rect's edge: inset by 1 to stay inside the cell.
		marks.draw_rect(Rect2(c * CELL + Vector2i.ONE, Vector2i(CELL - 2, CELL - 2)), Hud.Y, false, 2.0)
	for c in _blocked:
		for r in bracket_rects(c):
			marks.draw_rect(r, Hud.RED)

# The corner brackets of a cell that cannot be stopped on, in map pixels: an 8×2 and a 2×8 bar
# 3px in from each corner, clear of the cursor's 3px border and of the unit standing there.
static func bracket_rects(c: Vector2i) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for right in [0, 1]:
		for bottom in [0, 1]:
			var corner := Vector2(c * CELL) + Vector2(right, bottom) * CELL \
					+ (Vector2.ONE - 2 * Vector2(right, bottom)) * 3
			for size: Vector2 in [Vector2(8, 2), Vector2(2, 8)]:
				rects.append(Rect2(corner - Vector2(right, bottom) * size, size))
	return rects

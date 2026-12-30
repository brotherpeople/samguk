class_name ActorSprite
extends Node2D

# One figure in a story scene. Position is the feet, in scene pixels: the centre of its cell when it
# stands. `cell` changes as soon as a step begins, so two figures never claim one cell.

signal stepped  # a step ended
signal walked  # the walk ended, also when it was stopped or its way was shut

const SHEET := preload("res://assets/story/people.png")
const SIZE := Vector2(24, 32)
const FEET := Vector2(12, 29)
const COLUMNS := {"dr": 0, "dl": 2, "ur": 4, "ul": 6}
const ANIM_FRAMES := 4  # one cell at the middle speed

static var _rows: Dictionary

var id: String
var data := {}  # the actor's entry in the scene file
var cell: Vector2i
var facing := "dr":
	set(value):
		facing = value
		queue_redraw()
var can_enter := Callable()  # (cell) -> bool, asked before each step

var _row := 0
var _path: Array[Vector2i] = []  # the cells after the step under way
var _from: Vector2i  # where that step started
var _moving := false
var _empty_walk := false  # walked is still owed for an empty path
var _frames := 0  # walked so far, for the two walk frames

# Draw order: by depth, then by x. Both are small (a scene is at most 32 cells wide).
static func order(c: Vector2i) -> int:
	return Iso.depth(c) * 32 + c.x

func setup(sprite: String, at: Vector2i, toward: String) -> void:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/people.json"))
	_row = int(_rows.get(sprite, 0))
	place(at)
	facing = toward if COLUMNS.has(toward) else "dr"

func place(at: Vector2i) -> void:
	cell = at
	_from = at
	position = Iso.to_px(at)
	z_index = order(at)

# Walks the path, which starts next to `cell`. During a step it takes over when that step ends.
func walk(path: Array[Vector2i]) -> Signal:
	_path = path.duplicate()
	_empty_walk = _path.is_empty() and not _moving
	return walked

func stop_after_step() -> void:
	_path.clear()

func walking() -> bool:
	return _moving or not _path.is_empty()

func face_to(c: Vector2i) -> void:
	if c != cell:
		facing = Iso.facing(cell, c)

# Where the figure can be clicked, in scene pixels.
func hit_rect() -> Rect2:
	return Rect2(position - Vector2(8, 28), Vector2(16, 30))

# The walk picture to draw: 0 standing, 1 mid-stride. It starts mid-stride, so even a walk of one
# cell shows a step.
func frame() -> int:
	return (_frames + ANIM_FRAMES - 1) / ANIM_FRAMES % 2

func step_frame() -> void:
	if _empty_walk:
		_empty_walk = false
		walked.emit()
	if not _moving:
		if _path.is_empty():
			return
		if can_enter.is_valid() and not can_enter.call(_path[0]):
			_path.clear()
			_stand()
			return
		_from = cell
		cell = _path.pop_front()
		facing = Iso.facing(_from, cell)
		_moving = true
		# Drawn with the nearer of the two cells until the step ends.
		z_index = maxi(order(_from), order(cell))
	var target := Vector2(Iso.to_px(cell))
	var step := Game.iso_step()
	position = Vector2(move_toward(position.x, target.x, step.x), move_toward(position.y, target.y, step.y))
	_frames += 1
	queue_redraw()
	if position == target:
		_moving = false
		z_index = order(cell)
		stepped.emit()
		if _path.is_empty():
			_stand()

func _stand() -> void:
	_frames = 0
	queue_redraw()
	walked.emit()

func _physics_process(_delta: float) -> void:
	step_frame()

func _draw() -> void:
	var column: int = COLUMNS[facing] + frame()
	draw_texture_rect_region(SHEET, Rect2(-FEET, SIZE), Rect2(Vector2(column, _row) * SIZE, SIZE))

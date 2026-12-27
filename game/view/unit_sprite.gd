class_name UnitSprite
extends Sprite2D

# One unit on the map. Position is in map pixels.

signal walked
signal blinked

const SHEET := preload("res://assets/units.png")
const SHEET_DIM := preload("res://assets/units_dim.png")
const CELL := 32
const STEP := 4  # pixels per physics frame
const IDLE_MS := 450
const BLINK_FRAMES := 4

var unit: Unit
var held := false  # keeps the drawn facing while the rules run ahead of the animation

var _row := 0
var _path: Array[Vector2i] = []
var _walk_frame := 0
var _facing := 1  # drawn facing
var _empty_walk := false  # walked is still owed for an empty path
var _blink_left := 0  # visibility toggles still to do
var _blink_wait := 0

static func idle_frame() -> int:
	return Time.get_ticks_msec() / IDLE_MS % 2

static func row_key(u: Unit) -> String:
	if u.nation == "baekje" and u.cls == "cavalry" and u.is_leader:
		return "baekje_lord"
	return u.nation + "_" + u.cls

func set_unit(u: Unit) -> void:
	unit = u
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/units.json"))
	_row = int(rows[row_key(u)])
	texture = SHEET
	centered = false
	region_enabled = true
	refresh()

# Snaps to the unit's current state.
func refresh() -> void:
	position = unit.cell * CELL
	visible = unit.alive() and not unit.hidden
	_update_region()

func walk(path: Array[Vector2i]) -> Signal:
	_path = path.duplicate()
	_empty_walk = _path.is_empty()
	return walked

# Turns left (-1) or right (1); 0 keeps the facing.
func face(direction: int) -> void:
	if direction != 0:
		_facing = direction
		_update_region()

func walking() -> bool:
	return not _path.is_empty()

func step_frame() -> void:
	if _empty_walk:
		_empty_walk = false
		walked.emit()
	if _path.is_empty():
		return
	var target := Vector2(_path[0] * CELL)
	if target.x != position.x:
		_facing = int(signf(target.x - position.x))
	position = position.move_toward(target, STEP)
	if position == target:
		_path.pop_front()
		_walk_frame = 1 - _walk_frame
	_update_region()
	if _path.is_empty():
		walked.emit()

func set_dim(on: bool) -> void:
	texture = SHEET_DIM if on else SHEET

func blink(times: int) -> Signal:
	_blink_left = times * 2
	_blink_wait = BLINK_FRAMES
	return blinked

func _physics_process(_delta: float) -> void:
	step_frame()
	if _blink_left > 0:
		_blink_wait -= 1
		if _blink_wait == 0:
			_blink_wait = BLINK_FRAMES
			_blink_left -= 1
			visible = not visible
			if _blink_left == 0:
				blinked.emit()

func _process(_delta: float) -> void:
	_update_region()

# Columns: right f0, right f1, left f0, left f1.
func _update_region() -> void:
	if not walking() and not held:
		_facing = unit.facing
	var column := (0 if _facing > 0 else 2) + (_walk_frame if walking() else idle_frame())
	region_rect = Rect2(column * CELL, _row * CELL, CELL, CELL)

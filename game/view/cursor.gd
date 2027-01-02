class_name Cursor
extends Node2D

# The map cursor and its keyboard and mouse input.

signal moved(cell: Vector2i)
signal stepped  # moved by the direction keys; not by the mouse or jump()
signal accepted(cell: Vector2i)
signal cancelled
signal scrolled  # the view moved under the mouse or back to the cursor

const UI := preload("res://assets/ui.png")
const CELL := 32
const REPEAT_FIRST := 0.25
const REPEAT_NEXT := 0.07
const SCROLL_FRAMES := 8  # physics frames the mouse rests on an edge per scrolled cell
const NO_MOUSE := Vector2(-1, -1)
const NO_CELL := Vector2i(-1, -1)
const ARROW_HOTSPOTS := {"left": Vector2(0, 7), "right": Vector2(15, 7), "up": Vector2(7, 0), "down": Vector2(7, 15)}
const ARROWS := {"ui_left": Vector2i.LEFT, "ui_right": Vector2i.RIGHT,
	"ui_up": Vector2i.UP, "ui_down": Vector2i.DOWN}

var cell := Vector2i.ZERO
var active := true  # takes input
var targets: Array[Vector2i] = []  # when not empty, the only cells the cursor can be on
var arrow := ""  # the mouse cursor shown, "" for the system's own
# Whether the left button is down; tests replace it.
var held := func() -> bool: return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

var _map_view: MapView
var _arrows := {}  # name -> 16×16 Image
var _scaled := {}  # [name, scale] -> [Image, hotspot]
var _scale := 1  # the window's integer scale; the system draws the mouse cursor unscaled
var _held := ""
var _wait := 0.0
var _mouse := NO_MOUSE  # last position of the mouse, until a key is used
var _edge_frames := 0
var _held_frames := 0  # physics frames the left button has been down
var _tap := NO_CELL  # the cell of a press on an edge, until it is let go
var _tap_frames := 0

func setup(map_view: MapView) -> void:
	_map_view = map_view
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui.json"))
	for key: String in layout.arrow:
		var r: Array = layout.arrow[key]
		_arrows[key] = UI.get_image().get_region(Rect2i(r[0], r[1], r[2], r[3]))

# Polled: with the viewport stretch mode the window's size_changed signal does not fire.
func _check_window_scale() -> void:
	var k := arrow_scale(get_window().size)
	if k == _scale:
		return
	_scale = k
	_apply_arrow()

static func arrow_scale(window: Vector2i) -> int:
	return maxi(1, mini(window.x / 640, window.y / 400))

# [image, hotspot] of a cursor enlarged k times, pixels kept square.
static func scaled_arrow(source: Image, hotspot: Vector2, k: int) -> Array:
	var image: Image = source.duplicate()
	image.resize(source.get_width() * k, source.get_height() * k, Image.INTERPOLATE_NEAREST)
	return [image, hotspot * k]

func jump(to: Vector2i) -> void:
	cell = to
	_map_view.follow(cell)
	moved.emit(cell)

func _step(direction: Vector2i) -> void:
	var from := cell
	if targets.is_empty():
		var to := (cell + direction).clamp(Vector2i.ZERO, _map_view.map_size - Vector2i.ONE)
		if to != cell:
			jump(to)
	else:
		jump(targets[posmod(targets.find(cell) + direction.x + direction.y, targets.size())])
	if cell != from:
		stepped.emit()

func _hover(to: Vector2i) -> bool:
	if to.x < 0 or not (targets.is_empty() or to in targets):
		return false
	if to != cell:
		jump(to)
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
	elif event is InputEventKey:
		_mouse = NO_MOUSE
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and active and _tap_frames <= SceneView.TAP_FRAMES and _hover(_tap):
			get_viewport().set_input_as_handled()
			accepted.emit(cell)
		_tap = NO_CELL
	if not active:
		return
	if event is InputEventMouseMotion:
		_hover(_map_view.screen_to_cell(event.position))
		return
	if event is InputEventMouseButton and event.pressed:
		var way := _map_view.edge_direction(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT and _map_view.can_scroll(way):
			# It may be held for speed: it clicks on release, if soon.
			get_viewport().set_input_as_handled()
			_tap = _map_view.screen_to_cell(event.position)
			_tap_frames = 0
			return
		if event.button_index == MOUSE_BUTTON_LEFT and _hover(_map_view.screen_to_cell(event.position)):
			get_viewport().set_input_as_handled()
			accepted.emit(cell)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			cancelled.emit()
		return
	for action: String in ARROWS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			_held = action
			_wait = REPEAT_FIRST
			_step(ARROWS[action])
			return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_map_view.follow(cell)  # the minimap may have moved the view off the cursor
		scrolled.emit()
		accepted.emit(cell)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()

# The mouse leaving the game window stops the edge scrolling.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse = NO_MOUSE

func _physics_process(_delta: float) -> void:
	_held_frames = _held_frames + 1 if held.call() else 0
	_tap_frames += 1
	var direction := _map_view.edge_direction(_mouse) if active else Vector2i.ZERO
	if is_inside_tree():
		_check_window_scale()
	_show_arrow(direction)
	if direction == Vector2i.ZERO:
		_edge_frames = 0
		return
	_edge_frames += 1
	if _edge_frames < SCROLL_FRAMES / (SceneView.HELD_MULT if _held_frames > SceneView.TAP_FRAMES else 1):
		return
	_edge_frames = 0
	var before := _map_view.scroll
	_map_view.scroll_by(direction)
	if _map_view.scroll != before:
		_hover(_map_view.screen_to_cell(_mouse))
		scrolled.emit()

# The mouse cursor points the way the edge scrolls; a corner shows left or right.
func _show_arrow(direction: Vector2i) -> void:
	var shape := ""
	if direction.x != 0:
		shape = "left" if direction.x < 0 else "right"
	elif direction.y != 0:
		shape = "up" if direction.y < 0 else "down"
	if shape == arrow:
		return
	arrow = shape
	_apply_arrow()

func _apply_arrow() -> void:
	if arrow == "":
		Input.set_custom_mouse_cursor(null)
		return
	var key := [arrow, _scale]
	if not _scaled.has(key):
		_scaled[key] = scaled_arrow(_arrows[arrow], ARROW_HOTSPOTS[arrow], _scale)
	Input.set_custom_mouse_cursor(_scaled[key][0], Input.CURSOR_ARROW, _scaled[key][1])

func _process(delta: float) -> void:
	queue_redraw()
	if not active or _held == "" or not Input.is_action_pressed(_held):
		_held = ""
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait += REPEAT_NEXT
		_step(ARROWS[_held])

# A solid 3px box inside the cell: 1px of K around 2px of W.
func _draw() -> void:
	var box := Rect2(cell * CELL, Vector2(CELL, CELL))
	for i in 3:  # 1px rings, outermost first, as filled bars so that no pixel is off
		var r := box.grow(-i)
		var color := Hud.K if i == 0 else Hud.W
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), color)
		draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
		draw_rect(Rect2(r.position, Vector2(1, r.size.y)), color)
		draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), color)

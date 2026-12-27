class_name ActionMenu
extends Node2D

# One-step action menu in a HUD window; Hud.open_menu drives it.

signal chosen(option: String)
signal cancelled

const LINE := 24
const WIDTH := 96
const FRAME := 8  # the window reaches this far outside the lines

var _options: Array = []
var _index := 0
var _window := Hud.window_style()

func open(options: Array) -> void:
	_options = options
	_index = 0
	queue_redraw()

func close() -> void:
	_options = []
	queue_redraw()

# The line under a position relative to the menu, or -1 outside it.
func index_at(local_pos: Vector2) -> int:
	if not Rect2(0, 0, WIDTH, _options.size() * LINE).has_point(local_pos):
		return -1
	return int(local_pos.y) / LINE

func _draw() -> void:
	if _options.is_empty():
		return
	draw_style_box(_window, Rect2(0, 0, WIDTH, _options.size() * LINE).grow(FRAME))
	for i in _options.size():
		var at := Vector2(8, i * LINE + 4)
		if i == _index:
			Hud.text(self, at, "▶", Hud.Y)
		Hud.text(self, at + Vector2(16, 0), _options[i], Hud.Y if i == _index else Hud.W)

func _unhandled_input(event: InputEvent) -> void:
	if _options.is_empty():
		return
	if event is InputEventMouseMotion:
		var line := index_at(event.position - position)
		if line >= 0:
			_index = line
			queue_redraw()
		return
	var click: int = event.button_index if event is InputEventMouseButton and event.pressed else 0
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_index = posmod(_index + (1 if event.is_action_pressed("ui_down") else -1), _options.size())
		queue_redraw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or click == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if click == MOUSE_BUTTON_LEFT:
			var line := index_at(event.position - position)
			if line < 0:
				return
			_index = line
		var option: String = _options[_index]
		close()
		chosen.emit(option)
	elif event.is_action_pressed("ui_cancel") or click == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		close()
		cancelled.emit()

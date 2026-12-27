class_name ActionMenu
extends Node2D

# One-step action menu: plain lines of text. To be replaced by the HUD window.

signal chosen(option: String)
signal cancelled

const LINE := 24
const WIDTH := 96

var _options: Array = []
var _index := 0
var _labels: Array[Label] = []

func open(options: Array) -> void:
	close()
	_options = options
	_index = 0
	for i in options.size():
		var label := Label.new()
		label.position = Vector2(0, i * LINE)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels.append(label)
	_show_index()

func close() -> void:
	for label in _labels:
		label.queue_free()
	_labels.clear()
	_options = []

# The line under a position relative to the menu, or -1 outside it.
func index_at(local_pos: Vector2) -> int:
	if not Rect2(0, 0, WIDTH, _options.size() * LINE).has_point(local_pos):
		return -1
	return int(local_pos.y) / LINE

func _show_index() -> void:
	for i in _labels.size():
		_labels[i].text = ("▶ " if i == _index else "    ") + _options[i]

func _unhandled_input(event: InputEvent) -> void:
	if _options.is_empty():
		return
	if event is InputEventMouseMotion:
		var line := index_at(event.position - position)
		if line >= 0:
			_index = line
			_show_index()
		return
	var click: int = event.button_index if event is InputEventMouseButton and event.pressed else 0
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_index = posmod(_index + (1 if event.is_action_pressed("ui_down") else -1), _options.size())
		_show_index()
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

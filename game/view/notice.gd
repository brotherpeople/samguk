class_name Notice
extends Node

# Holds the input while a message or popup is up, until accept, cancel, a click or a time limit.
# It only waits; the Hud draws what is shown.

signal closed

# Marks the current event as handled; tests, whose nodes are outside the tree, replace it.
var consume := func(): get_viewport().set_input_as_handled()

var _open := false
var _left := 0  # physics frames to go; 0 for no limit

# Await the returned signal. frames = 0 waits for the player.
func wait(frames: int) -> Signal:
	_open = true
	_left = frames
	return closed

func _physics_process(_delta: float) -> void:
	if _open and _left > 0:
		_left -= 1
		if _left == 0:
			_close()

# Before everything else, so nothing reaches the map behind.
func _input(event: InputEvent) -> void:
	if not _open or not (event is InputEventKey or event is InputEventMouseButton):
		return
	consume.call()
	var click: bool = event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	if click or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_close()

func _close() -> void:
	_open = false
	closed.emit()

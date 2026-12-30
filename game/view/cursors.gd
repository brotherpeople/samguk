extends Node

# Autoload "Cursors": the mouse pointer in the game's own pictures, drawn at the window's integer
# scale, and the name tag that goes with it. Screens say which pointer; "arrow" until they do.

const SHEET := preload("res://assets/story/story_ui.png")
const BASE := Vector2i(640, 400)
const HOTSPOTS := {"arrow": Vector2(1, 1), "hand": Vector2(10, 1), "next": Vector2(10, 1)}

# A name on black in a thin frame, over what the mouse is on. Drawn in screen coordinates.
class NameTag extends Node2D:
	const GAP := 4  # above the head
	const FRAME := Color("bbaa99")  # h

	var text := ""
	var box := Rect2()

	func _init() -> void:
		z_index = 160  # above the frame and the windows, under the lists
		visible = false

	# `head` is the middle of the top of what is named; the tag is pushed to stay within bounds.
	func show_over(label: String, head: Vector2, bounds: Rect2) -> void:
		var width := Hud.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		var size := Vector2(ceilf(width) + 6, 18)
		var at := (head - Vector2(floorf(size.x / 2), size.y + GAP)).floor()
		var next := Rect2(at.clamp(bounds.position, bounds.end - size), size)
		if visible and label == text and next == box:
			return
		text = label
		box = next
		visible = true
		queue_redraw()

	func _draw() -> void:
		draw_rect(box, Hud.K)
		draw_rect(box.grow(-0.5), FRAME, false, 1.0)
		Hud.text(self, box.position + Vector2(3, 1), text, Hud.W)

var kind := "arrow"
var size := Vector2i.ZERO  # of the picture last set

var _factor := 0  # of the picture last set

var _rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json"))

# The stretch's integer scale for a window of this size; a cursor picture is at most 256 wide.
static func factor(window: Vector2i) -> int:
	return clampi(mini(window.x / BASE.x, window.y / BASE.y), 1, 8)

func _ready() -> void:
	_apply()

# Polled: with the "viewport" stretch the root's size_changed does not fire when the window is resized.
func _process(_delta: float) -> void:
	if factor(get_tree().root.size) != _factor:
		_apply()

# "arrow", "hand" or "next".
func set_kind(to: String) -> void:
	if to != kind:
		kind = to
		_apply()

func _apply() -> void:
	_factor = factor(get_tree().root.size)
	var r: Array = _rects["cursor_" + kind]
	var image := SHEET.get_image().get_region(Rect2i(r[0], r[1], r[2], r[3]))
	image.resize(image.get_width() * _factor, image.get_height() * _factor, Image.INTERPOLATE_NEAREST)
	size = image.get_size()
	Input.set_custom_mouse_cursor(image, Input.CURSOR_ARROW, HOTSPOTS[kind] * _factor)

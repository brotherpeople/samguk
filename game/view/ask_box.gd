class_name AskBox
extends Control

# A message that waits for a click, or a question with 예 and 아니오. While either is up it takes
# every mouse event.

signal _answered(yes: bool)

const MESSAGE_BOX := Rect2(112, 164, 240, 40)  # in the middle of the scene window
const ASK_BOX := Rect2(88, 144, 288, 84)  # for a one line question; it grows up and to the sides
const ASK_PAD := 16  # above the question, and at least this beside its widest line
const LINE := 20
const YES := Rect2(152, 184, 64, 28)
const NO := Rect2(248, 184, 64, 28)

var message := ""  # the window waiting for a click; "" if none
var question := ""  # the window waiting for 예 or 아니오, lines split by \n; "" if none

var _mouse := Vector2(-1, -1)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

# A coroutine: over at the next click.
func tell(line: String) -> void:
	message = line
	queue_redraw()
	await _answered

# A coroutine: true for 예.
func ask(line: String) -> bool:
	question = line
	queue_redraw()
	return await _answered

func answer(yes: bool) -> void:
	message = ""
	question = ""
	queue_redraw()
	_answered.emit(yes)  # last: the listener may put up the next window

# The window of a message, wider for a long one.
static func message_box(line: String) -> Rect2:
	var wider := maxf(0, ceilf((_width(line) + 2 * ASK_PAD - MESSAGE_BOX.size.x) / 2))
	return MESSAGE_BOX.grow_individual(wider, 0, wider, 0)

# The window of a question.
static func box_for(line: String) -> Rect2:
	var widest := 0.0
	for part in line.split("\n"):
		widest = maxf(widest, _width(part))
	var wider := maxf(0, ceilf((widest + 2 * ASK_PAD - ASK_BOX.size.x) / 2))
	return ASK_BOX.grow_individual(wider, line.count("\n") * LINE, wider, 0)

static func _width(line: String) -> float:
	return Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x

func _input(event: InputEvent) -> void:
	if (message == "" and question == "") or not event is InputEventMouse:
		return
	accept_event()
	if event is InputEventMouseMotion:
		_mouse = event.position
		queue_redraw()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var left: bool = event.button_index == MOUSE_BUTTON_LEFT
	var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
	if message != "":
		if left or right:
			answer(false)
	elif left and YES.has_point(event.position):
		answer(true)
	elif right or left and NO.has_point(event.position):
		answer(false)

func _draw() -> void:
	if message != "":
		var box := message_box(message)
		draw_style_box(Hud.box_style(box.size), box)
		_centred(message, box, box.position.y + 12, Hud.Y)
	elif question != "":
		var box := box_for(question)
		draw_style_box(Hud.box_style(box.size), box)
		var lines := question.split("\n")
		for i in lines.size():
			_centred(lines[i], box, box.position.y + ASK_PAD + i * LINE, Hud.W)
		for button: Array in [[YES, "예"], [NO, "아니오"]]:
			var rect: Rect2 = button[0]
			Hud.draw_box(self, rect, Hud.B)
			_centred(button[1], rect, rect.position.y + 6, Hud.Y if rect.has_point(_mouse) else Hud.W)

func _centred(line: String, area: Rect2, y: float, color: Color) -> void:
	Hud.text(self, Vector2(floorf(area.get_center().x - _width(line) / 2), y), line, color)

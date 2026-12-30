class_name DialogBox
extends Node2D

# The wide window of a story scene: a face, a name and words typed out, or a picture with words under
# it. Drawn in screen coordinates. While words are up it takes every mouse button.

signal advanced  # a page was passed
signal finished  # the last page was passed

const SIZE := Vector2(448, 96)
const TOP_Y := 8
const BOTTOM_Y := 264
const FACE_AT := Vector2(8, 8)  # inside the window, as are the rest
const NAME_AT := Vector2(80, 8)
const BODY_AT := Vector2(80, 28)
const NARRATION_AT := Vector2(48, 18)  # no face or name: the words are centred
const LINE := 20
const CHARS_PER_FRAME := 2
const HOLD_FRAMES := 20  # a right button down longer than this is a hold, not a click

var fast := false  # the right button is held: a page a frame
var _held := -1  # frames the right button has been down; -1 while up
var at := Vector2(FrameUi.WINDOW.position.x, BOTTOM_Y)  # top left of the window

var _face := ""
var _name := ""
var _narration := false  # the window is black behind it; stays up after its words until clear() or say()
var _picture: Texture2D  # of a narration, or null for words on black
var _pages: Array[String] = []
var _page := 0
var _shown := 0  # characters of the page typed so far
var _open := false  # words are waiting to be passed

var _rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json"))
var _faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))

func _init() -> void:
	z_index = 150  # above the frame, under the lists
	visible = false

# Await the returned signal. An unknown face, such as "", leaves its place empty.
func say(face: String, speaker: String, text: String, on_top: bool) -> Signal:
	_narration = false
	_picture = null
	_face = face
	_name = speaker
	return _start(text, TOP_Y if on_top else BOTTOM_Y)

# Without an image the words stand on black.
func narrate(image: String, text: String) -> Signal:
	show_picture(image)
	return _start(text, BOTTOM_Y)

# A narration's picture alone, before its words; a scene fades in on it.
func show_picture(image: String) -> void:
	_narration = true
	_picture = null if image.is_empty() else load("res://assets/story/%s.png" % image)
	_face = ""
	_name = ""
	_open = false
	visible = true
	queue_redraw()

func has_picture() -> bool:
	return _picture != null

func clear() -> void:
	_open = false
	_narration = false
	_picture = null
	visible = false

# Shows the rest of the page, or if it is all there, goes on to the next one.
func next() -> void:
	if not _open:
		return
	if _shown < _pages[_page].length():
		_shown = _pages[_page].length()
		queue_redraw()
		return
	advanced.emit()
	if _page + 1 < _pages.size():
		_page += 1
		_shown = 0
		queue_redraw()
		return
	_open = false
	visible = _narration
	finished.emit()  # last: the listener may open the box again

# Words are up and have to be passed.
func waiting() -> bool:
	return _open

# The part of the page typed so far.
func shown_text() -> String:
	return _pages[_page].left(_shown) if _open else ""

func _start(text: String, y: int) -> Signal:
	_pages = DialogLayout.pages(text)
	_page = 0
	_shown = 0
	at.y = y
	_open = not _pages.is_empty()
	visible = _open or _narration
	queue_redraw()
	if not _open:
		finished.emit.call_deferred()  # nothing to pass, once the caller is waiting
	return finished

# Forgets a held right button, when something else will get its release.
func release_right() -> void:
	_held = -1
	fast = false

func _physics_process(_delta: float) -> void:
	if _held >= 0:
		_held += 1
		fast = _held > HOLD_FRAMES
	if fast:
		next()
		next()
	elif _open and _shown < _pages[_page].length():
		_shown += CHARS_PER_FRAME
		queue_redraw()

# Before everything else, so nothing reaches the scene behind. The right button is noted even while
# no words are up: it may be held from one line to the next.
func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_held = 0
		else:
			release_right()
	if not _open:
		return
	get_viewport().set_input_as_handled()
	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		next()

func _draw() -> void:
	if _narration:
		var window := FrameUi.WINDOW
		draw_rect(window, Hud.K)
		if _picture != null:
			var above := Vector2(window.size.x, BOTTOM_Y - window.position.y)
			draw_texture(_picture, window.position + ((above - _picture.get_size()) / 2).floor())
		if not _open:
			return
	var r: Array = _rects.dialog
	draw_texture_rect_region(FrameUi.SHEET, Rect2(at, SIZE), Rect2(r[0], r[1], r[2], r[3]))
	if _faces.has(_face):
		draw_texture_rect_region(FrameUi.FACES, Rect2(at + FACE_AT, FrameUi.FACE_SIZE),
				Rect2(Vector2(_faces[_face] * FrameUi.FACE_SIZE.x, 0), FrameUi.FACE_SIZE))
	Hud.text(self, at + NAME_AT, _name, Hud.Y)
	var body := at + (NARRATION_AT if _narration else BODY_AT)
	var lines := shown_text().split("\n")
	for i in lines.size():
		Hud.text(self, body + Vector2(0, i * LINE), lines[i], Hud.W)

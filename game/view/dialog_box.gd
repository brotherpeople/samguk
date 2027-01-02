class_name DialogBox
extends Node2D

# The two wide windows of a story scene, at the top and the bottom: a face, a name and words typed
# out, or a picture with narration or speech under it. Drawn in screen coordinates. While words are up it takes
# every mouse button.

signal advanced  # a page was passed
signal finished  # the last page was passed

const SIZE := Vector2(448, 108)
const TOP_Y := 8
const BOTTOM_Y := 252
const TEXT_INSET := 16  # from the outer edge to the words: the 8px frame and 8 more
const FACE_AT := Vector2(12, 14)  # inside the window, as are the rest; the picture may sit nearer the edge
const NAME_AT := Vector2(88, TEXT_INSET)
const BODY_AT := Vector2(88, 34)
const NARRATION_AT := Vector2(32, 26)  # no face or name
const MARK_AT := SIZE - Vector2(8 + TEXT_INSET, 8 + TEXT_INSET)  # the 8x8 end marker
const BLINK_FRAMES := 16
const DIM := Color(0.7, 0.7, 0.7)  # the box of whoever spoke before
const LINE := 20
const CHARS_PER_FRAME := 2
const HOLD_FRAMES := 20  # a right button down longer than this is a hold, not a click
const TAIL_INSET := 24  # the tail's middle stays this far from the window's sides
const TAIL_LAP := 8  # rows of the tail over the border: its neck, the whole depth of the frame

var fast := false  # the right button is held: a page a frame
var _held := -1  # frames the right button has been down; -1 while up
var window := FrameUi.WINDOW:  # the boxes stand at its top and bottom
	set(value):
		window = value
		_place()
var at := Vector2(FrameUi.WINDOW.position.x, BOTTOM_Y)  # top left of the window being spoken in
var keeps := false  # a script is on: a window stays after its words until clear()

# One of the two windows.
class Box extends Node2D:
	var face := ""
	var speaker := ""
	var words := ""  # as far as typed
	var tail_x := -1  # of the speaker's figure, inside the scene window; -1 for no tail
	var figure: ActorSprite  # the scene keeps tail_x on it; null for none
	var plain := false  # narration: no face or name, wider words

var _boxes: Array[Box] = [Box.new(), Box.new()]  # by TalkSlots.TOP, BOTTOM
var _live := _boxes[TalkSlots.BOTTOM]
var _blink := 0  # frames since the page was all there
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
	for pane in _boxes:
		pane.visible = false
		pane.draw.connect(_draw_box.bind(pane))
		add_child(pane)
	_place()

func _place() -> void:
	_boxes[TalkSlots.TOP].position = window.position
	_boxes[TalkSlots.BOTTOM].position = Vector2(window.position.x, window.end.y - SIZE.y)
	at = _boxes[TalkSlots.BOTTOM].position

# Await the returned signal. An unknown face, such as "", leaves its place empty. slot is
# TalkSlots.TOP or BOTTOM; what the other window said last stays up, darker. tail_x points the
# window's tail at a figure.
func say(face: String, speaker: String, text: String, slot: int, tail_x := -1) -> Signal:
	if _narration and _picture == null:  # words on black; a picture stays up
		clear()
	elif not _narration and _boxes[TalkSlots.BOTTOM].plain:
		_boxes[TalkSlots.BOTTOM].visible = false  # narration told over the scene does not linger
	return _start(face, speaker, text, slot, tail_x, false)

# Without an image the words stand on black.
func narrate(image: String, text: String) -> Signal:
	show_picture(image)
	return _start("", "", text, TalkSlots.BOTTOM, -1, true)

# Narration over the scene as it is: the bottom window alone.
func tell(text: String) -> Signal:
	clear()
	return _start("", "", text, TalkSlots.BOTTOM, -1, true)

# A picture alone, or black for "", before any words; a scene fades in on it.
func show_picture(image: String) -> void:
	_narration = true
	_picture = null if image.is_empty() else load("res://assets/story/%s.png" % image)
	_open = false
	close_windows()
	visible = true
	queue_redraw()

func has_picture() -> bool:
	return _picture != null

# A narration's black or picture is up.
func narrating() -> bool:
	return _narration

func box(slot: int) -> Box:
	return _boxes[slot]

# Both windows go; a narration's picture stays.
func close_windows() -> void:
	_open = false
	for pane in _boxes:
		pane.visible = false
	visible = _narration

func clear() -> void:
	_narration = false
	_picture = null
	close_windows()

# Shows the rest of the page, or if it is all there, goes on to the next one.
func next() -> void:
	if not _open:
		return
	if _shown < _pages[_page].length():
		_shown = _pages[_page].length()
		_typed()
		return
	advanced.emit()
	if _page + 1 < _pages.size():
		_page += 1
		_shown = 0
		_typed()
		return
	_open = false
	if _narration or not keeps:
		close_windows()
	else:
		_live.queue_redraw()  # without its marker
	finished.emit()  # last: the listener may open the box again

# Words are up and have to be passed.
func waiting() -> bool:
	return _open

# The part of the page typed so far.
func shown_text() -> String:
	return _pages[_page].left(_shown) if _open else ""

# The page is all typed and waits to be passed.
func finished_page() -> bool:
	return _open and _shown >= _pages[_page].length()

func last_page() -> bool:
	return _open and _page + 1 >= _pages.size()

func _typed() -> void:
	_blink = 0
	_live.words = shown_text()
	_live.queue_redraw()

func _start(face: String, speaker: String, text: String, slot: int, tail_x: int, plain: bool) -> Signal:
	_pages = DialogLayout.pages(text, DialogLayout.NARRATION_WIDTH if plain else DialogLayout.MAX_WIDTH)
	_page = 0
	_shown = 0
	_open = not _pages.is_empty()
	if _open:
		_live = _boxes[slot]
		_live.face = face
		_live.speaker = speaker
		_live.tail_x = tail_x
		_live.plain = plain
		_live.figure = null  # the caller says who, after
		for pane in _boxes:
			pane.modulate = Color.WHITE if pane == _live else DIM
			pane.queue_redraw()
		_live.visible = true
		at.y = _live.position.y
		_typed()
	visible = _open or _narration or _boxes.any(func(w): return w.visible)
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
		_typed()
	elif _open:
		_blink += 1
		if _blink % BLINK_FRAMES == 0:
			_live.queue_redraw()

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
	if not _narration:
		return
	draw_rect(window, Hud.K)
	if _picture != null:
		var above := Vector2(window.size.x, window.size.y - SIZE.y)
		draw_texture(_picture, window.position + ((above - _picture.get_size()) / 2).floor())

func _draw_box(pane: Box) -> void:
	var r: Array = _rects.dialog
	pane.draw_texture_rect_region(FrameUi.SHEET, Rect2(Vector2.ZERO, SIZE), Rect2(r[0], r[1], r[2], r[3]))
	if pane.tail_x >= 0:
		_draw_tail(pane)
	if _faces.has(pane.face):
		pane.draw_texture_rect_region(FrameUi.FACES, Rect2(FACE_AT, FrameUi.FACE_SIZE),
				Rect2(Vector2(_faces[pane.face] * FrameUi.FACE_SIZE.x, 0), FrameUi.FACE_SIZE))
	Hud.text(pane, NAME_AT, pane.speaker, Hud.Y)
	var body := NARRATION_AT if pane.plain else BODY_AT
	var lines := pane.words.split("\n")
	for i in lines.size():
		Hud.text(pane, body + Vector2(0, i * LINE), lines[i], Hud.W)
	if pane == _live and finished_page() and _blink / BLINK_FRAMES % 2 == 0:
		_draw_mark(pane, last_page())

# Out of the top window's bottom edge, or the bottom window's top edge, toward the scene.
func _draw_tail(pane: Box) -> void:
	var down := pane == _boxes[TalkSlots.TOP]
	var r: Array = _rects.tail_down if down else _rects.tail_up
	var x := clampi(pane.tail_x, TAIL_INSET, int(SIZE.x) - TAIL_INSET) - int(r[2]) / 2
	var y := int(SIZE.y) - TAIL_LAP if down else TAIL_LAP - int(r[3])
	pane.draw_texture_rect_region(FrameUi.SHEET, Rect2(x, y, r[2], r[3]), Rect2(r[0], r[1], r[2], r[3]))

# Where words may stand in a window, in its own coordinates: beside the face and under the name,
# or, without a face, across the middle.
static func text_rect(has_face: bool) -> Rect2:
	var x := BODY_AT.x if has_face else NARRATION_AT.x
	var width := DialogLayout.MAX_WIDTH if has_face else DialogLayout.NARRATION_WIDTH
	return Rect2(x, TEXT_INSET, width, SIZE.y - 2 * TEXT_INSET)

# The 8×8 box that says a click is awaited, its top left at `corner`.
static func draw_end_mark(item: CanvasItem, corner: Vector2) -> void:
	item.draw_rect(Rect2(corner + Vector2(1, 1), Vector2(6, 6)), Hud.Y, false, 2.0)

# A box at the end of the words, an arrow while more pages follow.
func _draw_mark(pane: Box, end: bool) -> void:
	if end:
		draw_end_mark(pane, MARK_AT)
		return
	for i in 4:
		pane.draw_rect(Rect2(MARK_AT + Vector2(i, i * 2), Vector2(8 - i * 2, 2)), Hud.Y)

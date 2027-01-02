class_name ActorSprite
extends Node2D

# One figure in a story scene. Position is the feet, in scene pixels: the centre of its cell when it
# stands. `cell` changes as soon as a step begins, so two figures never claim one cell.

signal stepped  # a step ended
signal walked  # the walk ended, also when it was stopped or its way was shut
signal hopped

const SHEET := preload("res://assets/story/people.png")
const SIZE := Vector2(24, 32)
const FEET := Vector2(12, 29)
const COLUMNS := {"dr": 0, "dl": 2, "ur": 4, "ul": 6}
const ANIM_FRAMES := 4  # one cell at the middle speed
const HOP: Array[int] = [-1, -1, -2, -2, -1, -1, 0, 0]  # one hop, frame by frame
const HOPS := 2
# The speaking marker's lift, frame by frame: one slow bob a second.
const MARKER_BOB: Array[int] = [
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
	-2, -2, -2, -2, -2, -2, -2, -2, -2, -2, -2, -2, -2, -2, -2,
	-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
]
const UI := preload("res://assets/story/story_ui.png")
const BLINK_FRAMES := 8  # of the highlight, outlined and plain in turn

static var _rows: Dictionary
static var _marker: Rect2
static var _outlines := {}  # [sheet, region] -> ImageTexture

var id: String
var data := {}  # the actor's entry in the scene file
var cell: Vector2i
var facing := "dr":
	set(value):
		facing = value
		queue_redraw()
var slow := false  # walks at the slow step whatever the speed setting
var can_enter := Callable()  # (cell) -> bool, asked before each step
var speaking := false:  # a marker stands over the head
	set(value):
		if value != speaking:
			speaking = value
			_bob = 0
			queue_redraw()
var hop_y := 0  # the picture is lifted this far; the feet stay where they are
var highlight := false:  # the mouse is on it: a bright outline comes and goes
	set(value):
		if value != highlight:
			highlight = value
			_blink = 0
			queue_redraw()

var _row := 0
var _path: Array[Vector2i] = []  # the cells after the step under way
var _from: Vector2i  # where that step started
var _moving := false
var _empty_walk := false  # walked is still owed for an empty path
var _frames := 0  # walked so far, for the two walk frames
var _hop := -1  # frames into the hops; -1 when not hopping
var _blink := 0  # frames highlighted
var _bob := 0  # frames speaking

# The picture's 1px outline in bright, one pixel wider on every side.
static func ring(image: Image) -> Image:
	var size := image.get_size()
	var out := Image.create_empty(size.x + 2, size.y + 2, false, Image.FORMAT_RGBA8)
	var opaque := func(at: Vector2i) -> bool:
		return Rect2i(Vector2i.ZERO, size).has_point(at) and image.get_pixelv(at).a > 0
	for y in size.y + 2:
		for x in size.x + 2:
			var at := Vector2i(x - 1, y - 1)
			if not opaque.call(at) and SceneGrid.DIRS.any(func(d): return opaque.call(at + d)):
				out.set_pixel(x, y, Hud.W)
	return out

# The ring of a piece of a sheet, made once.
static func outline(sheet: Texture2D, region: Rect2) -> ImageTexture:
	var key := [sheet, region]
	if not _outlines.has(key):
		_outlines[key] = ImageTexture.create_from_image(ring(sheet.get_image().get_region(Rect2i(region))))
	return _outlines[key]

# Whether a highlight this many frames old shows its outline.
static func lit(frames: int) -> bool:
	return frames / BLINK_FRAMES % 2 == 0

static func marker_lift(frame: int) -> int:
	return MARKER_BOB[frame % MARKER_BOB.size()]

# Draw order: by depth, then by x. Both are small (a scene is at most 32 cells wide).
static func order(c: Vector2i) -> int:
	return Iso.depth(c) * 32 + c.x

func setup(sprite: String, at: Vector2i, toward: String) -> void:
	if _rows.is_empty():
		_rows = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/people.json"))
		var r: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json")).marker
		_marker = Rect2(r[0], r[1], r[2], r[3])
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

# Jumps twice on the spot. Await the returned signal.
func hop() -> Signal:
	_hop = 0
	return hopped

func hopping() -> bool:
	return _hop >= 0

# Lands at once.
func end_hop() -> void:
	_hop = -1
	hop_y = 0
	queue_redraw()
	hopped.emit()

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
	var step := Iso.step_px(0) if slow else Game.iso_step()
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

func _hop_frame() -> void:
	if _hop < 0:
		return
	hop_y = HOP[_hop % HOP.size()]
	_hop += 1
	queue_redraw()
	if _hop == HOP.size() * HOPS:
		_hop = -1
		hopped.emit()

func _physics_process(_delta: float) -> void:
	step_frame()
	_hop_frame()
	if speaking:
		_bob += 1
		if marker_lift(_bob) != marker_lift(_bob - 1):
			queue_redraw()
	if highlight:
		_blink += 1
		if _blink % BLINK_FRAMES == 0:
			queue_redraw()

func _draw() -> void:
	var column: int = COLUMNS[facing] + frame()
	var lift := Vector2(0, hop_y)
	var region := Rect2(Vector2(column, _row) * SIZE, SIZE)
	draw_texture_rect_region(SHEET, Rect2(lift - FEET, SIZE), region)
	if highlight and lit(_blink):
		draw_texture(outline(SHEET, region), lift - FEET - Vector2.ONE)
	if speaking:  # just over the picture's top edge
		var at := lift - Vector2(int(_marker.size.x) / 2, FEET.y + _marker.size.y - marker_lift(_bob))
		draw_texture_rect_region(UI, Rect2(at, _marker.size), _marker)

class_name Hud
extends Node2D

# Top bar, right panel (both sides' lists, or the unit pointed at with its preview or thought;
# minimap), end turn button, menu and popups.

signal end_turn_pressed
signal func_pressed
signal menu_accepted
signal minimap_clicked(cell: Vector2i)
signal confirm_closed(yes: bool)
signal unit_listed(u: Unit)  # a row of a unit that is not down was clicked
signal _menu_closed(option: String)

const FONT := preload("res://assets/fonts/HBIOS-SYS.ttf")
const FONT_SIZE := 16
const UI := preload("res://assets/ui.png")
const FACES := preload("res://assets/story/faces.png")

# MIX palette
const K := Color("111100")
const B := Color("442211")
const BROWN := Color("aa6633")  # b
const GREY := Color("444433")  # H
const LIGHT_GREEN := Color("999944")  # l
const S := Color("ddaa77")
const W := Color("ffeecc")
const DARK_GREEN := Color("223322")  # G
const GREEN := Color("556622")  # g
const N := Color("112244")
const BLUE := Color("335588")  # n
const C := Color("88bbcc")
const RED := Color("cc3311")  # r
const DARK_RED := Color("661111")  # R
const Y := Color("eebb33")
const H_LIGHT := Color("bbaa99")  # h
const DIM := Color(179 / 255.0, 167 / 255.0, 143 / 255.0)  # w at 0.7: a retreated name

const CLASS_NAMES := {"foot": "보병", "cavalry": "기병", "archer": "궁병", "horse_archer": "기마 궁수",
	"scholar": "박사", "tiger": "범 부대", "flag": "깃발 부대"}
const TERRAIN_COLORS := {"g": GREEN, "f": DARK_GREEN, "m": BROWN, "w": BLUE, "b": S, "r": S, "v": W}
const SIDE_COLORS: Array[Color] = [Y, RED]  # Baekje, Goguryeo

const TOP_BAR := Rect2(4, 4, 456, 30)
const FUNC_BUTTON := Rect2(10, 10, 52, 18)  # inside the top bar's 6px frame
const END_TURN := Rect2(384, 10, 68, 18)
const PANEL := Rect2(464, 4, 172, 392)
const LIST_TITLES: Array[String] = ["아군", "적군"]
const LIST_ROWS := 12  # to a side
const LIST_AT := Vector2(471, 24)  # the first row of our column; the enemy's is beside it
const ROW_SIZE := Vector2(78, 20)  # the name, its troop bar under it, and 1px clear
const COLUMN_STEP := 80
const LIST_TITLE_Y := 10  # over the columns, clear of the frame's inner line
const PORTRAIT := Rect2(472, 32, 68, 84)
const NAME_AT := Vector2(472, 118)  # under the portrait, across the panel
const NAME_WIDTH := 158
const TROOPS_Y := 136
const MORALE_Y := 166
const PREVIEW_BOX := Rect2(472, 204, 156, 56)  # the attack preview, or the unit's thought
const THOUGHT_WIDTH := 140
const MINIMAP_BOX := Rect2(472, 264, 156, 124)
const MINIMAP_CELL := 4
const BAR_WIDTH := 112
const CONFIRM_BOX := Rect2(104, 180, 256, 72)  # the end turn question
const CONFIRM_YES := Rect2(160, 220, 56, 20)
const CONFIRM_NO := Rect2(248, 220, 56, 20)
const CONFIRM_LINE := "턴을 종료합니다. 괜찮습니까?"
const MESSAGE_BOX := Rect2(152, 196, 160, 40)  # middle of the map; grows for longer lines
const MENU_GAP := 4  # between a cell and the window beside it
const MESSAGE_GAP := 8  # between a message box and the cell it must not cover
const RICH_FROM := 40  # a box at least this wide and high takes the 6px frame, a lower one the thin
const POPUP_PAD := 14  # inside the terrain popup, clear of its 6px frame
const MARK_INSET := Vector2(16, 16)  # the end mark, in from a waiting window's bottom right
const CONDITION_TITLES: Array[String] = ["승리 조건", "패배 조건"]

static var _box_styles: Array[StyleBoxTexture] = []  # thin, rich

var shown_troops := {}  # Unit -> troops to draw, while an effect lags behind the rules
var shown_morale := {}  # the same for morale
var effect_unit: Unit  # the one the playing effects show, wherever the mouse is; null: none
var faces := {}  # unit id -> name in faces.json; units without one get an empty box
var conditions: Array[String] = []  # victory and defeat while their window is up
var unshown := {}  # Unit -> true for an ambush not yet on screen; the rules reveal it earlier
var thoughts := {}  # unit id -> what the unit thinks
var _mouse := Vector2(-1, -1)  # for what it points at
var _by_keys := false  # the arrows moved last: they point with the map cursor

var _rules: RulesData
var _menu := ActionMenu.new()
var _unit: Unit
var _popup := PackedStringArray()  # terrain popup lines, title first
var _popup_rect := Rect2()
var _preview := {}
var _battle_name := ""
var _turn := 1
var _max_turns := 1
var _phase := 0
var _state: BattleState
var _scroll := Vector2i.ZERO
var _dots: Array = []  # [cell, side] of the units on the minimap, as of the last draw_minimap
var _message := ""
var _message_avoid := Rect2()
var _message_color := Y
var _message_waits := false  # the message stays until a click
var _blink := 0  # of the end mark
var _end_turn_enabled := true  # the 기능 button too
var confirm_open := false
var _confirm_mouse := Vector2(-1, -1)  # for the button under the mouse
var _face_columns: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))

static func menu_options(cls: String, can_attack: bool) -> Array[String]:
	var options: Array[String] = ["대기", "도구", "취소"]
	if cls == "scholar":
		options.push_front("격려")
	elif can_attack:
		options.push_front("공격")
	return options

# cls is the class the values are for; "" leaves out the class's attack modifier.
static func terrain_text(rules: RulesData, t: String, cls: String) -> String:
	var cost: int = rules.terrain[t].cost
	if cls != "":
		cost = rules.classes[cls].move_cost.get(t, cost)
	if cost < 0:
		return "이동 불가"
	var text := "이동 %d, 받는 피해 %d%%" % [cost, roundi(rules.terrain[t].def * 100)]
	if cls == "":
		return text
	var attack: Dictionary = rules.classes[cls].attack_terrain
	return text + (", 공격 없음" if attack.is_empty() else ", 공격 %d%%" % roundi(attack.get(t, 1.0) * 100))

static func minimap_size(map_size: Vector2i) -> Vector2i:
	return map_size * MINIMAP_CELL

# Top left of the map drawn inside the minimap box.
static func minimap_origin(map_size: Vector2i) -> Vector2:
	return (MINIMAP_BOX.position + (MINIMAP_BOX.size - Vector2(minimap_size(map_size))) / 2).floor()

# The map cell drawn at a screen position, or (-1, -1) off the drawn map.
static func minimap_cell(pos: Vector2, map_size: Vector2i) -> Vector2i:
	var origin := minimap_origin(map_size)
	if not Rect2(origin, minimap_size(map_size)).has_point(pos):
		return Vector2i(-1, -1)
	return Vector2i(pos - origin) / MINIMAP_CELL

# The 9-slice window frame.
static func window_style() -> StyleBoxTexture:
	var window: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui.json")).window
	var style := StyleBoxTexture.new()
	style.texture = UI
	style.region_rect = Rect2(window.rect[0], window.rect[1], window.rect[2], window.rect[3])
	style.set_texture_margin_all(window.slice)
	return style

# The patterned 9-slice frame of the boxes. The edges tile, so the pattern keeps its pixels.
static func rich_style() -> StyleBoxTexture:
	return _tiled_style("frame_rich")

# The same pattern, 4px deep, for low boxes.
static func thin_style() -> StyleBoxTexture:
	return _tiled_style("frame_thin")

# The frame every box of `size` is drawn with. Shared: do not change the returned style.
static func box_style(size: Vector2) -> StyleBoxTexture:
	if _box_styles.is_empty():
		_box_styles = [thin_style(), rich_style()]
	return _box_styles[int(minf(size.x, size.y) >= RICH_FROM)]

static func _tiled_style(key: String) -> StyleBoxTexture:
	var frame: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui.json"))[key]
	var style := StyleBoxTexture.new()
	style.texture = UI
	style.region_rect = Rect2(frame.rect[0], frame.rect[1], frame.rect[2], frame.rect[3])
	style.set_texture_margin_all(frame.slice)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style

# Top left of a window of `size` beside the cell at unit_screen: on its left, or on its right where
# that would leave the map window (the other way round without left_first). It stays inside the
# window vertically.
static func menu_position(unit_screen: Vector2i, size: Vector2i, left_first := true) -> Vector2i:
	var map := Rect2i(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	var left := unit_screen.x - MENU_GAP - size.x
	var right := unit_screen.x + MapView.CELL + MENU_GAP
	var x := left if left_first else right
	if x < map.position.x:
		x = right
	elif x + size.x > map.end.x:
		x = left
	return Vector2i(x, clampi(unit_screen.y, map.position.y, map.end.y - size.y))

# `waits`: wider, so that the end mark stands 8px clear of the words.
static func message_box(line: String, waits := false) -> Rect2:
	var width := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var wider := maxf(0, ceilf((width + (48 if waits else 32) - MESSAGE_BOX.size.x) / 2))
	return MESSAGE_BOX.grow_individual(wider, 0, wider, 0)

# Where a message window of `size` goes: the middle of the map, or, to keep the cell rect `avoid`
# visible, under that cell, or above it where there is no room under.
static func message_rect(size: Vector2, avoid: Rect2) -> Rect2:
	var map := Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	var at := Vector2(floorf(map.get_center().x - size.x / 2), MESSAGE_BOX.position.y)
	if avoid.has_area():
		at.y = avoid.end.y + MESSAGE_GAP
		if at.y + size.y > map.end.y:
			at.y = avoid.position.y - MESSAGE_GAP - size.y
	return Rect2(at, size)

# The window of the conditions, in the middle of the map: wide enough that the end mark stands
# clear of the words beside it.
static func conditions_box(lines: Array[String]) -> Rect2:
	var width := 0.0
	for line in lines:
		width = maxf(width, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	# Each condition is a title and a line, with a blank line between the two.
	var size := Vector2(ceilf(width) + 42, FONT_SIZE * 5 + 24)
	var map := Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	return Rect2((map.get_center() - size / 2).floor(), size)

# Draws a line of text whose top is at `at`; with a width, right aligned inside it.
static func text(item: CanvasItem, at: Vector2, line: String, color: Color, width := -1.0) -> void:
	item.draw_string(FONT, at + Vector2(0, FONT.get_ascent(FONT_SIZE)), line,
		HORIZONTAL_ALIGNMENT_LEFT if width < 0 else HORIZONTAL_ALIGNMENT_RIGHT, width, FONT_SIZE, color)

var _rich := rich_style()
var _bar := rich_style()  # the top bar is 30px high: two slices of 15

func _init() -> void:
	_bar.texture_margin_top = 15
	_bar.texture_margin_bottom = 15
	add_child(_menu)
	_menu.chosen.connect(func(option: String):
		menu_accepted.emit()
		_menu_closed.emit(option))
	_menu.cancelled.connect(_menu_closed.emit.bind("취소"))

# Short enough for a column of the lists.
static func list_name(u: Unit) -> String:
	return u.name.trim_prefix("백제 ").trim_prefix("고구려 ").trim_prefix("붉은 ")

static func row_rect(side: int, i: int) -> Rect2:
	return Rect2(LIST_AT + Vector2(side * COLUMN_STEP, i * ROW_SIZE.y), ROW_SIZE)

# The fill of a lit row: 1px under the row's top, where a title over row 0 still has its glyphs.
static func row_fill(side: int, i: int) -> Rect2:
	return row_rect(side, i).grow_side(SIDE_TOP, -1)

# Of a troop bar: over 60% green, over 30% yellow, else red.
static func bar_color(troops: int, most: int) -> Color:
	if troops * 10 > most * 6:
		return GREEN
	return Y if troops * 10 > most * 3 else RED

# The side's units in the map's order, those that are down too; an ambush only once it has appeared.
func list_rows(side: int) -> Array[Unit]:
	var rows: Array[Unit] = []
	for u in _state.units:
		if u.side == side and not unshown.has(u):
			rows.append(u)
	return rows

# The unit of the list row under the mouse, if it is not down: the row that is lit.
func row_unit() -> Unit:
	if _state == null:
		return null
	for side in LIST_TITLES.size():
		var rows := list_rows(side)
		for i in mini(rows.size(), LIST_ROWS):
			if row_rect(side, i).has_point(_mouse):
				return rows[i] if shown_troops.get(rows[i], rows[i].troops) > 0 else null
	return null

# Whose facts the panel shows: the unit under the map cursor while the mouse is on the map or
# the arrows moved last. null: the lists. While effects play, the unit they show comes first.
func info_unit() -> Unit:
	if effect_unit != null:
		return effect_unit
	var map := Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	return _unit if _by_keys or map.has_point(_mouse) else null

# The lines of the box under the unit: the attack preview, or else the unit's thought.
func box_lines() -> Array[String]:
	var u := info_unit()
	if u == null:
		return []
	if not _preview.is_empty():
		return ["공격 예상", "예상 피해 %d" % _preview.damage, "예상 반격 %d" % _preview.counter]
	if not thoughts.has(u.id):
		return []
	return DialogLayout._lines(thoughts[u.id], THOUGHT_WIDTH)

func setup(rules: RulesData) -> void:
	_rules = rules

func show_unit(u: Unit) -> void:
	_unit = u
	queue_redraw()

# A small window beside the cell; cls as for terrain_text.
func show_terrain_popup(cell_screen: Vector2i, t: String, cls: String) -> void:
	_popup = PackedStringArray([_rules.terrain[t].name])
	_popup.append_array(terrain_text(_rules, t, cls).split(", "))
	var width := 0.0
	for line in _popup:
		width = maxf(width, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var size := Vector2i(ceili(width) + 2 * POPUP_PAD, _popup.size() * FONT_SIZE + 2 * POPUP_PAD)
	_popup_rect = Rect2(menu_position(cell_screen, size, false), size)
	queue_redraw()

func close_popup() -> void:
	_popup = PackedStringArray()
	queue_redraw()

func show_top(battle_name: String, turn: int, max_turns: int, phase: int) -> void:
	_battle_name = battle_name
	_turn = turn
	_max_turns = max_turns
	_phase = phase
	queue_redraw()

# A coroutine: await it for the chosen option. Cancelling the menu gives "취소".
# The menu opens beside the cell at unit_screen.
func open_menu(options: Array[String], unit_screen: Vector2i) -> String:
	var frame := Vector2i(ActionMenu.FRAME, ActionMenu.FRAME)
	var size := Vector2i(ActionMenu.WIDTH, options.size() * ActionMenu.LINE) + frame * 2
	_menu.position = menu_position(unit_screen, size) + frame
	_menu.open(options)
	return await _menu_closed

# Takes Combat.preview's result and shows it above the minimap; {} removes it.
func show_preview(p: Dictionary) -> void:
	_preview = p
	queue_redraw()

func draw_minimap(s: BattleState, scroll: Vector2i) -> void:
	_state = s
	_dots = []
	for u in s.units:
		if u.alive() and not u.hidden:
			_dots.append([u.cell, u.side])
	scroll_minimap(scroll)

# Moves only the view frame, leaving the units where they were.
func scroll_minimap(scroll: Vector2i) -> void:
	_scroll = scroll
	queue_redraw()

# The window of the victory and defeat conditions; [] removes it.
func show_conditions(lines: Array[String]) -> void:
	conditions = lines
	_blink = 0
	queue_redraw()

# A line in a window over the map; "" removes it. `avoid` is a screen rect to leave uncovered;
# `waits` marks a window that only a click closes.
func show_message(line: String, avoid := Rect2(), color := Y, waits := false) -> void:
	_message = line
	_message_waits = waits
	_blink = 0
	_message_avoid = avoid
	_message_color = color
	queue_redraw()

func set_end_turn_enabled(on: bool) -> void:
	_end_turn_enabled = on
	queue_redraw()

# A coroutine: await it for the answer to the end turn question.
func ask_end_turn() -> bool:
	confirm_open = true
	_confirm_mouse = Vector2(-1, -1)
	queue_redraw()
	return await confirm_closed

func _close_confirm(yes: bool) -> void:
	confirm_open = false
	queue_redraw()
	confirm_closed.emit(yes)

# While the question is up nothing else gets the input; the mouse may still move.
func _input(event: InputEvent) -> void:
	if not confirm_open:
		return
	if event is InputEventMouseMotion:
		_confirm_mouse = event.position
		queue_redraw()
		return
	get_viewport().set_input_as_handled()
	var click: int = event.button_index if event is InputEventMouseButton and event.pressed else 0
	if event.is_action_pressed("ui_accept") or click == MOUSE_BUTTON_LEFT and CONFIRM_YES.has_point(event.position):
		_close_confirm(true)
	elif event.is_action_pressed("ui_cancel") or click == MOUSE_BUTTON_RIGHT \
			or click == MOUSE_BUTTON_LEFT and CONFIRM_NO.has_point(event.position):
		_close_confirm(false)

# Whether a window that waits for a click is up.
func waiting_window() -> bool:
	return _message != "" and _message_waits or not conditions.is_empty()

func _physics_process(_delta: float) -> void:
	if not waiting_window():
		return
	_blink += 1
	if _blink % DialogBox.BLINK_FRAMES == 0:
		queue_redraw()

func _draw_end_mark(box: Rect2) -> void:
	if _blink / DialogBox.BLINK_FRAMES % 2 == 0:
		DialogBox.draw_end_mark(self, box.end - MARK_INSET)

# The mouse leaving the game window points at nothing.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse = Vector2(-1, -1)
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:  # not marked handled: the map cursor follows it too
		_mouse = event.position
		_by_keys = false
		queue_redraw()
		return
	if Cursor.ARROWS.keys().any(event.is_action_pressed):  # not marked handled: the cursor takes it
		_by_keys = true
		queue_redraw()
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if FUNC_BUTTON.has_point(event.position):
		get_viewport().set_input_as_handled()
		func_pressed.emit()
		return
	if END_TURN.has_point(event.position):
		get_viewport().set_input_as_handled()
		end_turn_pressed.emit()
		return
	if _state == null:
		return
	for side in LIST_TITLES.size():  # the rows are there to click also under a unit's facts
		var rows := list_rows(side)
		for i in mini(rows.size(), LIST_ROWS):
			if row_rect(side, i).has_point(event.position):
				get_viewport().set_input_as_handled()
				if rows[i].alive():
					unit_listed.emit(rows[i])
				return
	var cell := minimap_cell(event.position, _state.map.size)
	if cell.x >= 0:
		get_viewport().set_input_as_handled()
		minimap_clicked.emit(cell)

func _draw() -> void:
	_draw_background()
	_draw_top_bar()
	draw_style_box(_rich, PANEL)
	var u := info_unit()
	if u == null:
		_draw_lists()
	else:
		_draw_unit(u)
		_draw_box_lines()
	_draw_minimap()
	_draw_popup()
	_draw_message()
	_draw_conditions()
	_draw_confirm()

func _draw_confirm() -> void:
	if not confirm_open:
		return
	draw_style_box(box_style(CONFIRM_BOX.size), CONFIRM_BOX)  # its middle is N
	_draw_centred(CONFIRM_LINE, CONFIRM_BOX, 192, W)
	for button: Array in [[CONFIRM_YES, "예"], [CONFIRM_NO, "아니오"]]:
		var rect: Rect2 = button[0]
		draw_box(self, rect, B)
		_draw_centred(button[1], rect, rect.position.y + 2, Y if rect.has_point(_confirm_mouse) else W)

func _draw_centred(line: String, rect: Rect2, y: float, color: Color) -> void:
	var width := FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	text(self, Vector2(floorf(rect.get_center().x - width / 2), y), line, color)

func _draw_message() -> void:
	if _message == "":
		return
	var box := message_rect(message_box(_message, _message_waits).size, _message_avoid)
	draw_style_box(box_style(box.size), box)
	var width := FONT.get_string_size(_message, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	text(self, Vector2(floorf(box.get_center().x - width / 2), box.position.y + 12), _message, _message_color)
	if _message_waits:
		_draw_end_mark(box)

func _draw_conditions() -> void:
	if conditions.is_empty():
		return
	var box := conditions_box(conditions)
	draw_style_box(box_style(box.size), box)
	for i in conditions.size():
		var at := box.position + Vector2(16, 12 + i * FONT_SIZE * 3)
		text(self, at, CONDITION_TITLES[i], Y)
		text(self, at + Vector2(0, FONT_SIZE), conditions[i], W)
	_draw_end_mark(box)

func _draw_popup() -> void:
	if _popup.is_empty():
		return
	draw_style_box(box_style(_popup_rect.size), _popup_rect)
	for i in _popup.size():
		text(self, _popup_rect.position + Vector2(POPUP_PAD, POPUP_PAD + i * FONT_SIZE), _popup[i], Y if i == 0 else W)

# Fills everything around the map window and frames it.
func _draw_background() -> void:
	var map := Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	var frame := map.grow(4)
	draw_rect(Rect2(0, 0, 640, frame.position.y), DARK_RED)
	draw_rect(Rect2(0, frame.end.y, 640, 400 - frame.end.y), DARK_RED)
	draw_rect(Rect2(0, frame.position.y, frame.position.x, frame.size.y), DARK_RED)
	draw_rect(Rect2(frame.end.x, frame.position.y, 640 - frame.end.x, frame.size.y), DARK_RED)
	for i in 4:  # 1px each, outermost first
		_outline(frame.grow(-i), [K, Y, BROWN, Y][i])

# One pixel border drawn inside the rect.
func _outline(rect: Rect2, color: Color) -> void:
	_outline_on(self, rect, color)

static func _outline_on(item: CanvasItem, rect: Rect2, color: Color) -> void:
	item.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 1)), color)
	item.draw_rect(Rect2(rect.position.x, rect.end.y - 1, rect.size.x, 1), color)
	item.draw_rect(Rect2(rect.position, Vector2(1, rect.size.y)), color)
	item.draw_rect(Rect2(rect.end.x - 1, rect.position.y, 1, rect.size.y), color)

func _box(rect: Rect2, fill: Color) -> void:
	draw_box(self, rect, fill)

# The old border, which the 예 and 아니오 buttons keep.
static func draw_box(item: CanvasItem, rect: Rect2, fill: Color) -> void:
	item.draw_rect(rect, fill)
	_outline_on(item, rect, BROWN)
	_outline_on(item, rect.grow(-1), Y)

# max_turns 0: the battle has no turn limit.
static func turn_text(turn: int, max_turns: int) -> String:
	return "제 %d 턴" % turn if max_turns == 0 else "제 %d / %d 턴" % [turn, max_turns]

func _draw_top_bar() -> void:
	draw_style_box(_bar, TOP_BAR)
	_draw_button(FUNC_BUTTON, "기능", 10)
	text(self, Vector2(maxf(14, FUNC_BUTTON.end.x + 7), 11), _battle_name, Y)
	text(self, Vector2(184, 11), turn_text(_turn, _max_turns), W)
	text(self, Vector2(300, 11), "아군 차례" if _phase == 0 else "적군 차례", C)
	_draw_button(END_TURN, "턴 종료", 6)

func _draw_button(rect: Rect2, label: String, pad: int) -> void:
	draw_rect(rect, B)
	_outline(rect, BROWN if _end_turn_enabled else GREY)  # one line: 16px inside for the glyphs
	text(self, rect.position + Vector2(pad, 1), label, W if _end_turn_enabled else LIGHT_GREEN)

func _draw_unit(u: Unit) -> void:
	_box(PORTRAIT, B)
	if _face_columns.has(faces.get(u.id, "")):  # an empty box until the face is drawn
		var column: int = _face_columns[faces[u.id]]
		draw_texture_rect_region(FACES, Rect2(PORTRAIT.position + Vector2(2, 2), FrameUi.FACE_SIZE),
				Rect2(Vector2(column * FrameUi.FACE_SIZE.x, 0), FrameUi.FACE_SIZE))
	text(self, NAME_AT, u.name, Y)
	text(self, Vector2(544, 34), CLASS_NAMES[u.cls], W)
	text(self, Vector2(544, 50), "Lv %d" % u.level, W)
	var values := [["무력", u.might, 82], ["통솔", u.lead, 98]]
	if u.officer != "":
		values.push_front(["경험", u.exp, 66])
	for v: Array in values:
		text(self, Vector2(544, v[2]), v[0], C)
		text(self, Vector2(584, v[2]), str(v[1]), W)
	var troops: int = shown_troops.get(u, u.troops)
	_draw_bar(TROOPS_Y, "병력", troops, u.max_troops, bar_color(troops, u.max_troops))
	_draw_bar(MORALE_Y, "사기", shown_morale.get(u, u.morale), _rules.morale.max, Y)

# Flat bar that grows in 2 pixel steps.
func _draw_bar(y: int, label: String, value: int, most: int, color: Color) -> void:
	text(self, Vector2(474, y), label, C)
	draw_rect(Rect2(510, y + 3, BAR_WIDTH + 4, 10), K)
	var width := ceili(float(value) * BAR_WIDTH / most / 2) * 2
	draw_rect(Rect2(512, y + 5, width, 6), color)
	text(self, Vector2(510, y + 14), "%d/%d" % [value, most], W, BAR_WIDTH + 4)

func _draw_box_lines() -> void:
	var lines := box_lines()
	if lines.is_empty():
		return
	_box(PREVIEW_BOX, B)
	for i in lines.size():
		var color := Y if i == 0 and not _preview.is_empty() else W
		text(self, PREVIEW_BOX.position + Vector2(8, 4 + i * FONT_SIZE), lines[i], color)

# Both sides, a column each: the name, and under it the troops left of the most. A unit that is
# down keeps its row, grey with an empty bar.
func _draw_lists() -> void:
	if _state == null:
		return
	for side in LIST_TITLES.size():
		text(self, Vector2(LIST_AT.x + side * COLUMN_STEP + 2, LIST_TITLE_Y), LIST_TITLES[side], SIDE_COLORS[side])
		var rows := list_rows(side)
		for i in mini(rows.size(), LIST_ROWS):
			var u := rows[i]
			var rect := row_rect(side, i)
			var troops: int = shown_troops.get(u, u.troops)
			var pointed := u == row_unit()
			if pointed:
				draw_rect(row_fill(side, i), B)
			text(self, rect.position + Vector2(2, 0), list_name(u),
				DIM if troops <= 0 else (Y if pointed or u == _unit else W))
			var bar := Rect2(rect.position + Vector2(2, 16), Vector2(rect.size.x - 4, 3))
			draw_rect(bar, K)
			if troops > 0:
				bar.size.x = ceilf(bar.size.x * troops / u.max_troops)
				draw_rect(bar, bar_color(troops, u.max_troops))

func _draw_minimap() -> void:
	_box(MINIMAP_BOX, N)
	if _state == null:
		return
	var origin := minimap_origin(_state.map.size)
	var dot := Vector2(MINIMAP_CELL, MINIMAP_CELL)
	for y in _state.map.size.y:
		for x in _state.map.size.x:
			var c := Vector2i(x, y)
			draw_rect(Rect2(origin + Vector2(c * MINIMAP_CELL), dot), TERRAIN_COLORS[_state.map.terrain_at(c)])
	for d: Array in _dots:
		draw_rect(Rect2(origin + Vector2(d[0] * MINIMAP_CELL), dot), SIDE_COLORS[d[1]])
	_outline(Rect2(origin + Vector2(_scroll * MINIMAP_CELL), minimap_size(MapView.VIEW)), W)

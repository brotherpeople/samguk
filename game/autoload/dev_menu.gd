extends CanvasLayer

# Autoload "Dev": the developer menu on F1, a testing aid that only debug builds have. A screen
# takes part by joining the group "dev_view" with dev_where(), dev_busy(), dev_lock(on) and
# dev_refresh(); the battle also has the dev_* commands.

const AT := Vector2i(240, 64)  # top left of the lists
const TITLE := Rect2(240, 36, 160, 28)
const SCENES := "res://data/scenes"
const CHIYANG_WIN := "goguryeo_retreat"  # as the story's "battle" command has it
const BATTLE_ENTRIES: Array[String] = ["즉시 승리", "즉시 패배", "적 차례 건너뛰기", "턴 이동", "아군 병력 가득"]
const ENTRIES: Array[String] = ["금 +1000", "장면 고르기"]  # on every screen
const GOLD := 1000

var enabled := OS.is_debug_build()  # tests set it
var list := ListMenu.new()
var picker := TurnPicker.new()

var _title := Control.new()
var _open := false

# The turn to jump to, between up and down arrows. While shown it takes every mouse event.
class TurnPicker extends Control:
	signal picked(turn: int)  # -1: closed without a choice

	const BOX := Rect2(240, 64, 160, 128)
	const UP := Rect2(296, 72, 48, 24)
	const DOWN := Rect2(296, 124, 48, 24)
	const OK := Rect2(252, 160, 60, 24)
	const CANCEL := Rect2(328, 160, 60, 24)

	var value := 1
	var _limit := 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func open(turn: int, limit: int) -> void:
		_limit = limit
		value = clampi(turn, 1, limit)
		visible = true
		queue_redraw()

	func close(turn := -1) -> void:
		if visible:
			visible = false
			picked.emit(turn)

	func _input(event: InputEvent) -> void:
		if not visible or not event is InputEventMouse:
			return
		accept_event()
		if not (event is InputEventMouseButton and event.pressed):
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if UP.has_point(event.position) or DOWN.has_point(event.position):
				value = clampi(value + (1 if UP.has_point(event.position) else -1), 1, _limit)
				queue_redraw()
			elif OK.has_point(event.position):
				close(value)
			elif CANCEL.has_point(event.position):
				close()

	func _draw() -> void:
		draw_style_box(Hud.box_style(BOX.size), BOX)
		_centred(UP, "▲")
		_centred(Rect2(UP.position.x, UP.end.y, UP.size.x, DOWN.position.y - UP.end.y), "%d턴" % value)
		_centred(DOWN, "▼")
		_centred(OK, "확인")
		_centred(CANCEL, "취소")

	func _centred(area: Rect2, line: String) -> void:
		var size := Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE)
		Hud.text(self, (area.get_center() - Vector2(size.x, Hud.FONT_SIZE) / 2).floor(), line, Hud.W)

func _init() -> void:
	layer = 10  # above the screens and their fades
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.visible = false
	_title.draw.connect(func():
		_title.draw_style_box(Hud.box_style(TITLE.size), TITLE)
		Hud.text(_title, TITLE.position + Vector2(56, 6), "개발자", Hud.Y))
	add_child(_title)
	add_child(list)
	add_child(picker)

# `where` is "battle", "scene" or "world".
func entries(where: String) -> Array[String]:
	var out: Array[String] = []
	if where == "battle":
		out.append_array(BATTLE_ENTRIES)
	out.append_array(ENTRIES)
	return out

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not event.is_action_pressed("dev_menu"):
		return
	get_viewport().set_input_as_handled()
	if _open:  # F1 again closes it
		close()
		return
	var view := get_tree().get_first_node_in_group("dev_view")
	if view != null and not view.dev_busy():
		_serve(view)

func close() -> void:
	picker.close()
	list.right_click()

# The menu and the lists under it; the screen is locked until they are closed.
func _serve(view: Node) -> void:
	_open = true
	_title.visible = true
	view.dev_lock(true)
	view.tree_exiting.connect(close)
	var keys := entries(view.dev_where())
	var key := await _pick(keys)
	var turn := -1
	var place := ""
	if key == "턴 이동":
		picker.open(view.battle.turn, view.dev_turn_limit())
		turn = await picker.picked
	elif key == "장면 고르기":
		var places := _places()
		place = places.get(await _pick(places.keys()), "")
	view.tree_exiting.disconnect(close)
	view.dev_lock(false)  # before the command: it starts from a screen waiting for the player
	_title.visible = false
	_open = false
	match key:
		"즉시 승리":
			view.dev_win()
		"즉시 패배":
			view.dev_lose()
		"적 차례 건너뛰기":
			view.dev_skip_enemy()
		"턴 이동":
			if turn > 0:
				view.dev_goto_turn(turn)
		"아군 병력 가득":
			view.dev_full_troops()
		"금 +1000":
			Game.state.gold += GOLD
			view.dev_refresh()
		"장면 고르기":
			_go(place)

# The line chosen from a list, "" if it was closed.
func _pick(lines: Array) -> String:
	var typed: Array[String] = []
	typed.assign(lines)
	list.open(typed, AT)
	var index: int = await list.chosen
	return "" if index < 0 else typed[index]

# Line -> where it goes: every story scene but the test ones, then the city map and the battle.
func _places() -> Dictionary:
	var places := {}
	for file in DirAccess.get_files_at(SCENES):
		if file.ends_with(".json") and not file.begins_with("test_"):
			var id := file.get_basename()
			places["%s (%s)" % [SceneView.read_scene(id).get("name", id), id]] = id
	places["도시 지도"] = Game.WORLD
	places["치양 전투"] = "battle"
	return places

func _go(place: String) -> void:
	match place:
		"":
			pass
		Game.WORLD:
			Game.goto_world()
		"battle":
			Game.battle_dict = {}
			Game.goto_battle("chiyang", CHIYANG_WIN)
		_:
			Game.goto_scene(place)

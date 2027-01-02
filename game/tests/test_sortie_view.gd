extends "res://tests/t.gd"

# 치양 전투 앞의 출진 장수 고르기 화면.

const CHIYANG := "res://data/maps/chiyang"
const FORCED := "꼭 출진해야 합니다"
const FULL := "더 출진할 수 없습니다. 한 명을 먼저 빼 주십시오"

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func _root() -> Window:
	return Engine.get_main_loop().root

func _info() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))

# The screen, open in the tree; `went` gets what it gave back.
func _open(went := []) -> Node:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var script: GDScript = load("res://view/sortie_view.gd") \
			if ResourceLoader.exists("res://view/sortie_view.gd") else null
	if script == null:
		failures.append("no sortie view")
		return null
	var v: Node = script.new()
	_root().add_child(v)
	var serve := func(): went.append(await v.open(_info(), _game().state))
	serve.call()
	return v

func _mouse(v: Node, event: InputEventMouse, at: Vector2) -> void:
	event.position = at
	v._input(event)

func _click(v: Node, at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	_mouse(v, event, at)

func test_starts_with_the_recommended_lineup():
	var v := await _open()
	if v == null:
		return
	eq(Array(v.picked), _info().sortie.recommended)
	eq(v.count_line(), "출진 8/8")

func test_forced_officer_stays():
	var v := await _open()
	if v == null:
		return
	eq(v.toggle("geunchogo"), FORCED)
	ok("geunchogo" in v.picked)
	eq(v.notice_line(), FORCED, "the notice is up")

func test_cannot_pick_past_the_max():
	var v := await _open()  # 추천 여덟이 골라진 채
	if v == null:
		return
	eq(v.toggle("sao"), FULL)
	eq(v.picked.size(), 8)
	eq(v.notice_line(), FULL)
	eq(v.toggle("haeru"), "")
	eq(v.toggle("sao"), "")
	ok("sao" in v.picked)

func test_the_full_notice_fits_its_box():
	var width := Hud.FONT.get_string_size(FULL, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
	var box: Rect2 = AskBox.message_box(FULL)
	ok(box.size.x >= width + 16, "%s holds %f" % [box, width])
	eq(box.get_center(), AskBox.MESSAGE_BOX.get_center())
	eq(AskBox.message_box("예"), AskBox.MESSAGE_BOX, "a short line keeps the box")

# 고정 장수 줄은 「(고정)」을 달고 0.7 밝기다. 0.4는 못 쓰는 줄의 밝기다.
func test_forced_rows_are_at_0_7():
	var v := await _open()
	if v == null:
		return
	eq([v.row_color(0), v.row_color(1), v.row_color(2)], [Hud.DIM, Hud.DIM, Hud.W])

func test_all_ten_rows_fit_on_screen():
	var v := await _open()
	if v == null:
		return
	for i in 10:
		ok(Rect2(0, 0, 640, 400).encloses(v.row_rect(i)), str(i))
		ok(not v.row_rect(i).intersects(v.START), str(i))
		if i > 0:
			ok(not v.row_rect(i).intersects(v.row_rect(i - 1)), str(i))

# 줄 위에 마우스를 올리면 오른쪽에 그 장수의 얼굴, 병종, 레벨, 경험, 무력, 통솔, 지력, 병력, 장비, 소지품
func test_hover_shows_the_officer():
	var g := _game()
	g.state.levels.aji = 7
	g.state.exp.aji = 20
	g.state.bag.aji.append("yakcho")
	var v := await _open()
	if v == null:
		return
	eq(v.shown, "geunchogo", "before any hover")
	_mouse(v, InputEventMouseMotion.new(), v.row_rect(4).get_center())
	eq(v.shown, "aji")
	var lines: Array = v.lines()
	var troops := 400 + 2 * int(RulesData.load_default().growth.troops_per_level)
	eq(lines, ["아지", "궁병", "레벨 7", "경험치 20", "무력 66", "통솔 58", "지력 64", "병력 %d" % troops,
			"장비 가죽신 (%s)" % g.items.equipment.gajuksin.effect, g.items.consumables.yakcho.name])
	_mouse(v, InputEventMouseMotion.new(), Vector2(2, 2))
	eq(v.shown, "aji", "off the rows the last one stays")

# 추천 목록의 장수가 그 순서로 먼저, 나머지는 장수 목록 순서로 뒤에 선다(시작 칸의 설계).
func test_clicks_pick_and_the_button_starts_in_recommended_order():
	var went := []
	var v := await _open(went)
	if v == null:
		return
	var ids: Array[String] = _game().state.officers
	_click(v, v.row_rect(ids.find("haeru")).get_center())
	ok("haeru" not in v.picked)
	_click(v, v.row_rect(ids.find("sao")).get_center())
	ok("sao" in v.picked)
	_click(v, v.row_rect(0).get_center(), MOUSE_BUTTON_RIGHT)
	_click(v, Vector2(300, 200), MOUSE_BUTTON_RIGHT)
	eq([v.visible, went], [true, []], "the right button does nothing")
	_click(v, v.START.get_center())
	ok(not v.visible)
	eq(went.size(), 1)
	eq(went.map(func(r): return Array(r)),
			[["geunchogo", "geungusu", "makgohae", "mongnageunja", "geochil", "goheung", "aji", "sao"]])

func _battle_view() -> Node:
	await Engine.get_main_loop().physics_frame
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	_root().add_child(v)
	return v

func test_a_new_battle_waits_for_the_lineup():
	var v := await _battle_view()
	if not "sortie" in v or v.sortie == null:
		failures.append("no sortie screen")
		return
	eq([v.battle, v.sortie.visible, v.dev_busy()], [null, true, true])
	var end_turn := InputEventAction.new()
	end_turn.action = "end_turn"
	end_turn.pressed = true
	v._unhandled_input(end_turn)  # nothing to end yet
	var dev: Node = _root().get_node("Dev")
	dev.enabled = true
	var f1 := InputEventKey.new()
	f1.physical_keycode = KEY_F1
	f1.pressed = true
	_root().push_input(f1, true)
	eq(dev.list.lines, [] as Array[String], "F1 stays shut")
	var ids: Array[String] = _game().state.officers
	_click(v.sortie, v.sortie.row_rect(ids.find("haeru")).get_center())
	_click(v.sortie, v.sortie.START.get_center())
	ok(v.battle != null and not v.sortie.visible)
	eq(v.battle.units.filter(func(u): return u.side == 0).map(func(u): return u.id),
			["geunchogo", "geungusu", "makgohae", "mongnageunja", "geochil", "goheung", "aji"])
	v.queue_free()

func test_a_restored_battle_skips_the_lineup():
	var s := BattleState.load_battle(FileAccess.get_file_as_string(CHIYANG + ".txt"),
			FileAccess.get_file_as_string(CHIYANG + ".json"), RulesData.load_default(), 5)
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v := await _battle_view()
	ok(v.battle != null and v.get("sortie") == null)
	v.queue_free()

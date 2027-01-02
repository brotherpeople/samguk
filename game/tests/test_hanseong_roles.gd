extends "res://tests/t.gd"

# 한성 사람들의 역할(설계서 5.2의 표).

const GIFT := "산을 넘어오며 캔 약초입니다. 보잘것없지만 받아 주십시오."
const GOT := "근초고왕이 약초를 받았습니다"
const OLD_ELDER := "관청에서 죽을 얻어먹었습니다. 치양을 되찾아 주시면 봄에는 돌아가 씨를 뿌리겠습니다."
const LEAVE := "저는 치양으로 먼저 가 보겠습니다."
const SAGWAN: Array[String] = ["올해는 적을 일이 많겠습니다.",
		"치양에서 온 사람들의 이야기도 적어 두었습니다. 이긴 쪽의 기록에는 잘 남지 않는 이야기지요.",
		"제 이름 말씀입니까. 붓을 쥔 사람의 이름은 그리 오래 남지 않습니다."]
const OLD_WOMAN := "아이 아버지는 마을에 남았어요. 집을 지키겠다고요. 무사해야 할 텐데요."

func before_each():
	Game.new_game_state_only()
	Game.state.flags = ["hanseong_refugees"] as Array[String]  # the refugees are by the office

func _view(id := "hanseong_town") -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.rng_seed = 1
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene(id)
	return v

# Talks to a figure and passes everything; the words and notices in the order they came.
func _talk(v: SceneView, id: String) -> Array[String]:
	var said: Array[String] = []
	v.click_cell(v.actor(id).cell)
	await v.arrived
	await until(func():
		var words := ""
		if v.notice.message != "":
			words = v.notice.message
		elif v.dialog.waiting():
			words = v.dialog._pages[v.dialog._page].replace("\n", " ")
		if words != "" and (said.is_empty() or said[-1] != words):
			said.append(words)
		if v.notice.message != "":
			v.notice.answer(false)
		else:
			v.dialog.next()
		return not v.busy(), 1200, "the talk with %s" % id)
	return said

# The slot written and read back, as after quitting.
func _reload(v: SceneView) -> SceneView:
	ok(Game.save(0, {}), "saved")
	v.free()
	Game.new_game_state_only()
	ok(Game.read_slot(0), "loaded")
	return _view()

# The figures' lines may fill more than one page; the words joined.
func _words(said: Array[String]) -> String:
	return " ".join(said)

func test_old_soldier_only_advises():
	var v := _view()
	var bag: Array = Game.state.bag["geunchogo"].duplicate()
	ok("어깨를 붙이고" in _words(await _talk(v, "old_soldier")))
	eq(Game.state.bag["geunchogo"], bag)
	eq(Game.state.flags, ["hanseong_refugees"] as Array[String])
	v.queue_free()

func test_elder_gives_an_herb_once():
	var v := _view()
	eq(v.actor("refugee_elder").cell, Vector2i(4, 5), "gives from by the office")
	var had: int = Game.state.bag["geunchogo"].count("yakcho")
	eq(await _talk(v, "refugee_elder"), [GIFT, GOT] as Array[String])
	eq(Game.state.bag["geunchogo"].count("yakcho"), had + 1)
	eq(_words(await _talk(v, "refugee_elder")), OLD_ELDER)
	v = _reload(v)
	eq(_words(await _talk(v, "refugee_elder")), OLD_ELDER)
	eq(Game.state.bag["geunchogo"].count("yakcho"), had + 1, "once, over a save too")
	v.queue_free()

func test_historian_leaves_by_the_gate_for_good():
	var v := _view()
	var sagwan := v.actor("sagwan")
	var ended := []
	sagwan.walked.connect(func(): ended.append([sagwan.cell,
			Rect2(Vector2(v.scroll), Vector2(SceneView.VIEW)).encloses(sagwan.hit_rect())]))
	for line in SAGWAN:
		eq(_words(await _talk(v, "sagwan")), line)
		ok("hanseong_sagwan_left" not in Game.state.flags, "not before the lines")
	eq(_words(await _talk(v, "sagwan")), LEAVE)
	var last: Array = ended[-1] if not ended.is_empty() else [SceneView.NOWHERE, false]
	ok(v.door_at(last[0]).get("to", "") == "world", "walked to the gate: %s" % last[0])
	ok(last[1], "in view as it reached the gate")
	ok(Rect2(Vector2(v.scroll), Vector2(SceneView.VIEW)).encloses(v.player.hit_rect()), "back on the king")
	eq(v.actor("sagwan"), null)
	v.free()
	v = _view()
	eq(v.actor("sagwan"), null, "the scene again")
	v = _reload(v)
	eq(v.actor("sagwan"), null, "a loaded save")
	v.free()
	v = _view("chiyang_camp")
	ok(v.actor("sagwan") != null, "still at the camp")
	v.queue_free()

func test_woman_speaks_with_the_king_once():
	var talk: Array = SceneView.read_scene("hanseong_town").actors.filter(
			func(a): return a.id == "refugee_woman")[0].get("talk", [])
	var from_king := talk.filter(func(t): return t.who == "geunchogo").size()
	ok(from_king >= 2 and from_king <= 3, "two or three exchanges")
	ok(talk.all(func(t): return t.who in ["geunchogo", "refugee_woman"]))
	var v := _view()
	var said := _words(await _talk(v, "refugee_woman"))
	ok(not talk.is_empty() and said == " ".join(talk.map(func(t): return t.text)), said)
	ok(not "아이 아버지" in said, "left for the line she stays with")
	eq(_words(await _talk(v, "refugee_woman")), OLD_WOMAN)
	v = _reload(v)
	eq(_words(await _talk(v, "refugee_woman")), OLD_WOMAN)
	v.queue_free()

func test_outside_merchant_points_in_and_the_inside_one_sells():
	var v := _view()
	var merchant := v.actor("merchant")
	eq([merchant.data.get("role"), merchant.data.has("shop")], ["guard", false])
	var said: Array[String] = []
	for i in merchant.data.lines.size() + 1:
		said.append(_words(await _talk(v, "merchant")))
		ok(not v.shop.item_list_open())
	ok("안으로 드시지요" in said[-2] and said[-1] == said[-2], "the line that repeats points to the shop")
	v.free()
	v = _view("hanseong_shop")
	eq(v.actor("merchant").data.get("shop"), "hanseong")
	v.queue_free()

extends "res://tests/t.gd"

# The two camps inside their tents (spec 3.6): the leader seated at the far end of the map table.

const LEADERS := {"chiyang_camp": "geunchogo", "goguryeo_camp": "gogugwon"}
const OFFICERS := {"chiyang_camp": ["geungusu", "makgohae", "goheung", "aji", "mongnageunja", "geochil"], "goguryeo_camp": ["myeongrimu"]}
# The two rows of chiyang_camp, left and right of the table.
const ROWS := [["geungusu", "goheung", "aji"], ["makgohae", "mongnageunja", "geochil"]]
# The say and narrate texts as they were before the move.
const LINES := {
	"chiyang_camp": [
		"치양을 앞둔 저녁. 고구려 진 쪽에서 한 사내가 백제 진영으로 걸어왔다.",
		"태자, 누가 옵니다. 고구려 진 쪽에서 오는데 칼은 차지 않았습니다.",
		"거기 서라. 고구려 진 쪽에서 오는 걸 보았다. 누구냐.",
		"사기라 합니다. 본래 백제 사람으로 나라의 말을 돌보았는데, 말 발굽을 다치게 하고는 벌이 두려워 고구려로 달아났습니다.",
		"제 입으로 죄를 말하는 자는 드뭅니다. 태자, 들어 보시지요.",
		"그런 죄를 지고 왜 돌아왔느냐. 고구려에 있으면 목숨은 붙어 있었을 텐데.",
		"거기서도 말을 돌보았습니다. 활도 배웠지요. 그래도 끝내 남의 나라 사람이었습니다.",
		"그것만으로 목숨을 걸었단 말이냐.",
		"저들이 치양 마을을 터는 것을 보았습니다. 제가 자란 마을과 똑같이 생긴 곳이었습니다.",
		"나라의 말을 다치게 하고 달아난 마부가 있었다는 말은 저도 들었습니다. 이자가 맞는 듯합니다.",
		"좋다. 그래서 무엇을 가져왔느냐.",
		"죄를 씻고 싶어 돌아왔습니다.\n저들의 군사는 많아 보여도 거의 머릿수만 채운 것이고, 날랜 군사는 붉은 깃발 아래에만 모여 있습니다.",
		"그러니 붉은 깃발을 꺾으면 적이 흔들립니다.",
		"달아났던 자의 말을 믿으라는 것이냐.",
		"믿고 말고는 내가 정한다. 할 말이 더 있느냐.",
		"다만 깃발이 꺾여도 싸움은 끝나지 않습니다. 적의 왕을 물리쳐야 끝납니다. 왕이 버티는 한 저들은 다시 모입니다.",
		"믿지 않으셔도 좋습니다. 저는 뒤에 물러나 있겠습니다.",
		"대왕, 정말 저자의 말을 따르시렵니까. 고구려가 보낸 꾀일 수도 있습니다.",
		"꾀라면 붉은 깃발 쪽에 덫이 있겠지. 참이라면 그 깃발이 저들의 기둥이다.",
		"어느 쪽이든 붉은 깃발은 꺾어야 한다. 그러니 손해 볼 일은 없다.",
		"태자, 저자의 말이 맞든 틀리든 방진은 단단히 짜 두겠습니다.",
		"장군, 선봉은 제가 섭니다. 깃발은 제 손으로 꺾겠습니다.",
		"태자, 너무 앞서 나가지는 마십시오. 저는 뒤에서 군사들을 북돋우겠습니다.",
		"좋다. 진을 펼쳐라.",
	],
	"goguryeo_camp": [
		"같은 무렵, 치양. 붉은 깃발이 들판을 덮고 있었다.",
		"고구려 왕 사유. 왕위에 오른 지 서른아홉 해째 되는 가을이었다.",
		"대왕, 둘레 마을의 곡식은 다 실었습니다. 백제 쪽은 아직 기척이 없습니다.",
		"마을에 불을 지른 자가 있다더구나. 그러지 말라 일러라. 이 땅은 곧 우리 땅이 된다.",
		"예, 대왕.",
		"대왕, 백제는 겁을 먹은 모양입니다. 성 안에 틀어박혀 나오질 않습니다.",
		"백제 왕은 그리 무른 사람이 아니다. 남쪽을 아우른 자다. 반드시 나온다.",
		"나오면 더 좋지요. 붉은 깃발 기병이 한 번 달리면 백제 보병은 갈대처럼 눕습니다.",
		"머릿수는 2만이나, 칼을 제대로 쥐는 것은 너희 붉은 깃발뿐이다.",
		"그것이 마음에 걸린다. 날랜 군사는 연을 막느라 북쪽에 두고 왔다.",
		"대왕, 그해 일을 아직도 생각하십니까.",
		"잊을 수가 없다. 연의 모용황이 환도성을 불태우던 날을.",
		"놈들은 선왕의 무덤을 파헤쳐 시신을 가져갔다. 어머님도 끌려가셨다.",
		"선왕의 유해는 이듬해 되찾았습니다. 대왕께서 몸을 낮추신 덕이었지요.",
		"어머님은 열세 해를 연에 계셨다. 아들로서, 왕으로서 그 세월을 견뎠다.",
		"이제는 다 지난 일입니다. 북쪽도 지금은 잠잠합니다.",
		"지난 일이 아니다. 백성들은 아직도 나를 북쪽에서 진 왕이라 수군댄다.",
		"북에서 잃은 것을 남에서 찾는다. 이 땅을 얻어 돌아가면 아무도 그리 말하지 못하리라.",
		"그 일은 저희 붉은 깃발이 맡겠습니다. 백제 왕의 깃발을 대왕 발아래 꽂아 드리지요.",
		"서두르지 마라. 백제도 대방 땅을 노리고 있다. 저들이 먼저 올라오게 두지는 않는다.",
		"저들이 오면 붉은 깃발로 맞는다. 그때까지 군사를 쉬게 하라.",
		"예, 대왕.",
	],
}

func _prop(d: Dictionary, kind: String) -> Dictionary:
	for p: Dictionary in d.props:
		if p.kind == kind:
			return p
	return {}

# Every figure, the hero included.
func _figures(d: Dictionary) -> Array:
	return d.actors + ([d.player] if d.has("player") else [])

func _actor(d: Dictionary, id: String) -> Dictionary:
	for a: Dictionary in _figures(d):
		if a.id == id:
			return a
	return {}

func _view(id: String) -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	v.rng_seed = 1
	Engine.get_main_loop().root.add_child(v)
	v.load_scene(id)
	return v

func test_leader_sits_at_the_far_end():
	for scene: String in LEADERS:
		var d := SceneView.read_scene(scene)
		var chair := _prop(d, "chair")
		var leader := _actor(d, LEADERS[scene])
		ok(not chair.is_empty() and not leader.is_empty(), scene + " chair and leader")
		if chair.is_empty() or leader.is_empty():
			continue
		eq(leader.cell, chair.cell, scene)
		eq(leader.get("sprite"), LEADERS[scene] + "_seated", scene)
		for a: Dictionary in _figures(d):
			if a.id != leader.id:
				ok(a.cell[1] > chair.cell[1], "%s %s is nearer the way in than the chair" % [scene, a.id])

func test_officers_line_both_sides_of_the_table():
	for scene: String in OFFICERS:
		var d := SceneView.read_scene(scene)
		var table := _prop(d, "map_table")
		var sides := {}  # left (true) or right of the table -> the x its officers stand at
		for id: String in OFFICERS[scene]:
			var x := int(_actor(d, id).cell[0])
			var left := x < int(table.cell[0])
			ok(left or x > int(table.cell[0]) + 1, "%s %s stands beside the table" % [scene, id])
			eq(sides.get_or_add(left, x), x, "%s %s in line" % [scene, id])
		if OFFICERS[scene].size() > 1:
			eq(sides.size(), 2, scene + " both sides")

func test_chiyang_officers_stand_in_two_even_rows():
	var d := SceneView.read_scene("chiyang_camp")
	var chair_x := int(_prop(d, "chair").cell[0])
	var rows := ROWS.map(func(row): return row.map(
			func(id): return Vector2i(int(_actor(d, id).cell[0]), int(_actor(d, id).cell[1]))))
	for row: Array in rows:
		eq(row.map(func(c): return c.x), [row[0].x, row[0].x, row[0].x], "one line")
		eq([row[1].y - row[0].y, row[2].y - row[1].y], [2, 2], "even spacing")
	eq(rows[0].map(func(c): return c.y), rows[1].map(func(c): return c.y), "the rows face each other")
	eq(chair_x - rows[0][0].x, rows[1][0].x - chair_x, "as far from the king on both sides")
	eq(int(_actor(d, "sagi").cell[0]), chair_x, "the visitor stands in the aisle")
	# No officer stands in front of a banner's pole.
	for prop: Dictionary in d.props.filter(func(p): return p.kind == "banner"):
		var pole := Iso.to_px(Vector2i(int(prop.cell[0]), int(prop.cell[1])))
		for c: Vector2i in rows[0] + rows[1]:
			var at := Iso.to_px(c)
			ok(at.y <= pole.y or at.y - 32 >= pole.y or absi(at.x - pole.x - 7) >= 16, "banner %s %s" % [pole, c])

func test_the_three_from_the_south_stand_in_the_camp():
	var d := SceneView.read_scene("chiyang_camp")
	for id: String in ["aji", "mongnageunja", "geochil"]:
		var a := _actor(d, id)
		eq([a.get("sprite"), a.get("face"), a.get("still")], [id, id, true], id)
		ok(not d.script.any(func(c): return str(c.get("who")) == id or str(c.get("to")) == id), id + " says nothing")

# Scene 7 is the room of scene 2 again: 「고구려 군막 안(장면 2와 같은 방)」.
func test_goguryeo_front_is_the_goguryeo_camp():
	var camp := SceneView.read_scene("goguryeo_camp")
	var front := SceneView.read_scene("goguryeo_front")
	for key in ["size", "floor", "floor_keys", "props"]:
		eq(front[key], camp[key], key)
	eq(_actor(front, "gogugwon"), _actor(camp, "gogugwon"), "the king on his chair")
	Game.new_game_state_only()
	var v := _view("goguryeo_front")
	v.dialog.fast = true
	await until(func():
			v.dialog.next()
			if v._func.ask.question != "":  # the save offered before the battle
				v._func.ask.answer(false)
			return v.last_goto != "", 900, "goguryeo_front")
	eq(v.actor("goguryeo_soldier").cell, Vector2i(int(camp.actors[2].cell[0]), 11), "out by the way in")
	v.queue_free()

func test_the_goguryeo_camp_is_at_chiyang():
	eq(SceneView.read_scene("goguryeo_camp").get("place"), "치양")

func test_confirmed_lines_unchanged():
	for scene: String in LINES:
		var said: Array = SceneView.read_scene(scene).script.filter(
				func(c): return c.cmd in ["say", "narrate"]).map(func(c): return c.text)
		eq(said, LINES[scene], scene)

func test_inside_the_tent():
	for scene: String in LEADERS:
		var d := SceneView.read_scene(scene)
		ok(d.floor_keys.values() == ["tent_inside"], scene + " floor")
		ok(d.props.any(func(p): return p.kind.begins_with("tent_inside_wall")), scene + " walls")
		var cells := _figures(d).map(func(a): return a.cell)
		for c in cells:
			eq(cells.count(c), 1, "%s two figures at %s" % [scene, c])

func test_historian_stands_by_the_way_in():
	var d := SceneView.read_scene("chiyang_camp")
	var sagwan := _actor(d, "sagwan")
	ok(not sagwan.is_empty(), "the historian is there")
	if sagwan.is_empty():
		return
	ok(sagwan.cell[1] >= 8, "by the way in")
	ok(not d.script.any(func(c): return c.get("who") == "sagwan"), "and says nothing")

# The walks of the script still arrive, and the seated king stays seated.
func test_walks_arrive_in_the_new_tent():
	for scene: String in LEADERS:
		Game.new_game_state_only()
		var v := _view(scene)
		v.dialog.fast = true
		await until(func():
				v.dialog.next()
				return v.last_goto != "", 900, scene)
		for c: Dictionary in v._data.script:
			if c.cmd == "walk":
				eq(v.actor(c.who).cell, Vector2i(int(c.to[0]), int(c.to[1])), "%s %s arrived" % [scene, c.who])
		v.queue_free()

# A save made in the old camp carries a cell that is floor in the new one: the king keeps the chair.
func test_old_save_keeps_the_king_seated():
	Game.new_game_state_only()
	Game.state.player_cell = Vector2i(6, 5)
	var v := _view("chiyang_camp")
	var chair := _prop(v._data, "chair")
	if not chair.is_empty():
		eq(v.player.cell, Vector2i(int(chair.cell[0]), int(chair.cell[1])))
	else:
		ok(false, "no chair")
	v.queue_free()

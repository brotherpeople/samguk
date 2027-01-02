extends "res://tests/t.gd"

# 가만히 선 인물의 여섯 역할: give, move, talk, join, guard, event.

const FULL := "도구가 모두 찼습니다. 정리한 뒤 다시 오십시오"
const GOT := "근초고왕이 약초를 받았습니다"

func before_each():
	Game.new_game_state_only()

func _view() -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.rng_seed = 1
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_roles")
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

func test_give_waits_for_room_and_gives_once():
	var v := _view()
	var bag: Array = Game.state.bag["geunchogo"]
	for i in GameState.BAG_SIZE:
		bag.append("tangyak")
	eq(await _talk(v, "giver"), ["이것을 받으십시오.", FULL] as Array[String])
	eq(bag.count("yakcho"), 0, "full: not given")
	ok("test_give" not in Game.state.flags)
	bag.remove_at(0)
	eq(await _talk(v, "giver"), ["이것을 받으십시오.", GOT] as Array[String])
	eq(bag.count("yakcho"), 1)
	ok("test_give" in Game.state.flags)
	bag.remove_at(0)
	eq(await _talk(v, "giver"), ["몸조심하십시오."] as Array[String])
	eq(bag.count("yakcho"), 1, "once")
	v = _reload(v)
	eq(await _talk(v, "giver"), ["몸조심하십시오."] as Array[String])
	eq(Game.state.bag["geunchogo"].count("yakcho"), 1, "once, over a save too")
	v.queue_free()

# The mover goes only once it has said all its lines.
func _hear_out(v: SceneView) -> void:
	for line in ["할 말이 있습니다.", "하나 더 있습니다."]:
		eq(await _talk(v, "mover"), [line] as Array[String])
		ok("test_move" not in Game.state.flags, "not before its lines")

func test_after_without_a_facing_keeps_the_figures_own():
	Game.state.flags = ["test_after"] as Array[String]
	var v := _view()
	eq([v.actor("guard").cell, v.actor("guard").facing], [Vector2i(6, 6), "dl"])
	v.queue_free()

func test_mover_walks_off_and_stays_gone():
	var v := _view()
	var mover := v.actor("mover")
	var ended := []
	mover.walked.connect(func(): ended.append(mover.cell))
	await _hear_out(v)
	eq(await _talk(v, "mover"), ["먼저 가겠습니다."] as Array[String])
	eq(ended[-1] if not ended.is_empty() else null, Vector2i(11, 2), "walked to the cell")
	eq(v.actor("mover"), null)
	eq(v.other_at(Vector2i(11, 2)), null, "nothing is left there")
	ok("test_move" in Game.state.flags)
	v.free()
	v = _view()
	eq(v.actor("mover"), null, "the scene again")
	v = _reload(v)
	eq(v.actor("mover"), null, "a loaded save")
	v.queue_free()

func test_mover_who_cannot_get_out_stays_to_try_again():
	var v := _view()
	v.actor("guard").place(Vector2i(11, 2))  # stands on the way out
	await _hear_out(v)
	eq(await _talk(v, "mover"), ["먼저 가겠습니다."] as Array[String])
	ok(v.actor("mover") != null, "still here")
	ok("test_move" not in Game.state.flags, "not done yet")
	v.actor("guard").place(Vector2i(5, 5))
	eq(await _talk(v, "mover"), ["먼저 가겠습니다."] as Array[String])
	eq(v.actor("mover"), null)
	ok("test_move" in Game.state.flags)
	v.queue_free()

func test_scripts_skip_a_figure_that_has_left():
	Game.state.flags = ["test_move"] as Array[String]
	var v := _view()
	await v.run_script([{"cmd": "walk", "who": "mover", "to": [1, 1]},
			{"cmd": "walk", "who": "mover", "to": [1, 1], "wait": false},
			{"cmd": "look", "who": "mover"}, {"cmd": "show", "who": "mover"}, {"cmd": "hide", "who": "mover"},
			{"cmd": "face", "who": "mover", "to": "giver"}, {"cmd": "face", "who": "giver", "to": "mover"},
			{"cmd": "open", "cities": ["hanseong"]}])
	eq(Game.state.open_cities, ["hanseong"] as Array[String], "the script reached its end")
	ok(ActorSprite.COLUMNS.has(v.actor("giver").facing), "a facing it can draw")
	v.queue_free()

func test_talk_goes_back_and_forth_once():
	var v := _view()
	eq(await _talk(v, "talker"), ["전하이십니까?", "그렇다.", "몰라뵈었습니다."] as Array[String])
	ok("test_talked" in Game.state.flags)
	eq(await _talk(v, "talker"), ["살펴 가십시오."] as Array[String])
	v = _reload(v)
	eq(await _talk(v, "talker"), ["살펴 가십시오."] as Array[String])
	v.queue_free()

func test_joiner_becomes_an_officer():
	Game.state.officers.erase("aji")  # shipped data starts with all ten
	Game.state.bag.erase("aji")
	Game.state.equip.erase("aji")
	Game.state.levels.erase("aji")
	var v := _view()
	var count := Game.state.officers.size()
	eq(await _talk(v, "joiner"), ["함께 가겠습니다."] as Array[String])
	eq(Game.state.officers.size(), count + 1)
	eq(Game.state.bag["aji"].size(), 0)
	eq(Game.state.equip.get("aji"), Game.items.start.equip.get("aji"))
	eq(Game.state.levels["aji"], int(Game.items.start.levels["aji"]))
	eq(Game.state.exp["aji"], 0)
	eq(v.actor("joiner"), null)
	v._on_button("장수")
	ok("aji" in v._officers._ids, "the officer window")
	var sortie := SortieView.new()
	Engine.get_main_loop().root.add_child(sortie)
	sortie.open({"sortie": {"forced": ["geunchogo"], "max": 8, "recommended": ["geunchogo"]}}, Game.state)
	ok("aji" in sortie._ids, "the sortie screen")
	sortie.free()
	v.free()
	v = _view()
	eq(v.actor("joiner"), null, "gone for good")
	eq(Game.state.officers.count("aji"), 1)
	v.queue_free()

func test_guard_only_advises():
	var v := _view()
	for i in 2:
		eq(await _talk(v, "guard"), ["뒤를 살피십시오."] as Array[String])
	eq(Game.state.flags.size(), 0)
	v.queue_free()

func test_event_runs_its_script_once():
	var v := _view()
	eq(await _talk(v, "herald"), ["급한 소식입니다."] as Array[String])
	eq(Game.state.open_cities, ["hanseong", "chiyang"] as Array[String])
	ok("test_event" in Game.state.flags)
	Game.state.open_cities.clear()
	eq(await _talk(v, "herald"), ["다 전했습니다."] as Array[String])
	eq(Game.state.open_cities.size(), 0, "not again")
	v.queue_free()

func test_roles_ok_names_the_still_without_one():
	var scene := {"actors": [{"id": "a"}, {"id": "b", "still": true, "role": "guard"},
			{"id": "c", "still": true, "shop": "hanseong"}, {"id": "d", "still": false},
			{"id": "e", "still": true, "role": "dance"}]}
	eq(SceneView.roles_ok(scene), ["a", "e"] as Array[String])

func test_every_still_figure_has_a_role():
	var seen := 0
	for file in DirAccess.get_files_at("res://data/scenes"):
		if file.begins_with("test_") and file != "test_roles.json":
			continue
		var scene := SceneView.read_scene(file.get_basename())
		eq(SceneView.roles_ok(scene), [] as Array[String], file)
		seen += scene.get("actors", []).size()
	ok(seen > 30, "real scenes were read: %d" % seen)

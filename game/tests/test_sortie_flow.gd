extends "res://tests/t.gd"

# 출진 전 흐름: 저장 안내, 자동 행군, 출진 화면부터 다시 하기.

const ASK := "여기서 저장하시겠습니까?"
const SORTIE := {"map": "chiyang", "win": "goguryeo_retreat", "sortie": true}
const BATTLE_CMD := {"cmd": "battle", "map": "chiyang", "win": "goguryeo_retreat"}

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func _root() -> Window:
	return Engine.get_main_loop().root

# The story scene before the battle, its script done up to the save question; null if that never came.
func _asked() -> SceneView:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	v.rng_seed = 1
	_root().add_child(v)
	v.load_scene("goguryeo_front")
	v.dialog.fast = true
	var asked := await until(func():
			v.dialog.next()
			return v._func.ask.question != "" or v.last_goto != "", 800, "the save question")
	if asked and v._func.ask.question == "":
		failures.append("left without asking to save")
	return v if v._func.ask.question != "" else null

# A battle screen made from what Game holds.
func _battle_view() -> Node2D:
	await Engine.get_main_loop().physics_frame
	var v: Node2D = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	_root().add_child(v)
	return v

func _at_sortie(msg: String) -> void:
	var v := await _battle_view()
	eq(v.state, v.State.SORTIE, msg)
	eq(v.battle, null, msg + ": no battle yet")
	v.queue_free()

func test_no_goes_on_without_saving():
	var v := await _asked()
	if v == null:
		return
	eq(v._func.ask.question, ASK)
	ok(v.busy(), "the scene is locked while it asks")
	v._func.ask.answer(false)
	if not await until(func(): return v.last_goto != "", 120, "leaving"):
		return
	eq(v.last_goto, "battle chiyang")
	for slot in 3:
		eq(_game().store.summary(slot), SaveStore.EMPTY)
	v.queue_free()
	_game().goto_battle("chiyang", "goguryeo_retreat")
	await _at_sortie("after 아니오")

func test_yes_saves_the_place_before_the_sortie():
	var g := _game()
	var v := await _asked()
	if v == null:
		return
	v._func.ask.answer(true)
	eq(v._func.list.lines.size(), 3, "the slots")
	v._func.list.right_click()
	eq(v._func.ask.question, ASK, "one step back")
	v._func.ask.answer(true)
	v._func.list.click_line(0)
	eq(v._func.ask.message, "저장했습니다")
	eq(v.last_goto, "", "not before the notice is passed")
	v._func.ask.answer(false)
	if not await until(func(): return v.last_goto != "", 120, "leaving"):
		return
	eq(v.last_goto, "battle chiyang")
	eq(g.store.read(0).get("battle"), SORTIE)
	v.queue_free()
	g.new_game_state_only()
	ok(g.read_slot(0))
	eq(g.battle_dict, SORTIE)
	g.goto_saved()
	eq([g.last_change, g.pending_win], ["res://view/battle.tscn", "goguryeo_retreat"])
	await _at_sortie("the loaded save")

# A mid-battle save from before the officers: our side was unnamed troops.
func test_old_mid_battle_save_starts_at_the_sortie():
	var g := _game()
	var s := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
			FileAccess.get_file_as_string("res://data/maps/chiyang.json"), RulesData.load_default(), 5)
	var d := s.to_dict()
	for pair: Array in [[2, "baekje_foot_1"], [3, "baekje_scholar"], [4, "baekje_flag"]]:
		d.units[pair[0]].id = pair[1]
	g.state.gold = 55
	g.save(1, {"map": "chiyang", "win": "goguryeo_retreat", "state": d})
	g.new_game_state_only()
	ok(g.read_slot(1), "not thrown away")
	eq(g.battle_dict, SORTIE)
	eq(g.state.gold, 55)
	await _at_sortie("the old save")

func test_broken_battle_is_still_refused():
	var g := _game()
	for battle: Dictionary in [{"map": "chiyang", "win": "x", "sortie": "yes"},
			{"map": "chiyang", "sortie": true}, {"map": "nowhere", "win": "x", "sortie": true},
			{"map": "chiyang", "win": "x", "state": {"turn": 1}}]:
		g.save(1, battle)
		ok(not g.read_slot(1), str(battle))

func test_retry_after_defeat_is_the_sortie():
	var g := _game()
	var first := await _battle_view()
	first.no_scene_change = false  # Game only records where it would go
	var going: Array[String] = ["geunchogo", "geungusu"]
	first.sortie.visible = false
	first.begin(going)
	first.battle.result = -1
	first.after_result()
	eq(g.last_change, "res://view/battle.tscn")
	first.free()
	var second := await _battle_view()
	eq(second.state, second.State.SORTIE, "retry")
	eq(second.battle, null, "retry: no battle yet")
	eq(Array(second.sortie.picked), Array(going), "the lineup last picked")
	second.free()
	var third := await _battle_view()
	var recommended: Array = SaveStore.read_json("res://data/maps/chiyang.json").sortie.recommended
	eq(Array(third.sortie.picked), recommended, "a new battle starts from the recommended")
	third.free()

func test_march_then_the_question():
	var g := _game()
	g.maps_dir = "res://tests/data/"
	g.state.city = "hanseong"
	eq(g.march_of("chiyang"), {}, "the player walked to Chiyang")
	await Engine.get_main_loop().physics_frame
	var scene: SceneView = load("res://view/scene.tscn").instantiate()
	_root().add_child(scene)  # Game only records where it would go
	scene.run_script([{"cmd": "battle", "map": "march_test", "win": "goguryeo_retreat"}])
	if not await until(func(): return scene.last_goto != "", 120, "to the map"):
		return
	eq(scene.last_goto, "march march_test")
	eq(scene._func.ask.question, "", "the question comes after the march")
	eq(g.last_change, "res://view/world.tscn")
	scene.free()
	var v: WorldView = load("res://view/world.tscn").instantiate()
	_root().add_child(v)
	var start := Vector2i(WorldView._point(v.map.cities.hanseong.pos))
	var goal := Vector2i(WorldView._point(v.map.cities.chiyang.pos))
	eq(v.hero_at, start)
	ok(v.busy(), "nothing to do while they march")
	await Engine.get_main_loop().physics_frame
	await Engine.get_main_loop().physics_frame
	ok(v.hero_at != start and v.hero_at != goal, "on the road: %s" % v.hero_at)
	eq(v._func.ask.question, "", "not asked on the road")
	if not await until(func(): return v._func.ask.question != "", 600, "the question"):
		return
	eq(v._func.ask.question, ASK)
	eq(v.hero_at, goal)
	eq(g.state.city, "chiyang")
	v._func.ask.answer(false)
	if not await until(func(): return v.last_goto != "", 120, "leaving"):
		return
	eq(v.last_goto, "battle march_test")
	eq([g.last_change, g.pending_win], ["res://view/battle.tscn", "goguryeo_retreat"])
	v.queue_free()

func test_every_sortie_map_is_consistent():
	var seen := 0
	for file in DirAccess.get_files_at("res://data/maps"):
		if not file.ends_with(".json"):
			continue
		var d := SaveStore.read_json("res://data/maps/" + file)
		if not d.has("sortie"):
			continue
		seen += 1
		var s: Dictionary = d.sortie
		ok(s.forced.all(func(id): return id in s.recommended), file + " forced in recommended")
		ok(s.recommended.size() <= s.max and s.max <= s.slots.size(), file + " sizes")
	ok(seen > 0)

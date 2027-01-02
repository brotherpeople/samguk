extends "res://tests/t.gd"

const SCENES := ["prologue", "goguryeo_camp", "hanseong_palace", "hanseong_town", "hanseong_shop", "chiyang_camp",
		"goguryeo_front", "goguryeo_retreat", "chiyang_after", "ending"]
const FACINGS := ["dr", "dl", "ur", "ul"]

func _scene(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes/%s.json" % id))

func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

# The one-time script and the usual one.
func _commands(d: Dictionary) -> Array:
	return d.get("once", {}).get("script", []) + d.get("script", [])

# The one figure that may stand on a blocked cell: one sitting still on a chair.
func _on_chair(d: Dictionary, a: Dictionary) -> bool:
	return a.get("still", true) and d.get("props", []).any(
			func(p): return p.kind == "chair" and _cell(p.cell) == _cell(a.cell))

func _image_exists(c: Dictionary) -> bool:
	return c.get("image", "") == "" or ResourceLoader.exists("res://assets/story/%s.png" % c.image)

func _says(id: String) -> Array:
	return _scene(id).script.filter(func(c): return c.cmd == "say")

func test_every_reference_exists():
	var faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/people.json"))
	for id in SCENES:
		var d := _scene(id)
		ok(d != null, id)
		var ids := {}
		if d.has("player"): ids[d.player.id] = true
		for a in d.get("actors", []):
			ids[a.id] = true
			ok(people.has(a.sprite), "%s sprite %s" % [id, a.sprite])
			ok(faces.has(a.face), "%s face %s" % [id, a.face])
		for c in _commands(d):
			# A speaker without a figure brings its own face and name.
			if c.cmd == "say" and not ids.has(c.who):
				ok(faces.has(c.get("face", "")) and c.get("name", "") != "", "%s speaker %s" % [id, c.who])
			if c.cmd == "goto":
				ok(c.scene in SCENES, "%s goto %s" % [id, c.scene])
		for door in d.get("doors", []) + d.get("exits", []):
			ok(door.to == "world" or door.to in SCENES, "%s door %s" % [id, door.to])

# Every id and cell a script, door or actor names, so that a typo fails here and not in the game.
func test_every_script_id_and_cell_is_sound():
	var props: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/props.json"))
	for id in SCENES:
		var d := _scene(id)
		var g := SceneView.grid_for(d)
		var ids := {}
		if d.has("player"):
			ids[d.player.id] = true
			ok(g.walkable(_cell(d.player.cell)) or _on_chair(d, d.player), "%s player cell" % id)
		for row: String in d.get("floor", []):
			eq(row.length(), int(d.size[0]), "%s floor row" % id)
		eq(d.get("floor", []).size(), int(d.get("size", [0, 0])[1]), "%s floor rows" % id)
		for p in d.get("props", []):
			ok(props.has(p.kind), "%s prop %s" % [id, p.kind])
		for a in d.get("actors", []):
			ok(not ids.has(a.id), "%s actor id twice %s" % [id, a.id])
			ids[a.id] = true
			ok(g.walkable(_cell(a.cell)) or _on_chair(d, a), "%s actor cell %s" % [id, a.id])
			ok(a.get("facing", "dr") in FACINGS, "%s facing %s" % [id, a.id])
			if not a.get("still", true):
				var z := Rect2i(a.zone[0], a.zone[1], a.zone[2], a.zone[3])
				ok(z.has_point(_cell(a.cell)), "%s %s starts in its zone" % [id, a.id])
			if a.has("after"):
				ok(g.walkable(_cell(a.after.cell)), "%s actor after %s" % [id, a.id])
		for c in _commands(d):
			match c.cmd:
				"say":
					ok(ids.has(c.who) or c.has("face"), "%s speaker %s" % [id, c.who])
					ok(c.get("to") == null or ids.has(c.to), "%s listener %s" % [id, c.get("to")])
				"look", "show", "hide":
					ok(ids.has(c.who), "%s %s %s" % [id, c.cmd, c.who])
				"walk":
					ok(ids.has(c.who), "%s walker %s" % [id, c.who])
					ok(g.walkable(_cell(c.to)), "%s walk to %s" % [id, c.to])
				"face":
					ok(ids.has(c.who), "%s facer %s" % [id, c.who])
					ok(ids.has(c.to) or c.to in FACINGS, "%s face to %s" % [id, c.to])
				"goto":
					ok(c.scene in SCENES, "%s goto %s" % [id, c.scene])
				"battle":
					ok(FileAccess.file_exists("res://data/maps/%s.json" % c.map), "%s map %s" % [id, c.map])
					ok(c.win in SCENES, "%s win %s" % [id, c.win])
				"narrate", "picture":
					ok(_image_exists(c), "%s image %s" % [id, c.get("image")])
		for door in d.get("doors", []) + d.get("exits", []):
			ok(g.walkable(_cell(door.cell)), "%s door cell %s" % [id, door.cell])
			if door.to != "world" and door.has("at"):
				ok(SceneView.grid_for(_scene(door.to)).walkable(_cell(door.at)), "%s door lands %s" % [id, door.at])

func test_free_scenes_can_reach_every_door():
	for id in ["hanseong_town", "hanseong_shop"]:
		var d := _scene(id)
		var g := SceneView.grid_for(d)
		var start := Vector2i(d.player.cell[0], d.player.cell[1])
		# Standing figures never step aside. Free movement starts after the one-time script.
		var still: Array[Vector2i] = []
		for a in d.actors:
			if a.get("still", true):
				still.append(_cell(a.get("after", a).cell))
		for door in d.get("doors", []) + d.get("exits", []):
			var c := Vector2i(door.cell[0], door.cell[1])
			ok(not g.path(start, c).is_empty(), "%s cannot reach %s" % [id, c])
			ok(not g.path(start, c, still).is_empty(), "%s blocked by a figure %s" % [id, c])
		for a in d.actors:
			var at := _cell(a.get("after", a).cell)
			var talkable := SceneGrid.DIRS.any(func(dir): return not g.path(start, at + dir, still).is_empty())
			ok(talkable, "%s cannot talk to %s" % [id, a.id])

func test_shop_door_and_exit_meet():
	var town := _scene("hanseong_town")
	var shop := _scene("hanseong_shop")
	var door: Dictionary = town.doors.filter(func(x): return x.to == "hanseong_shop")[0]
	var out: Dictionary = shop.exits.filter(func(x): return x.to == "hanseong_town")[0]
	eq((_cell(out.at) - _cell(door.cell)).length_squared(), 1, "the exit lands in front of the door")
	ok(shop.actors.any(func(a): return a.get("shop") == "hanseong"), "a merchant sells")

func test_chain_reaches_battle():
	# prologue -> tent -> palace -> town(free) -> world -> chiyang_camp -> front -> battle -> retreat -> after
	for step in [["prologue", "goguryeo_camp"], ["goguryeo_camp", "hanseong_palace"],
			["hanseong_palace", "hanseong_town"], ["chiyang_camp", "goguryeo_front"],
			["goguryeo_retreat", "chiyang_after"], ["chiyang_after", "ending"]]:
		eq(_scene(step[0]).script[-1], {"cmd": "goto", "scene": step[1]}, step[0])
	ok(_scene("hanseong_palace").script.any(func(c): return c.cmd == "open" and "chiyang" in c.cities))
	ok(_scene("hanseong_town").exits.any(func(e): return e.to == "world"))
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/han.json"))
	eq(w.cities.chiyang.scene, "chiyang_camp")
	eq(w.cities.hanseong.scene, "hanseong_town")
	eq(_scene("goguryeo_front").script[-1], {"cmd": "battle", "map": "chiyang", "win": "goguryeo_retreat"})
	ok(_scene("ending").script.any(func(c): return c.cmd == "narrate" and "SIL Open Font License 1.1" in c.text))

# Losing the battle the front leads to and clicking the result screen is the retry: the same battle
# again, not the retreat that follows a victory.
func test_retry_after_defeat_skips_the_retreat():
	var battle: Dictionary = _scene("goguryeo_front").script[-1]
	eq(battle.win, "goguryeo_retreat")
	var g: Node = Engine.get_main_loop().root.get_node("Game")
	g.goto_battle(battle.map, battle.win)
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v = load("res://view/battle.tscn").instantiate()
	var going: Array[String] = ["geunchogo", "geungusu"]
	v.begin(going)
	Engine.get_main_loop().root.add_child(v)
	g.last_change = ""
	g.pending_win = ""
	v.battle.result = -1
	v.after_result()
	eq(v.last_action, "restart")
	eq(g.last_change, "res://view/battle.tscn", "the battle again")
	eq(g.pending_win, "goguryeo_retreat", "which still has the retreat ahead of it")
	ok(g.state.scene != "goguryeo_retreat", "not there yet")
	v.queue_free()

func test_soldier_runs_into_the_tent():
	Game.new_game_state_only()
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v._fading = true  # hold the script back to see the scene as it opens
	v.load_scene("goguryeo_front")
	ok(not v.actor("goguryeo_soldier").visible, "not in the tent yet")
	v._fading = false
	v._play()
	await Engine.get_main_loop().physics_frame
	ok(v.actor("goguryeo_soldier").visible, "he comes running in")
	v.queue_free()

# The enemy's scenes only play: nobody walks about and there is no hero.
func test_enemy_scenes_only_play():
	for id in ["goguryeo_camp", "goguryeo_front", "goguryeo_retreat"]:
		var d := _scene(id)
		ok(not d.has("player") and not d.has("once"), id)
		ok(d.script.all(func(c): return c.cmd != "free"), id)

# Every row of the approved dialogue is in the scenes, with its speaker, word for word and in order.
# A row numbered like "9-1b" is the line said instead when the red flag stood ("unless_flag").
func test_dialogue_is_the_approved_one():
	var path := ProjectSettings.globalize_path("res://").path_join("../docs/story/chapter3-dialogue.md")
	var ids := {"서술": ""}  # name -> id, from the rows that give it in brackets
	var rows := {}  # scene number -> [name, text]
	var others := {}  # the same for the "b" rows
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var cells := Array(line.split("|")).map(func(c): return c.strip_edges())
		if cells.size() < 6 or not cells[1].contains("-") or not cells[1].split("-")[0].is_valid_int():
			continue
		var number := int(cells[1].split("-")[0])
		var text: String = cells[3] if cells.size() == 6 else cells[4]  # the residents' table has no listener
		var speaker: String = cells[2].get_slice(" (", 0)
		if " (" in cells[2]:
			ids[speaker] = cells[2].get_slice(" (", 1).trim_suffix(")")
		var into: Dictionary = others if cells[1].ends_with("b") else rows
		if not into.has(number):
			into[number] = []
		into[number].append([speaker, text])
	var scenes := {1: "prologue", 2: "goguryeo_camp", 3: "hanseong_palace", 4: "hanseong_town", 6: "chiyang_camp",
			7: "goguryeo_front", 9: "goguryeo_retreat", 10: "chiyang_after"}
	var total := 0
	var alternates := 0
	var row_of := func(c): return [c.get("who", ""), c.text.replace("\n", " ")]  # a break is layout, not words
	var id_of := func(row): return [ids.get(row[0], row[0]), row[1]]
	for number: int in scenes:
		var d := _scene(scenes[number])
		var spoken: Array = _commands(d).filter(func(c): return c.has("text"))
		var said: Array = spoken.filter(func(c): return not c.has("unless_flag")).map(row_of)
		var instead: Array = spoken.filter(func(c): return c.has("unless_flag")).map(row_of)
		eq(instead, others.get(number, []).map(id_of), scenes[number] + " alternates")
		alternates += instead.size()
		for a in d.get("actors", []):
			said.append_array(a.get("lines", []).map(func(text): return [a.id, text]))
		var approved: Array = rows[number].map(id_of)
		if number == 4:  # the residents' talk is not in one order
			said.sort()
			approved.sort()
		eq(said, approved, scenes[number])
		total += said.size()
	eq(total, 162)
	eq(alternates, 5)

# The battle lines of the document are the map's, in order: the opening, the retreats in unit order,
# then the talk of the lose conditions.
func test_battle_lines_are_the_documented_ones():
	var path := ProjectSettings.globalize_path("res://").path_join("../docs/story/chapter3-dialogue.md")
	var documented := []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var cells := Array(line.split("|")).map(func(c): return c.strip_edges())
		if cells.size() >= 6 and cells[1].begins_with("전-"):
			documented.append([cells[2].get_slice(" (", 1).trim_suffix(")"), cells[3]])
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	# The officers added later have their lines in a document of their own.
	var added := FileAccess.get_file_as_string(path.get_base_dir().path_join("chapter3-battle-lines-new.md"))
	var added_said := []
	var added_thoughts := []
	for line in added.split("\n"):
		var cells := Array(line.split("|")).map(func(c): return c.strip_edges())
		if cells.size() >= 5 and cells[1].begins_with("새"):
			var row := [cells[2].get_slice(" (", 1).trim_suffix(")"), cells[3]]
			(added_said if cells[1].begins_with("새전-") else added_thoughts).append(row)
	var officers: Dictionary = map.officer_lines
	var old: Array = officers.keys().filter(func(id): return not added_said.any(func(r): return r[0] == id))
	var enemies: Array = map.units.filter(func(u): return u.has("retreat_line"))
	var said: Array = map.get("start_talk", []).map(func(c): return [c.who, c.text])
	for id in old:
		said.append([id, officers[id].retreat_line])
	for u: Dictionary in enemies:
		said.append([u.id, u.retreat_line])
	eq(officers.keys().filter(func(id): return id not in old).map(func(id): return [id, officers[id].retreat_line]),
			added_said, "the new retreats")
	for leaf in Conditions.leaves(map.lose):
		said.append_array(leaf.get("talk", []).map(func(c): return [c.who, c.text]))
	ok(not said.is_empty(), "battle lines")
	eq(said, documented)
	var thoughts := []
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var cells := Array(line.split("|")).map(func(c): return c.strip_edges())
		if cells.size() >= 5 and cells[1].begins_with("생-"):
			thoughts.append([cells[2].get_slice(" (", 1).trim_suffix(")"), cells[3]])
	eq(thoughts.size() + added_thoughts.size(), officers.size() + map.units.size(), "a thought a unit")
	eq(old.map(func(id): return [id, officers[id].thought])
			+ map.units.map(func(u): return [u.id, u.get("thought", "")]), thoughts)
	eq(officers.keys().filter(func(id): return id not in old).map(func(id): return [id, officers[id].thought]),
			added_thoughts, "the new thoughts")

# Runs a scene, passing every line, until it leaves or hands over to the player.
func _auto(id: String) -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	v.rng_seed = 1
	Engine.get_main_loop().root.add_child(v)
	v.load_scene(id)
	v.dialog.fast = true  # the right button held: a page a frame, no hops
	var frames := 0
	while v.last_goto == "" and v.busy() and frames < 1000:
		v.dialog.next()
		if v._func.ask.question != "":  # the save offered before a battle
			v._func.ask.answer(false)
		await Engine.get_main_loop().physics_frame
		frames += 1
	return v

# The story leads through the save question and the sortie screen into the battle.
func test_front_scene_plays_on_into_the_battle():
	var g: Node = Engine.get_main_loop().root.get_node("Game")
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var scene: SceneView = await _auto("goguryeo_front")
	eq([scene.last_goto, scene._func.ask.question], ["battle chiyang", ""])
	scene.free()
	g.goto_battle("chiyang", "goguryeo_retreat")
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	eq(v.state, v.State.SORTIE)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = SortieView.START.get_center()
	v.sortie._input(click)
	await until(func():
			v.dialog.next()
			if v.notice._open:
				v.notice._close()
			return v.state == v.State.IDLE and v.battle != null, 900, "the battle is the player's")
	v.queue_free()

func test_auto_run_every_scripted_scene():
	# 설계 13.3: 대본을 자동으로 넘겨 끝까지 오류 없이 가는지
	var expect := {"prologue": "goguryeo_camp", "goguryeo_camp": "hanseong_palace",
		"hanseong_palace": "hanseong_town", "chiyang_camp": "goguryeo_front", "goguryeo_front": "battle chiyang",
		"goguryeo_retreat": "chiyang_after", "chiyang_after": "ending", "ending": "title"}
	for id in expect:
		Game.new_game_state_only()
		var v: SceneView = await _auto(id)
		eq(v.last_goto, expect[id], id)
		v.queue_free()

# The lines of the two scenes after the battle that depend on whether the red flag was brought down.
const FLAG_LINES := {
	"goguryeo_retreat": [
		["붉은 깃발이 꺾이자 고구려군은 무너졌다. 살아남은 군사들이 북으로 달아났다.",
				"고구려 왕이 물러나자 고구려군도 뒤를 따랐다. 붉은 깃발은 꺾이지 않은 채 북으로 향했다."],
		["깃발은…. 붉은 깃발은 어찌 되었느냐.", "깃발은…. 붉은 깃발은 무사하냐."],
		["꺾였습니다. 그 마부가 저들에게 일러바친 것이 틀림없습니다.",
				"무사합니다. 허나 저들은 우리 진을 훤히 알고 있었습니다. 그 마부가 일러바친 것이 틀림없습니다."],
		["저를 벌하십시오. 깃발을 지키지 못했습니다.", "저를 벌하십시오. 깃발은 지켰으나 싸움은 지고 말았습니다."],
	],
	"chiyang_after": [
		["붉은 깃발이 꺾이자 저들은 정말로 흩어졌습니다. 사기의 말이 맞았습니다.",
				"고구려 왕이 물러나자 저들도 흩어졌습니다. 깃발은 놓쳤지만 사기의 말은 맞았습니다."],
	],
}

func test_flag_branches_play_through():
	for fell in [true, false]:
		for id in FLAG_LINES:
			Game.new_game_state_only()
			Game.state.set_flag("chiyang_flag_fell", fell)
			var v: SceneView = load("res://view/scene.tscn").instantiate()
			v.no_scene_change = true
			v.rng_seed = 1
			Engine.get_main_loop().root.add_child(v)
			v.load_scene(id)
			var said := {}
			v.dialog.advanced.connect(func(): said[" ".join(v.dialog._pages).replace("\n", " ")] = true)
			v.dialog.fast = true
			var cut_4 := [false]  # seen on any frame
			await until(func():
					var picture: Texture2D = v.dialog._picture
					cut_4[0] = cut_4[0] or (picture != null and picture.resource_path.ends_with("cut_4.png"))
					v.dialog.next()
					return v.last_goto != "", 500, id)
			for pair: Array in FLAG_LINES[id]:
				eq(said.has(pair[0]), fell, "%s %s: %s" % [id, fell, pair[0]])
				eq(said.has(pair[1]), not fell, "%s %s: %s" % [id, fell, pair[1]])
			eq(cut_4[0], fell and id == "goguryeo_retreat", "%s %s cut_4" % [id, fell])
			v.queue_free()

# The first picture, under the fade, is picked from the commands that will run.
func test_no_flag_scene_fades_in_on_black():
	for fell in [false, true]:
		Game.new_game_state_only()
		Game.state.scene = "goguryeo_retreat"
		Game.state.set_flag("chiyang_flag_fell", fell)
		var v: SceneView = load("res://view/scene.tscn").instantiate()
		v.no_scene_change = true
		Engine.get_main_loop().root.add_child(v)
		await until(func(): return not v._data.is_empty(), 60, "loaded")
		ok(v._fading, "fading in")
		var seen := {}  # has_picture() on each frame of the fade
		await until(func():
				if v._fading:
					seen[v.dialog.has_picture()] = true
				return not v._fading, 200, "faded in")
		eq(seen.keys(), [fell], "picture under the fade, flag fell %s" % fell)
		v.queue_free()

func test_refugees_come_in_once():
	Game.new_game_state_only()
	var v: SceneView = await _auto("hanseong_town")
	ok(not v.busy(), "the town is the player's")
	eq(Game.state.flags, ["hanseong_refugees"] as Array[String])
	eq(v.player.cell, Vector2i(13, 4), "the king went to them")
	eq(v.actor("refugee_elder").cell, Vector2i(4, 5))
	eq(v.actor("refugee_woman").cell, Vector2i(6, 5))
	v.queue_free()
	var again: SceneView = await _auto("hanseong_town")
	eq(again.actor("refugee_elder").cell, Vector2i(4, 5), "they stay by the office")
	eq(again.actor("refugee_woman").cell, Vector2i(6, 5))
	v = again
	v.queue_free()

# The soldier who leaves the tent is out of sight.
func test_soldier_leaves_the_tent():
	Game.new_game_state_only()
	var v: SceneView = await _auto("goguryeo_camp")
	ok(not v.actor("goguryeo_soldier").visible)
	v.queue_free()

func test_ending_texts():
	var narrations: Array = _scene("ending").script.filter(func(c): return c.cmd == "narrate").map(func(c): return c.text)
	eq(narrations, ["시제품 2는 여기까지", "산 물건의 효과는 다음 시제품에서",
			"HBIOS-SYS © 2022-2024 Lee Minseo, SIL Open Font License 1.1\nIBM EGA 8x14 글자 © 2015-2020 VileR (int10h.org), CC BY-SA 4.0, creativecommons.org/licenses/by-sa/4.0"])
	eq(_scene("ending").script[-1], {"cmd": "title"})

# Free scenes have no one-time story before [free], so entering again or loading there replays nothing.
func test_free_scenes_only_free():
	for id in ["hanseong_town", "hanseong_shop"]:
		eq(_scene(id).script, [{"cmd": "free"}], id)

func test_palace_opens_the_way():
	Game.new_game_state_only()
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("hanseong_palace")
	var frames := 0
	while v.last_goto == "" and frames < 1000:
		v.dialog.next()
		await Engine.get_main_loop().physics_frame
		frames += 1
	eq(v.last_goto, "hanseong_town")
	eq(Game.state.open_cities, ["hanseong", "chiyang"] as Array[String])
	v.queue_free()

# Task 15: only the map set state.city; a scene of another city sets it too.
func test_scene_sets_its_city():
	for case in [["chiyang_camp", "hanseong", "chiyang"], ["hanseong_town", "chiyang", "hanseong"],
			["prologue", "chiyang", "chiyang"]]:
		Game.new_game_state_only()
		Game.state.city = case[1]
		var v: SceneView = load("res://view/scene.tscn").instantiate()
		v.no_scene_change = true
		Engine.get_main_loop().root.add_child(v)
		v.load_scene(case[0])
		eq(Game.state.city, case[2], case[0])
		v.queue_free()

# Task 13: a scene that opens on a narration has its picture up while it fades in, words after.
func test_narration_scene_fades_in_on_its_picture():
	Game.state.scene = "prologue"
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	var frames := 0
	while v._data.is_empty() and frames < 60:
		await Engine.get_main_loop().physics_frame
		frames += 1
	ok(v._fading, "fading in")
	ok(v.dialog.visible, "the picture is up")
	ok(v.dialog.has_picture(), "with its picture")
	ok(not v.dialog.waiting(), "no words yet")
	for i in 40:
		await Engine.get_main_loop().physics_frame
	ok(v.dialog.waiting(), "then the words")
	v.queue_free()

# 설계 6.3: every line of every scene in the narrower window.
func test_all_texts_fit_the_box():
	eq(DialogLayout.MAX_WIDTH, 336)
	for id in SCENES:
		var d := _scene(id)
		var texts: Array = _commands(d).filter(func(c): return c.has("text")).map(func(c): return c.text)
		for a in d.get("actors", []):
			texts.append_array(a.get("lines", []))
		for text: String in texts:
			var pages := DialogLayout.pages(text)
			for page in pages:
				var lines: PackedStringArray = page.split("\n")
				ok(lines.size() <= DialogLayout.LINES, page)
				for line in lines:
					ok(DialogLayout.text_width(line) <= DialogLayout.MAX_WIDTH, line)
			for paragraph in text.split("\n"):
				if DialogLayout._lines(paragraph).size() <= DialogLayout.LINES:
					ok(Array(pages).any(func(p): return paragraph in p.replace("\n", " ")),
							"whole on a page: " + paragraph)

func test_sagis_answer_leaves_no_orphan_page():
	var text: String = _commands(_scene("chiyang_camp")).filter(
			func(c): return c.get("text", "").begins_with("죄를 씻고"))[0].text
	var pages := DialogLayout.pages(text)
	eq(pages.size(), 2)
	eq(pages[0], "죄를 씻고 싶어 돌아왔습니다.")

# Each credit stays whole on one page.
func test_credits_are_not_split_across_pages():
	var credit: String = _scene("ending").script.filter(
			func(c): return c.cmd == "narrate" and "SIL" in c.text)[0].text
	var pages := DialogLayout.pages(credit)
	for paragraph in credit.split("\n"):
		ok(pages.any(func(p): return p.replace("\n", " ") == paragraph or paragraph in p.replace("\n", " ")),
				"whole on a page: " + paragraph)
	eq(pages.size(), 2)

func test_ending_narrates_on_black():
	var box := DialogBox.new()
	Engine.get_main_loop().root.add_child(box)
	box.narrate("", "시제품 2는 여기까지")
	ok(box.visible)
	ok(not box.has_picture())
	box.next()
	box.next()
	ok(box.visible, "the black stays while the scene goes on")
	box.queue_free()

# The two approved lines that exclaim (9-2, 10-12).
const EXCLAIMED := ["대왕, 말을 멈추지 마십시오! 백제 기병이 바짝 따라옵니다.",
		"하하하! 박사의 붓 앞에서는 왕도 숨을 곳이 없다. 너도 단념하거라."]

func test_speech_rules():
	var speech: Array = []
	for id in SCENES:
		var d := _scene(id)
		speech.append_array(_commands(d).filter(func(c): return c.cmd == "say").map(func(c): return c.text))
		for a in d.get("actors", []):
			speech.append_array(a.get("lines", []))
	for text: String in speech:
		ok(not ("근초고왕" in text or "고국원왕" in text), "posthumous title in speech: " + text)
		ok(not "!" in text or text in EXCLAIMED, "exclamation: " + text)

func test_palace_dialogue():
	var says := _says("hanseong_palace")
	var all := "".join(says.map(func(c): return c.text))
	for word in ["태자", "장군", "박사"]:
		ok(word in all, word)
	ok(says.any(func(c): return c.who == "geungusu" and "선봉" in c.text), "the prince leads the van")
	ok(says.any(func(c): return c.who == "jinjeong"), "the minister boasts")
	var last: String = says[-1].text
	ok("성문으로 나가 치양으로" in last and "떠나기 전에 저자를 둘러보고 채비를" in last, last)

func test_camp_dialogue():
	var d := _scene("chiyang_camp")
	var sagi: Array = d.script.filter(func(c): return c.cmd == "say" and c.who == "sagi")
	ok(not sagi.is_empty() and sagi.all(func(c): return c.to in ["geungusu", "geunchogo"]), "sagi speaks to the royals")
	var flag := sagi.filter(func(c): return "붉은 깃발을 꺾으면" in c.text and "흔들" in c.text)
	var king := sagi.filter(func(c): return "왕을 물리쳐야" in c.text)
	ok(flag.size() == 1 and king.size() == 1 and flag[0] != king[0], "two lines, said apart")
	var last_said: int = d.script.rfind(sagi[-1])
	ok(d.script.slice(last_said).any(func(c): return c.cmd == "walk" and c.who == "sagi"), "sagi withdraws")

func test_town_people_and_props():
	var d := _scene("hanseong_town")
	var by_id := {}
	for a in d.actors:
		by_id[a.sprite] = a
	for sprite in ["old_soldier", "merchant", "sagwan"]:
		ok(by_id.has(sprite) and by_id[sprite].get("still", true), sprite + " stands")
	for sprite in ["man", "woman", "child"]:
		ok(by_id.has(sprite) and not by_id[sprite].get("still", true), sprite + " walks about")
	var kinds: Array = d.props.map(func(p): return p.kind)
	eq(kinds.count("office"), 1, "one tile roof")
	ok(kinds.count("choga") + kinds.count("pit_house") >= 4, "mostly thatch and pit houses")
	for kind in ["mud_wall", "fence", "gate", "earth_wall", "well", "shop_front", "jars_row", "cloth", "banner"]:
		ok(kind in kinds or kind + "_y" in kinds, kind)
	var gate: Dictionary = d.props.filter(func(p): return p.kind == "gate")[0]
	ok(d.exits.any(func(e): return e.to == "world" and _cell(e.cell) == _cell(gate.cell) + Vector2i(0, 1)),
			"the way out is in front of the gate")

func test_merchant_avoids_anachronism():
	for a in _scene("hanseong_town").actors + _scene("hanseong_shop").actors:
		for line in a.get("lines", []):
			ok(not ("사신" in line or "동진" in line), line)

func _town_view(id: String) -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.no_scene_change = true
	v.rng_seed = 1
	Engine.get_main_loop().root.add_child(v)
	v.load_scene(id)
	return v

func test_town_ways_out():
	for case in [[Vector2i(18, 16), "hanseong_shop"], [Vector2i(13, 1), "world"]]:
		Game.state.flags = ["hanseong_refugees"] as Array[String]
		var v := _town_view("hanseong_town")
		v.click_cell(case[0])
		var frames := 0
		while v.last_goto == "" and frames < 400:
			await Engine.get_main_loop().physics_frame
			frames += 1
		eq(v.last_goto, case[1])
		v.queue_free()

func test_shop_merchant_sells():
	var v := _town_view("hanseong_shop")
	v.click_cell(v.actor("merchant").cell)
	var frames := 0
	while not v.shop.item_list_open() and frames < 400:
		v.dialog.next()
		await Engine.get_main_loop().physics_frame
		frames += 1
	ok(v.shop.item_list_open(), "the goods are up")
	ok(v.busy())
	v.queue_free()

# A building's door in town and the way out of its room point the same way.
func test_door_and_exit_face_alike():
	var doors := 0
	for id in SCENES:
		var d := _scene(id)
		for way in d.get("doors", []) + d.get("exits", []):
			ok(way.get("facing", "") in FACINGS, "%s way %s has a facing" % [id, way.cell])
		for door in d.get("doors", []):
			var back: Array = _scene(door.to).exits.filter(func(x): return x.to == id)
			ok(not back.is_empty(), "%s no way back" % door.to)
			for out in back:
				eq(out.get("facing"), door.get("facing"), "%s and %s" % [id, door.to])
				doors += 1
	ok(doors > 0)

func test_chapter_three_name():
	for id in SCENES:
		eq(_scene(id).chapter, "제3장 붉은 깃발을 꺾어라", id)
	eq(Game.state.chapter, "제3장 붉은 깃발을 꺾어라")

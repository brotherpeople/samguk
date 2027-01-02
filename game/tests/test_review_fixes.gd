extends "res://tests/t.gd"

# The last review of package D.

func _mark_rect(box: Rect2) -> Rect2:
	return Rect2(box.end - Hud.MARK_INSET, Vector2(8, 8))  # what draw_end_mark paints

# The centred line of a window, as _draw_message and the defeat window place it.
func _line_rect(box: Rect2, line: String, y: float) -> Rect2:
	var size := Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE)
	return Rect2(Vector2(floorf(box.get_center().x - size.x / 2), box.position.y + y), size)

func test_end_mark_stands_clear_of_the_words():
	var battle: GDScript = load("res://view/battle_view.gd")
	for line: String in [battle.VICTORY_LINE, battle.gold_line(1000), battle.gold_line(1000000),
			"고흥의 레벨이 올랐습니다! (레벨 10)"]:
		var box := Hud.message_box(line, true)
		var gap := _mark_rect(box).position.x - _line_rect(box, line, 12).end.x
		ok(gap >= 8, "%s %f" % [line, gap])
	var defeat := _mark_rect(Fx.DEFEAT_BOX).position.x - _line_rect(Fx.DEFEAT_BOX, Fx.DEFEAT_LINE, 16).end.x
	ok(defeat >= 8, "defeat %f" % defeat)

func _motion(frame: FrameUi, i: int) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = FrameUi.button_rect(i).get_center()
	frame._unhandled_input(motion)

func test_pressing_a_word_puts_its_light_out():
	var frame := FrameUi.new()
	Engine.get_main_loop().root.add_child(frame)
	_motion(frame, 0)
	eq(frame._hover, "장수")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = FrameUi.button_rect(0).get_center()
	frame._unhandled_input(press)
	eq(frame._hover, "")
	frame.queue_free()

func test_a_dev_list_puts_the_light_out():
	for path in ["scene", "world"]:
		var v: Node2D = load("res://view/%s.tscn" % path).instantiate()
		v.no_scene_change = true
		Engine.get_main_loop().root.add_child(v)
		_motion(v._frame, 1)
		v.dev_lock(true)
		eq(v._frame._hover, "", path)
		v.free()

# Spec 3.5: the top box holds the hero's portrait, in a scene without his figure too.
func test_the_panel_always_shows_the_hero():
	Game.state.levels["geunchogo"] = 9
	for id in ["goguryeo_camp", "goguryeo_front", "chiyang_camp"]:
		var v: SceneView = load("res://view/scene.tscn").instantiate()
		v.no_scene_change = true
		Engine.get_main_loop().root.add_child(v)
		v.load_scene(id)
		eq([v._frame._info.face, v._frame._info.name, v._frame._info.level, v._frame._info.place],
				["geunchogo", "근초고왕", 9, "치양"], id)
		v.free()
	eq(FrameUi.level_text(8), "레벨 8")

# 예/아니오 keep the old border (spec 3.1): both windows draw their buttons with the same helper.
func test_yes_and_no_are_drawn_as_in_battle():
	ok(FileAccess.get_file_as_string("res://view/ask_box.gd").contains("Hud.draw_box(self, rect, Hud.B)"))
	ok(FileAccess.get_file_as_string("res://view/hud.gd").contains("draw_box(self, rect, B)"))

# The officer window indexes officers.json by id, so whoever can join must be in it.
func test_every_officer_is_in_the_officers_file():
	var ids: Array = Game.items.start.officers.duplicate()
	for file in DirAccess.get_files_at("res://data/maps"):
		if file.ends_with(".json"):
			for unit: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/" + file)).units:
				if unit.get("officer", "") != "":
					ids.append(unit.officer)
	for file in DirAccess.get_files_at("res://data/scenes"):
		var scene := SceneView.read_scene(file.get_basename())
		for actor: Dictionary in scene.get("actors", []):
			if actor.get("role", "") == "join":
				ids.append(actor.officer)
	for id: String in ids:
		ok(Game.officers.has(id), id)
		ok(Game.officers.get(id, {}).has_all(["name", "face", "cls", "might", "lead", "int", "troops", "nation"]), id)
	# Only the "join" role adds an officer; a scene command that does has to be covered here.
	for file in DirAccess.get_files_at("res://data/scenes"):
		var text := FileAccess.get_file_as_string("res://data/scenes/" + file)
		for command in ["join", "add_officer", "recruit"]:
			ok(not text.contains('"cmd": "%s"' % command), "%s %s" % [file, command])

func test_carrier_without_an_entry_shows_the_id():
	Game.state.bag["nobody"] = [] as Array[String]
	var view := ItemsView.new()
	eq(view._carrier(Game.state, "nobody"), "nobody 0/%d" % GameState.BAG_SIZE)
	view.free()

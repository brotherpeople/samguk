extends "res://tests/t.gd"

const CHIYANG := "res://data/maps/chiyang"

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func _view() -> Node:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	return v

func _battle() -> BattleState:
	return BattleState.load_battle(FileAccess.get_file_as_string(CHIYANG + ".txt"),
		FileAccess.get_file_as_string(CHIYANG + ".json"), RulesData.load_default(), 5)

func test_battle_restores_from_save_dict():
	var g := _game()
	var s := _battle()
	s.units[2].troops = 77; s.turn = 4; s.units[1].acted = true
	g.battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v := await _view()
	eq(v.battle.turn, 4); eq(v.battle.units[2].troops, 77)
	eq(Conditions.turn_limit(v.battle.lose), 20, "the saved conditions")
	eq(g.battle_dict, {}, "used once")
	eq(v.sprites[v.battle.units[1]].texture, UnitSprite.SHEET_DIM, "a unit that had acted is dim")
	v.queue_free()

func test_read_slot_takes_an_old_battle():
	var g := _game()
	var s := _battle()
	s.turn = 4
	var d: Dictionary = load("res://tests/test_battle_save.gd").old_save(s)
	g.save(2, {"map": "chiyang", "win": "chiyang_after", "state": d})
	ok(g.read_slot(2))
	var v := await _view()
	eq(v.battle.turn, 4)
	eq(Conditions.turn_limit(v.battle.lose), 20)
	v.queue_free()

func test_battle_uses_the_officers_levels():
	_game().state.levels.geunchogo = 10
	var v := await _view()
	var king: Unit = v.battle.units[0]
	eq([king.id, king.level, king.max_troops, king.troops], ["geunchogo", 10, 640, 640])
	v.queue_free()

func test_restored_battle_ignores_officer_levels():
	var g := _game()
	var s := _battle()
	s.units[0].troops = 300
	g.battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	g.state.levels.geunchogo = 10
	var v := await _view()
	var king: Unit = v.battle.units[0]
	eq([king.id, king.level, king.troops, king.max_troops], ["geunchogo", 8, 300, 600])
	v.queue_free()

func test_saved_conditions_outlast_the_map():
	var s := _battle()
	s.lose = {"type": "turn_over", "turn": 33}
	s.victory_text = "바뀐 조건"
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v := await _view()
	eq(Conditions.turn_limit(v.battle.lose), 33)
	eq(v.battle.victory_text, "바뀐 조건")
	v.queue_free()

func test_unknown_unit_id_is_rejected():
	var g := _game()
	var d := _battle().to_dict()
	d.units[0].id = "nobody"
	g.new_game_state_only()
	g.save(2, {"map": "chiyang", "win": "chiyang_after", "state": d})
	g.state.gold = 9
	ok(not g.read_slot(2), "unknown id")
	eq(g.state.gold, 9, "nothing changes"); eq(g.battle_dict, {})
	g.battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": d}
	var v := await _view()
	eq(v.battle.units[0].id, "geunchogo", "a fresh battle instead")
	v.queue_free()

func test_chiyang_names_faces_and_conditions():
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))
	var names := {}
	var faces := {}
	for u in d.units:
		names[u.id] = u.name
		faces[u.id] = u.get("face", "")
		if u.side == 1 and u.id != "goguryeo_leader":
			eq(faces[u.id], "goguryeo_soldier", u.id)
	eq(names.goguryeo_leader, "고국원왕"); eq(names.baekje_scholar, "고흥")
	eq([faces.geunchogo, faces.geungusu, faces.makgohae, faces.baekje_scholar, faces.goguryeo_leader],
		["geunchogo", "geungusu", "makgohae", "goheung", "gogugwon"])
	eq(d.victory, "고구려 왕 고국원왕을 물리치거나 적을 모두 무찌른다")
	eq(d.defeat, "근초고왕이 물러나거나 20턴이 지난다")

func test_goal_cells_are_marked():
	var v := await _view()
	eq(v.map_view.goals, [])
	v.battle.win = {"type": "reach", "units": ["geunchogo"], "cells": [[3, 2], [4, 2]]}
	v._sync()
	eq(v.map_view.goals, [Vector2i(3, 2), Vector2i(4, 2)])
	v.queue_free()

func test_defeat_restarts_same_battle_and_keeps_items():
	var g := _game()
	g.new_game_state_only(); g.state.gold = 123
	var v := await _view()
	v.battle.result = -1
	v.after_result()
	eq(v.last_action, "restart"); eq(g.state.gold, 123)
	v.battle.result = 1
	v.after_result()
	eq(v.last_action, "goto goguryeo_retreat")
	ok(v.fx.result_clicked.is_connected(v.after_result), "the result screen's click")
	v.queue_free()

func test_menu_locks_map_input():
	var v := await _view()
	v.state = v.State.MENU
	ok(not v.cursor.active, "cursor locked while the menu is open")
	v.queue_free()

func test_func_menu_opens_once_from_idle_and_closes_to_idle():
	var v := await _view()
	v._on_func_pressed()
	eq(v.func_menu.list.lines.size(), 0, "not while fading in")
	v.state = v.State.IDLE
	v.hud.func_pressed.emit()
	eq(v.state, v.State.MENU); ok(not v.cursor.active)
	eq(v.func_menu.battle_save, {"map": "chiyang", "win": "goguryeo_retreat", "state": v.battle.to_dict()})
	var lines: Array = v.func_menu.list.lines.duplicate()
	v.func_menu.list.click_line(2)  # speed: the list under the menu
	v._on_func_pressed()
	ok(v.func_menu.list.lines != lines, "the menu is not opened again over itself")
	v._on_end_turn_pressed()
	eq(v.battle.phase, 0); eq(v.state, v.State.MENU)
	v.func_menu.list.right_click()  # back to the menu
	v.func_menu.list.right_click()
	eq(v.state, v.State.IDLE); ok(v.cursor.active)
	v.queue_free()

func test_conditions_wait_for_a_click():
	var v := await _view()
	var closed := []
	v.start_conditions().connect(func(): closed.append(true))
	eq(v.state, v.State.NOTICE); ok(not v.cursor.active)
	eq(v.hud.conditions, ["고구려 왕 고국원왕을 물리치거나 적을 모두 무찌른다", "근초고왕이 물러나거나 20턴이 지난다"] as Array[String])
	v.notice._close()
	eq(closed, [true]); eq(v.hud.conditions.size(), 0)
	v.queue_free()

func test_portrait_faces():
	var v := await _view()
	eq(v.hud.faces.get("baekje_scholar"), "goheung")
	eq(v.hud.faces.get("goguryeo_foot"), "goguryeo_soldier")
	ok(not v.hud.faces.has("baekje_foot_1"), "no face, empty box")
	v.queue_free()

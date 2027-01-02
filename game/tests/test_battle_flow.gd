extends "res://tests/t.gd"

const CHIYANG := "res://data/maps/chiyang"

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func _view() -> Node:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	v.begin(_recommended())
	Engine.get_main_loop().root.add_child(v)
	return v

# A new battle waits on the sortie screen unless it is told who goes.
func _recommended() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json")).sortie.recommended)
	return ids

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

# A unit nobody knows is from an older battle: the save is kept, the battle starts over.
func test_unknown_unit_id_starts_the_battle_over():
	var g := _game()
	var d := _battle().to_dict()
	d.units[0].id = "nobody"
	g.save(2, {"map": "chiyang", "win": "chiyang_after", "state": d})
	ok(g.read_slot(2), "unknown id")
	eq(g.battle_dict, {"map": "chiyang", "win": "chiyang_after", "sortie": true})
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
			eq(faces[u.id], "goguryeo_" + u.cls, u.id)
	eq([names.goguryeo_leader, faces.goguryeo_leader], ["고국원왕", "gogugwon"])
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
	eq(v.hud.faces.get("goheung"), "goheung")
	eq(v.hud.faces.get("goguryeo_foot"), "goguryeo_foot")
	v.queue_free()

# The window being spoken in.
func _live(v: Node) -> DialogBox.Box:
	for slot in 2:
		var box: DialogBox.Box = v.dialog.box(slot)
		if box.visible and box.modulate == Color.WHITE:
			return box
	return null

# Passes lines until the one of `speaker` is up.
func _pass_to(v: Node, speaker: String) -> void:
	await until(func(): return v.dialog.waiting(), 600, "the talk to start")
	while _live(v).speaker != speaker:
		v.dialog.next()
		if not await until(func(): return v.dialog.waiting(), 600, "a line of " + speaker):
			return

func test_start_talk_then_conditions_then_turn():
	var v := await _view()
	await until(func(): return v.dialog.waiting(), 600, "the first line")
	eq(v.state, v.State.TALK); ok(not v.cursor.active)
	eq(_live(v).speaker, "근구수")
	var said := []
	while v.dialog.waiting():
		said.append(_live(v).speaker)
		v.dialog.next()  # the rest of the page
		v.dialog.next()
		await until(func(): return v.dialog.waiting() or not v.hud.conditions.is_empty(), 600, "what follows")
	eq(said, ["근구수", "막고해", "고흥", "고국원왕", "근초고왕"])
	ok(not v.hud.conditions.is_empty() and not v.dialog.visible, "the conditions, the talk gone")
	v.notice._close()
	await until(func(): return v.hud._message == "아군 차례 1턴", 60, "the turn notice")
	await until(func(): return v.state == v.State.IDLE, 120, "the player's turn")
	ok(v.cursor.active)
	v.queue_free()

func test_decision_key_passes_battle_talk():
	var v := await _view()
	await until(func(): return v.dialog.waiting(), 600, "the first line")
	var key := InputEventAction.new()
	key.action = "ui_accept"
	key.pressed = true
	v._unhandled_input(key)
	ok(v.dialog.finished_page(), "the rest of the page")
	v._unhandled_input(key)
	await until(func(): return v.dialog.waiting(), 600, "the second line")
	eq(_live(v).speaker, "막고해")
	v.queue_free()

func test_restored_battle_skips_talk():
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": _battle().to_dict()}
	var v := await _view()
	for i in 90:
		ok(not v.dialog.waiting() and v.hud.conditions.is_empty(), "frame %d" % i)
		await Engine.get_main_loop().physics_frame
	v.queue_free()

func test_talk_camera_centres_the_speaker():
	var v := await _view()
	await _pass_to(v, "고국원왕")
	eq(v.map_view.scroll, v.map_view.center_on(Vector2i(20, 4)))
	ok(_live(v).tail_x != -1, "a tail toward the king")
	for slot in 2:  # a tail left up follows its speaker, or goes with them out of sight
		var box: DialogBox.Box = v.dialog.box(slot)
		if box != _live(v) and box.visible:
			eq(box.tail_x, -1, "고흥 is off the screen now")
	v.queue_free()

func test_voice_off_the_map_keeps_the_camera():
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": _battle().to_dict()}
	var v := await _view()
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	var scroll: Vector2i = v.map_view.scroll
	var cases := [
		[{"cmd": "say", "who": "goguryeo_ambush_1", "text": "…"}, "goguryeo_cavalry", "고구려 매복 기병"],
		[{"cmd": "say", "who": "herald", "face": "goheung", "name": "전령", "text": "…"}, "goheung", "전령"]]
	for case: Array in cases:
		v.fx.talk([case[0]])
		await until(func(): return v.dialog.waiting(), 60, "the voice")
		eq(v.state, v.State.TALK)
		var box := _live(v)
		eq([box, box.face, box.speaker, box.tail_x], [v.dialog.box(TalkSlots.BOTTOM), case[1], case[2], -1])
		eq(v.map_view.scroll, scroll)
		v.dialog.next()
		v.dialog.next()
		await until(func(): return v.state == v.State.IDLE, 60, "back from the talk")
		ok(not v.dialog.visible and v.cursor.active)
	v.queue_free()

func test_narration_over_the_map_forgets_the_speakers():
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": _battle().to_dict()}
	var v := await _view()
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	v.fx.talk([{"cmd": "say", "who": "geunchogo", "text": "…"},
		{"cmd": "narrate", "over": true, "text": "날이 저문다."},
		{"cmd": "say", "who": "herald", "name": "전령", "text": "…"}])
	var top: DialogBox.Box = v.dialog.box(TalkSlots.TOP)
	var bottom: DialogBox.Box = v.dialog.box(TalkSlots.BOTTOM)
	await until(func(): return v.dialog.waiting(), 60, "the king")
	ok(top.visible, "the king speaks from the top")
	v.dialog.next()
	v.dialog.next()
	await until(func(): return v.dialog.waiting(), 60, "the narration")
	ok(bottom.plain and bottom.visible and not top.visible, "told alone at the bottom")
	v.dialog.next()
	eq(bottom.words, "날이 저문다.")
	top.tail_x = 99  # a speaker still remembered would be aimed at again
	v.dialog.next()
	await until(func(): return v.dialog.waiting(), 60, "the herald")
	eq([top.tail_x, bottom.speaker, bottom.plain], [99, "전령", false])
	v.queue_free()

func test_an_event_on_a_move_marks_the_goal_cells():
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": _battle().to_dict()}
	var v := await _view()
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	v.battle.events = [{"id": "flee", "when": {"type": "count", "side": 1, "at_least": 1},
		"win": {"type": "reach", "units": ["geunchogo"], "cells": [[3, 2], [4, 2]]},
		"victory": "근초고왕이 성채에 이른다"}]
	var king: Unit = v.battle.units[0]
	v._on_accept(king.cell)  # select, then stay where it stands
	await until(func(): return v.state == v.State.SELECTED, 300, "selected")
	v._on_accept(king.cell)
	await until(func(): return not v.hud.conditions.is_empty(), 300, "the changed conditions")
	eq(v.hud.conditions[0], "근초고왕이 성채에 이른다")
	v.notice._close()
	await until(func(): return v.state == v.State.MOVED, 60, "the action menu")
	eq(v.map_view.goals, [Vector2i(3, 2), Vector2i(4, 2)], "marked while the menu is up")
	v.hud._menu.chosen.emit("대기")
	eq(v.state, v.State.IDLE)
	v.queue_free()

func test_retreat_lines_come_from_the_map():
	var v := await _view()
	eq(v.fx.retreat_lines.keys(), Game.officers.keys() + ["goguryeo_leader"])
	eq(v.fx.retreat_lines.get("goguryeo_leader"), "이런…. 퇴각해야겠다.")
	v.queue_free()

# A view whose notices are kept in `seen` as they close; connected before the screen clears them.
func _recorded(seen: Array) -> Node:
	await Engine.get_main_loop().physics_frame
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	v.notice.closed.connect(func(): seen.append(v.hud._message))
	v.begin(_recommended())
	Engine.get_main_loop().root.add_child(v)
	return v

# Passes the opening talk and the conditions.
func _to_idle(v: Node) -> void:
	await until(func():
		if v.dialog.waiting():
			v.dialog.next()
		elif v.notice._open:
			v.notice._close()
		return v.state == v.State.IDLE, 900, "the player's turn")

func _named_unit(v: Node, id: String) -> Unit:
	for u: Unit in v.battle.units:
		if u.id == id:
			return u
	return null

# What a clicked attack does; call without await and drive the windows it opens.
func _strike(v: Node, att: Unit, def: Unit) -> void:
	v._begin_animation()
	v.battle.attack(att, def)
	await v._play_new()
	v.cursor.active = true
	v._after_action()

# Says the one line that is up and passes it.
func _hear(v: Node, speaker: String, words: String) -> void:
	if not await until(func(): return v.dialog.waiting(), 600, "the line of " + speaker):
		return
	v.dialog.next()
	eq([_live(v).speaker, _live(v).words.replace("\n", " ")], [speaker, words])
	v.dialog.next()

# Closes every window until the victory has moved on.
func _to_the_end(v: Node) -> void:
	await until(func():
		if v.notice._open:
			v.notice._close()
		return v.last_action != "", 900, "the next scene")

func test_victory_flow():
	var g := _game()
	var seen := []
	var v := await _recorded(seen)
	await _to_idle(v)
	seen.clear()
	var king := _named_unit(v, "goguryeo_leader")
	var prince := _named_unit(v, "geungusu")
	king.troops = 1
	prince.cell = king.cell + Vector2i.LEFT
	g.state.flags.append("chiyang_flag_fell")
	var gold: int = g.state.gold
	_strike(v, prince, king)
	await _hear(v, "고국원왕", "이런…. 퇴각해야겠다.")
	await _to_the_end(v)
	eq(seen, ["고국원왕이 퇴각하였습니다", "승리하였습니다!", "금 200G를 얻었습니다"])
	eq(g.state.gold, gold + 200)
	ok("chiyang_flag_fell" not in g.state.flags, "the flag stood")
	eq(g.state.exp.geungusu, 30)
	eq(v.last_action, "goto goguryeo_retreat")
	eq(v.fx.level, 3, "dark")
	v.queue_free()

func test_victory_with_the_flag_down():
	var v := await _view()
	await _to_idle(v)
	v.battle.flag_fallen[1] = true
	v.battle.result = 1
	v._show_result()
	await _to_the_end(v)
	ok("chiyang_flag_fell" in _game().state.flags)
	v.queue_free()

func test_gold_given_once():
	var g := _game()
	var v := await _view()
	await _to_idle(v)
	var king := _named_unit(v, "goguryeo_leader")
	var prince := _named_unit(v, "geungusu")
	king.troops = 1
	prince.cell = king.cell + Vector2i.LEFT
	var gold: int = g.state.gold
	_strike(v, prince, king)
	await until(func():
		v.dialog.next()
		v.notice._close()
		return v.last_action != "", 900, "the next scene")
	eq(g.state.gold, gold + 200)
	eq(v.fx._result.result, 0, "no result window to click again")
	v.queue_free()

func test_reach_win_skips_the_menu():
	var g := _game()
	var seen := []
	var v := await _recorded(seen)
	await _to_idle(v)
	seen.clear()
	var king := _named_unit(v, "geunchogo")
	var goal := king.cell + Vector2i.UP
	v.battle.win = {"type": "reach", "units": ["geunchogo"], "cells": [[goal.x, goal.y]]}
	king.exp = 60
	v._on_accept(king.cell)
	await until(func(): return v.state == v.State.SELECTED, 300, "selected")
	v._on_accept(goal)
	var states := []
	await until(func():
		states.append(v.state)
		if v.notice._open:
			v.notice._close()
		return v.last_action != "", 900, "the next scene")
	ok(v.State.MOVED not in states, "no action menu")
	eq(seen, ["승리하였습니다!", "금 200G를 얻었습니다", "근초고왕의 레벨이 올랐습니다"])
	eq([g.state.levels.geunchogo, g.state.exp.geunchogo], [9, 10])
	eq(v.fx._troops[king], king.troops, "the panel shows the new troops")
	v.queue_free()

func test_defeat_flow():
	var g := _game()
	var seen := []
	var v := await _recorded(seen)
	await _to_idle(v)
	seen.clear()
	var king := _named_unit(v, "geunchogo")
	var foe := _named_unit(v, "goguryeo_foot")
	king.troops = 1
	king.exp = 60
	g.state.exp = {"geunchogo": 30}
	foe.cell = king.cell + Vector2i.UP
	var gold: int = g.state.gold
	var levels: Dictionary = g.state.levels.duplicate()
	var exp: Dictionary = g.state.exp.duplicate()
	_strike(v, foe, king)
	await _hear(v, "근초고왕", "내가 여기서 물러나다니…. 백성들 볼 낯이 없구나.")
	await until(func(): return v.fx._result.result == -1, 600, "the defeat window")
	eq(seen, ["근초고왕이 퇴각하였습니다"])
	eq(v.fx.level, 3)
	eq(v.state, v.State.RESULT)
	v.fx.result_clicked.emit()
	eq(v.last_action, "restart")
	eq([g.state.gold, g.state.levels], [gold, levels])
	eq(g.state.exp, exp)
	v.queue_free()

func test_turn_over_talk():
	var v := await _view()
	await _to_idle(v)
	v.battle.turn = 20
	v.battle.phase = 1
	v._end_turn()
	await until(func(): return v.dialog.waiting(), 600, "the king")
	eq(v.fx.level, 0, "before the dark")
	await _hear(v, "근초고왕", "날이 저문다…. 이대로는 치양을 되찾을 수 없구나.")
	await until(func(): return v.fx._result.result == -1, 600, "the defeat window")
	v.queue_free()

# A battle on the player's first turn without the opening talk, with only the king and one foot
# enemy left beside the enemy leader.
func _quiet() -> Node:
	var s := _battle()
	for u in s.units:
		if u.id not in ["geunchogo", "geungusu", "goguryeo_leader", "goguryeo_foot"]:
			u.troops = 0
	_game().battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v := await _view()
	await until(func(): return v.state == v.State.IDLE, 600, "the player's turn")
	return v

func _click(v: Node, at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.pressed = true
	v.hud._input(event)

func _end_turn_key(v: Node) -> void:
	var key := InputEventAction.new()
	key.action = "end_turn"
	key.pressed = true
	v._unhandled_input(key)

func _asking(v: Node, how: String) -> void:
	eq([v.hud.confirm_open, v.state, v.battle.phase, v.cursor.active],
			[true, v.State.NOTICE, 0, false], how)

func _next_turn(v: Node) -> void:
	await until(func(): return v.state == v.State.IDLE and v.battle.turn > 1, 900, "the next turn")
	eq([v.battle.turn, v.battle.phase], [2, 0])

func test_end_turn_asks_first():
	var v := await _quiet()
	v.hud.end_turn_pressed.emit()
	_asking(v, "the button")
	_click(v, Hud.CONFIRM_NO.get_center())
	_end_turn_key(v)
	_asking(v, "the key")
	_click(v, Hud.CONFIRM_NO.get_center())
	_named_unit(v, "geungusu").acted = true
	var king := _named_unit(v, "geunchogo")
	v.battle.finish(king)
	v._after_action()
	_asking(v, "all have acted")
	v.queue_free()

func test_no_and_yes():
	var v := await _quiet()
	v.hud.end_turn_pressed.emit()
	_click(v, Hud.CONFIRM_NO.get_center())
	eq([v.hud.confirm_open, v.state, v.battle.phase, v.cursor.active], [false, v.State.IDLE, 0, true])
	v.hud.end_turn_pressed.emit()
	_click(v, Hud.CONFIRM_YES.get_center(), MOUSE_BUTTON_RIGHT)
	eq([v.hud.confirm_open, v.state, v.battle.phase], [false, v.State.IDLE, 0], "right click")
	v.hud.end_turn_pressed.emit()
	_click(v, Hud.CONFIRM_BOX.position)
	_asking(v, "a click beside the buttons")
	_click(v, Hud.CONFIRM_YES.get_center())
	ok(not v.hud.confirm_open)
	await _next_turn(v)
	v.queue_free()

func test_end_turn_twice_opens_one_window():
	var v := await _quiet()
	var closed := []
	v.hud.confirm_closed.connect(func(yes: bool): closed.append(yes))
	v.hud.end_turn_pressed.emit()
	v.hud.end_turn_pressed.emit()
	v.hud.end_turn_pressed.emit()
	_end_turn_key(v)
	var key := InputEventAction.new()
	key.action = "ui_accept"
	key.pressed = true
	v.hud._input(key)
	eq(closed, [true])
	await _next_turn(v)
	v.queue_free()

func test_click_on_unit_keeps_scroll():
	var v := await _quiet()
	var king := _named_unit(v, "geunchogo")
	var foe := _named_unit(v, "goguryeo_foot")
	foe.cell = king.cell + Vector2i(0, -2)
	eq(v.battle.unit_at(foe.cell), foe, "a free cell for it")
	v.map_view.scroll_by(Vector2i(1, 2) - v.map_view.scroll)
	var scroll: Vector2i = v.map_view.scroll
	ok(scroll != v.map_view.center_on(king.cell), "not centred to start with")
	v._on_accept(king.cell)
	await until(func(): return v.state == v.State.SELECTED, 300, "selected")
	eq(v.map_view.scroll, scroll, "a unit of one's own")
	v._on_cancel()
	ok(scroll != v.map_view.center_on(foe.cell), "not centred to start with")
	v._on_accept(foe.cell)
	await until(func(): return v.notice._open, 300, "the enemy's range")
	eq(v.map_view.scroll, scroll, "an enemy")
	v.queue_free()

func test_player_view_comes_back():
	var v := await _quiet()
	v.cursor.jump(Vector2i(5, 5))
	v.map_view.scroll_by(Vector2i(3, 2) - v.map_view.scroll)
	v.hud.end_turn_pressed.emit()
	_click(v, Hud.CONFIRM_YES.get_center())
	var moved := [false]
	await until(func():
		moved[0] = moved[0] or v.map_view.scroll != Vector2i(3, 2)
		return v.hud._message == "아군 차례 2턴", 900, "the player's turn notice")
	ok(moved[0], "the enemy phase moved the camera")
	eq([v.map_view.scroll, v.cursor.cell, v.hud._scroll], [Vector2i(3, 2), Vector2i(5, 5), Vector2i(3, 2)])
	v.queue_free()

func _panel_click(v: Node, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = true
	v.hud._unhandled_input(event)

# Clicks the unit's row on its side's tab.
func _list_click(v: Node, u: Unit) -> void:
	_panel_click(v, Hud.TAB_RECTS[u.side + 1].get_center())
	_panel_click(v, Hud.row_rect(v.hud.list_rows(u.side).find(u)).get_center())

func test_list_rows_skip_hidden_keep_down():
	var v := await _quiet()
	eq(v.hud.list_rows(1).size(), 9, "no ambush yet")
	_named_unit(v, "goguryeo_tiger").troops = 0
	eq(v.hud.list_rows(1).size(), 9, "a unit that is down stays")
	for id in ["goguryeo_ambush_1", "goguryeo_ambush_2"]:
		var u := _named_unit(v, id)
		u.hidden = false
		v.hud.unshown.erase(u)  # as the ambush effect does
	eq(v.hud.list_rows(1).size(), 11)
	v.queue_free()

func test_talk_hides_the_cursor():
	var v := await _quiet()
	ok(v.cursor.visible)
	v.fx.talk([{"cmd": "say", "who": "geunchogo", "text": "가자."}])
	ok(not v.cursor.visible, "no map cursor over the talk")
	await _hear(v, "근초고왕", "가자.")
	await until(func(): return v.state == v.State.IDLE, 60, "the talk over")
	ok(v.cursor.visible)
	v.queue_free()

func test_attack_targeting_opens_the_unit_tab():
	var v := await _quiet()
	var king := _named_unit(v, "geunchogo")
	var foe := _named_unit(v, "goguryeo_foot")
	foe.cell = king.cell + Vector2i(1, 0)
	v.selected = king
	v.hud.tab = 2
	v.cursor.jump(foe.cell)
	eq(v.hud.tab, 2, "a hover leaves the tab")
	v._open_menu()
	v.hud._menu.chosen.emit("공격")
	eq([v.state, v.hud.tab, v.hud.box_lines()[0]], [v.State.TARGET, 0, "공격 예상"])
	v.queue_free()

func test_end_mark_only_on_windows_that_wait():
	var v := await _quiet()
	v.fx.notice("알림", 60)
	ok(not v.hud.waiting_window(), "closes by itself")
	v.notice._close()
	ok(not v.hud.waiting_window())
	v.battle.result = 1
	v._show_result()
	await until(func(): return v.notice._open, 300, "the victory window")
	eq([v.hud._message, v.hud.waiting_window()], [v.VICTORY_LINE, true])
	await _to_the_end(v)
	v.queue_free()

func test_tabs_switch():
	var v := await _quiet()
	eq(v.hud.tab, 0)
	_panel_click(v, Hud.TAB_RECTS[1].get_center())
	eq(v.hud.tab, 1)
	v.queue_free()

func test_list_click_selects():
	var v := await _quiet()
	var prince := _named_unit(v, "geungusu")
	var away := func():
		v.map_view.scroll_by(v.map_view.map_size - v.map_view.scroll)
		ok(v.map_view.scroll != v.map_view.center_on(prince.cell), "not centred to start with")
	away.call()
	_list_click(v, prince)
	eq([v.state, v.cursor.active], [v.State.ANIM, false], "locked while the camera glides")
	await until(func(): return v.state == v.State.SELECTED, 300, "selected")
	eq([v.selected, v.cursor.cell, v.map_view.scroll],
			[prince, prince.cell, v.map_view.center_on(prince.cell)])
	var king := _named_unit(v, "geunchogo")
	_list_click(v, king)  # another row while one unit is picked
	await until(func(): return v.state == v.State.SELECTED, 300, "picked from SELECTED")
	eq([v.selected, v.cursor.cell, v.map_view.scroll], [king, king.cell, v.map_view.center_on(king.cell)])
	v._on_cancel()
	prince.acted = true
	away.call()
	_list_click(v, prince)
	await until(func(): return v.state == v.State.IDLE, 300, "an ally that has acted")
	eq([v.map_view.scroll, v.cursor.cell], [v.map_view.center_on(prince.cell), prince.cell])
	var foe := _named_unit(v, "goguryeo_foot")
	_list_click(v, foe)
	await until(func(): return v.notice._open, 300, "the enemy's range")
	eq(v.hud._message, v.NOT_MOVABLE)
	v.notice._close()
	eq(v.state, v.State.IDLE)
	var scroll: Vector2i = v.map_view.scroll
	var down: Unit = v.hud.list_rows(0)[2]
	ok(not down.alive(), "a unit that is down")
	_list_click(v, down)
	eq([v.state, v.map_view.scroll], [v.State.IDLE, scroll], "a down unit")
	for locked in [v.State.ENEMY_PHASE, v.State.NOTICE, v.State.TALK, v.State.RESULT]:
		v.state = locked
		_list_click(v, foe)
		eq([v.state, v.map_view.scroll], [locked, scroll], "locked")
	v.queue_free()

func test_thought_or_preview():
	var v := await _quiet()
	var king := _named_unit(v, "geunchogo")
	v.cursor.jump(king.cell)
	eq(v.hud.box_lines(), ["내가 물러나면 이", "싸움은 끝이다."] as Array[String])
	v.cursor.jump(Vector2i(0, 0))
	eq(v.hud.box_lines(), [] as Array[String], "an empty cell")
	var foe := _named_unit(v, "goguryeo_foot")
	foe.cell = king.cell + Vector2i(1, 0)
	v.selected = king
	v.state = v.State.TARGET
	v.cursor.targets = [foe.cell] as Array[Vector2i]
	v.cursor.jump(foe.cell)
	eq(v.hud.box_lines()[0], "공격 예상")
	v.queue_free()

func test_list_hides_ambush_until_it_is_shown():
	var v := await _quiet()
	var ambushers: Array[Unit] = []
	for id in ["goguryeo_ambush_1", "goguryeo_ambush_2"]:
		var u := _named_unit(v, id)
		u.troops = u.max_troops
		u.appear_turn = v.battle.turn
		ambushers.append(u)
	var listed := func(): return ambushers.filter(func(u): return u in v.hud.list_rows(1)).size()
	v.hud.end_turn_pressed.emit()
	_click(v, Hud.CONFIRM_YES.get_center())
	await until(func(): return v.hud._message.begins_with("적군 차례"), 300, "the enemy turn notice")
	ok(not ambushers[0].hidden, "the rules have revealed them")
	eq(listed.call(), 0, "not on screen yet")
	await until(func(): return v.hud._message == "매복이다!", 600, "the ambush")
	eq(listed.call(), 2, "shown")
	await _next_turn(v)
	v.queue_free()

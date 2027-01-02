extends "res://tests/t.gd"

# 치양의 우리 편은 출진한 장수만이다.

const CHIYANG := "res://data/maps/chiyang"

func _info() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))

func _battle(roster: Array, officers := {}) -> BattleState:
	var ids: Array[String] = []
	ids.assign(roster)
	return BattleState.load_battle(FileAccess.get_file_as_string(CHIYANG + ".txt"),
			FileAccess.get_file_as_string(CHIYANG + ".json"), RulesData.load_default(), 5, officers, ids)

func _unit(b: BattleState, id: String) -> Unit:
	for u in b.units:
		if u.id == id:
			return u
	return null

func _game() -> Node:
	return Engine.get_main_loop().root.get_node("Game")

func test_player_units_are_only_officers():
	var b := _battle(["geunchogo", "geungusu", "makgohae", "goheung"])
	ok(b.units.filter(func(u): return u.side == 0).all(func(u): return u.officer != ""))
	eq(b.units.filter(func(u): return u.side == 0).size(), 4)
	ok(_info().units.all(func(e): return int(e.side) == 1), "only enemies in the data")

func test_sortie_data():
	var sortie: Dictionary = _info().get("sortie", {})
	eq(int(sortie.get("max", 0)), 8)
	eq(sortie.get("forced"), ["geunchogo", "geungusu"])
	eq(sortie.get("recommended"),
			["geunchogo", "geungusu", "makgohae", "mongnageunja", "geochil", "goheung", "haeru", "aji"])
	var map := BattleMap.from_text(FileAccess.get_file_as_string(CHIYANG + ".txt"), RulesData.load_default())
	var taken: Array = _info().units.map(func(e): return Vector2i(int(e.cell[0]), int(e.cell[1])))
	eq(sortie.get("slots", []).size(), 8)
	for slot: Array in sortie.get("slots", []):
		var c := Vector2i(int(slot[0]), int(slot[1]))
		ok(c.x >= 2 and c.x <= 6 and c.y >= 3 and c.y <= 8, str(c))
		ok(c not in taken and map.move_cost("cavalry", c) > 0, "free and passable " + str(c))
		taken.append(c)

func test_roster_stands_on_the_slots_in_order():
	var info := _info()
	var b := _battle(info.sortie.recommended)
	for i in info.sortie.recommended.size():
		var u := _unit(b, info.sortie.recommended[i])
		ok(u != null, info.sortie.recommended[i])
		if u != null:
			eq(u.cell, Vector2i(int(info.sortie.slots[i][0]), int(info.sortie.slots[i][1])), u.id)

func test_no_roster_is_the_recommended_one():
	var b := _battle([])
	eq(b.units.filter(func(u): return u.side == 0).map(func(u): return u.id), _info().sortie.recommended)

func test_officer_unit_comes_from_the_officers_data():
	var b := _battle(["geunchogo", "aji", "geochil", "sao"],
			{"geunchogo": {"level": 10, "exp": 40, "equip": "hwandu"}})
	var king := _unit(b, "geunchogo")
	eq([king.officer, king.name, king.side, king.nation, king.cls, king.might, king.lead],
			["geunchogo", "근초고왕", 0, "baekje", "cavalry", 82, 92])
	eq([king.level, king.exp, king.equip, king.max_troops, king.troops, king.morale, king.facing],
			[10, 40, "hwandu", 640, 640, 70, 1])
	ok(king.is_leader)
	var aji := _unit(b, "aji")
	eq([aji.nation, aji.cls, aji.level, aji.exp, aji.troops, aji.equip, aji.is_leader],
			["mahan", "archer", 5, 0, 400, "", false])
	eq([_unit(b, "geochil").nation, _unit(b, "sao").level], ["gaya", 5])

# 빠진 장수를 가리키는 조건이 있어도 전투는 멈추지 않는다.
func test_conditions_on_an_absent_officer():
	var b := _battle(["geunchogo", "geungusu"])
	b.events = [{"id": "x", "when": {"type": "defeat", "units": ["goheung"]}}]
	b.lose = {"any": [{"type": "defeat", "units": ["goheung"]},
			{"type": "reach", "units": ["goheung"], "cells": [[0, 0]]}]}
	b.end_phase()
	b.end_phase()
	eq([b.result, b.turn, b.fired], [0, 2, [] as Array[String]])

func test_enemy_faces_are_one_per_class():
	for entry in _info().units:
		if entry.side == 1 and entry.id != "goguryeo_leader":
			eq(entry.face, "goguryeo_" + entry.cls, entry.id)

func test_every_officer_has_battle_lines():
	var lines: Dictionary = _info().get("officer_lines", {})
	eq(lines.keys(), _game().officers.keys())
	for id in lines:
		for key in ["retreat_line", "thought"]:
			ok(lines[id].get(key, "") != "", "%s %s" % [id, key])
		ok(DialogLayout._lines(lines[id].get("thought", ""), Hud.THOUGHT_WIDTH).size() <= 3, "long thought " + id)
		eq(DialogLayout.pages(lines[id].get("retreat_line", "")).size(), 1, id)

func _view(roster: Array) -> Node:
	await Engine.get_main_loop().physics_frame  # until then nodes added to the root do not get ready
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	if not roster.is_empty():
		var ids: Array[String] = []
		ids.assign(roster)
		v.begin(ids)
	Engine.get_main_loop().root.add_child(v)
	return v

func test_the_screen_takes_the_roster_it_is_given():
	var v := await _view(["geunchogo", "geungusu", "sao"])
	eq(v.battle.units.filter(func(u): return u.side == 0).map(func(u): return u.id), ["geunchogo", "geungusu", "sao"])
	eq([v.hud.faces.get("sao"), v.hud.faces.get("goguryeo_foot")], ["sao", "goguryeo_foot"])
	ok(v.hud.thoughts.has("sao") and v.fx.retreat_lines.has("sao"))
	v.queue_free()

func test_the_screen_without_a_roster_sends_the_recommended_one():
	var v := await _view([])
	eq(v.battle.units.filter(func(u): return u.side == 0).size(), 8)
	v.queue_free()

# 고흥이 빠지면 고흥의 시작 대사가 나오지 않고, 남은 대사의 순서는 그대로다
func test_talk_of_an_absent_officer_is_skipped():
	var v := await _view(["geunchogo", "geungusu", "makgohae"])
	if not await until(func(): return v.dialog.waiting(), 600, "the first line"):
		return
	var said := []
	while v.dialog.waiting():
		for slot in 2:
			var box: DialogBox.Box = v.dialog.box(slot)
			if box.visible and box.modulate == Color.WHITE:
				said.append(box.speaker)
		v.dialog.next()  # the rest of the page
		v.dialog.next()
		await until(func(): return v.dialog.waiting() or not v.hud.conditions.is_empty(), 600, "what follows")
	eq(said, ["근구수", "막고해", "고국원왕", "근초고왕"])
	v.queue_free()

func test_talk_of_only_absent_officers_is_no_talk():
	var v := await _view(["geunchogo"])
	var changes := []
	v.fx.talk_changed.connect(func(on): changes.append(on))
	await v.fx.talk([{"cmd": "say", "who": "goheung", "text": "…"}])
	eq(changes, [])
	ok(not v.dialog.visible)
	v.queue_free()

# 옛 전투 도중 저장(이름 없는 백제 부대)은 받지 않는다.
func test_old_battle_units_are_unknown():
	var json := FileAccess.get_file_as_string(CHIYANG + ".json")
	var d := _battle([]).to_dict()
	ok(BattleState.known_units(d, json))
	d.units[2].id = "baekje_foot_1"
	ok(not BattleState.known_units(d, json))

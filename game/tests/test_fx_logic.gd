extends "res://tests/t.gd"

func test_bar_steps():
	var steps := Fx.bar_steps(500, 300, 500)
	eq(steps.size(), 8)
	var last := 500
	for v in steps:
		ok(v < last, "%d -> %d" % [last, v])
		last = v
	eq(steps[-1], 300)

func test_fade_levels():
	eq(Fx.LEVELS, [1.0, 0.7, 0.4, 0.0])

func test_cursor_stepped_only_for_player_input():
	var m := MapView.new()
	var c := Cursor.new()
	c.setup(m)
	var count := [0]
	c.stepped.connect(func(): count[0] += 1)
	c.jump(Vector2i(3, 3))
	eq(count[0], 0, "scripted jump")
	c._step(Vector2i.RIGHT)
	c._hover(Vector2i(5, 5))
	c._hover(Vector2i(5, 5))
	eq(count[0], 1, "keys only, not the mouse")
	eq(c.cell, Vector2i(5, 5), "the mouse still moves the cursor")
	c.free()
	m.free()

func test_minimap_keeps_drawn_state_until_refreshed():
	var s := BattleState.load_battle("gggg\ngggg", '{"units": []}', RulesData.load_default(), 1)
	var u := Unit.new()
	u.troops = 100
	s.units.append(u)
	var hud := Hud.new()
	hud.draw_minimap(s, Vector2i.ZERO)
	u.cell = Vector2i(2, 1)
	hud.scroll_minimap(Vector2i.ZERO)
	eq(hud._dots, [[Vector2i.ZERO, 0]], "rules ran ahead")
	hud.draw_minimap(s, Vector2i.ZERO)
	eq(hud._dots, [[Vector2i(2, 1), 0]])
	hud.free()

static func _unit(cls: String, cell: Vector2i) -> Unit:
	var u := Unit.new()
	u.nation = "baekje"
	u.cls = cls
	u.cell = cell
	u.troops = 100
	u.max_troops = 100
	u.morale = 70
	return u

static func _named(unit_name: String, cls := "foot", cell := Vector2i.ZERO) -> Unit:
	var u := _unit(cls, cell)
	u.name = unit_name
	return u

func test_retreat_line_takes_the_particle_from_the_last_syllable():
	eq(Fx.notice_lines({"type": "down", "unit": _named("백제 보병")}), ["백제 보병이 퇴각하였습니다"])
	eq(Fx.notice_lines({"type": "down", "unit": _named("고구려 기마 궁수")}), ["고구려 기마 궁수가 퇴각하였습니다"])
	eq(Fx.notice_lines({"type": "down", "unit": _named("R2")}), ["R2이(가) 퇴각하였습니다"])

func test_notice_lines_of_the_other_events():
	var a := _named("근초고왕")
	var b := _named("백제 궁병")
	eq(Fx.notice_lines({"type": "ambush", "unit": a}), ["매복이다!"])
	eq(Fx.notice_lines({"type": "buff", "targets": [a, b]}),
		["근초고왕의 사기가 올라갑니다", "백제 궁병의 사기가 올라갑니다"])
	eq(Fx.notice_lines({"type": "flag", "side": 0, "units": [a, b]}),
		["깃발이 꺾였다!", "근초고왕의 사기가 꺾였다", "백제 궁병의 사기가 꺾였다"])
	for type in ["attack", "counter"]:
		eq(Fx.notice_lines({"type": type, "phalanx": 0.2}), ["방진! 피해 20% 감소"])
		eq(Fx.notice_lines({"type": type, "phalanx": 0.0}), [])
	eq(Fx.notice_lines({"type": "move", "run": false}), [])
	eq(Fx.notice_lines({"type": "event", "changed": true}), ["승리 조건이 바뀌었습니다"])
	eq(Fx.notice_lines({"type": "event", "changed": false}), [])
	eq(Fx.notice_lines({"type": "level", "unit": _named("근초고왕")}), ["근초고왕의 레벨이 올랐습니다"])

func test_notice_lines_for_run_and_heal():
	var a := _named("근구수")
	eq(Fx.notice_lines({"type": "move", "run": true}), ["치고 빠지기!"])
	eq(Fx.notice_lines({"type": "move", "run": false}), [])
	for c in [[50, 10, "병력과 사기가"], [50, 0, "병력이"], [0, 5, "사기가"]]:
		eq(Fx.notice_lines({"type": "heal", "unit": a, "amount": c[0], "morale": c[1]}),
			["근구수의 %s 회복됐습니다!" % c[2]])

func test_turn_line():
	eq(Fx.turn_line(0, 1), "아군 차례 1턴")
	eq(Fx.turn_line(1, 12), "적군 차례 12턴")

# Effects on a small map with real nodes; `seen` collects the lines of the notices as they close.
func _stage(units: Array) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop()
	var st := {"seen": [], "map_view": MapView.new(), "cursor": Cursor.new(), "hud": Hud.new(),
		"fx": Fx.new(), "notice": Notice.new(), "dialog": DialogBox.new(), "sprites": {}}
	st.battle = BattleState.load_battle("ggg\nggg\nggg", '{"units": []}', RulesData.load_default(), 1)
	st.battle.units.assign(units)
	st.cursor.setup(st.map_view)
	st.hud.setup(st.battle.rules)
	for u: Unit in st.battle.units:
		var sprite := UnitSprite.new()
		sprite.set_unit(u)
		st.map_view.layer.add_child(sprite)
		st.sprites[u] = sprite
	for key in ["map_view", "hud", "fx", "notice", "dialog"]:
		tree.root.add_child(st[key])
	await tree.physics_frame
	st.notice.closed.connect(func(): st.seen.append(st.hud._message))
	st.fx.setup(st.battle, st.map_view, st.cursor, st.hud, st.sprites, st.notice, st.dialog)
	st.fx.hold()
	return st

func _clear_stage(st: Dictionary) -> void:
	for key in ["map_view", "cursor", "hud", "fx", "notice", "dialog"]:
		st[key].queue_free()

# The scholar buffs the archer above and the foot unit below; the foot unit comes first in the
# units list, the archer last, as 근구수 and the archer do in the battle.
func test_buff_leaves_every_target_visible():
	var scholar := _named("박", "scholar", Vector2i(1, 1))
	var st: Dictionary = await _stage([_named("보", "foot", Vector2i(1, 2)), scholar,
		_named("궁", "archer", Vector2i(1, 0))])
	st.battle.scholar_buff(scholar)
	var archer: Unit = st.battle.units[2]
	var shown := {}
	var record := func(): shown[st.fx._morale[archer]] = true
	Engine.get_main_loop().physics_frame.connect(record)
	await st.fx.play(st.battle.log)
	Engine.get_main_loop().physics_frame.disconnect(record)
	ok(shown.size() > 2 and shown.has(70) and shown.has(85), "morale goes up in steps: %s" % [shown.keys()])
	for u: Unit in st.sprites:  # as battle_view._sync does the moment the effects end
		st.sprites[u].refresh()
	await st.fx.wait(20)
	for u: Unit in st.sprites:
		ok(st.sprites[u].visible, u.cls + " is visible after the buff")
	eq(st.seen, ["궁의 사기가 올라갑니다", "보의 사기가 올라갑니다"])
	eq(st.hud._message, "", "the window is gone")
	_clear_stage(st)

func test_flag_collapse_names_each_unit_and_leaves_the_screen_light():
	var flag := _named("깃", "flag", Vector2i(0, 0))
	var other := _named("궁", "archer", Vector2i(20, 12))  # off the first screen
	var hidden := _named("매", "cavalry", Vector2i(2, 0))
	hidden.hidden = true
	var st: Dictionary = await _stage([flag, other, hidden])
	st.battle._collapse(0)
	var shown := {}  # troops the bar passes through
	var record := func(): shown[st.fx._troops[other]] = true
	Engine.get_main_loop().physics_frame.connect(record)
	await st.fx.play(st.battle.log)
	Engine.get_main_loop().physics_frame.disconnect(record)
	ok(shown.size() > 2, "troops go down in steps: %s" % [shown.keys()])
	eq(st.map_view.scroll, Vector2i.ZERO, "back to the cursor")
	eq(st.seen, ["깃발이 꺾였다!", "깃의 사기가 꺾였다", "궁의 사기가 꺾였다"])
	eq(st.fx.level, 0, "no darkening")
	ok(st.sprites[other].visible and not st.sprites[hidden].visible)
	_clear_stage(st)

func test_flag_collapse_stops_once_the_battle_is_over():
	var st: Dictionary = await _stage([_named("깃", "flag")])
	st.battle._collapse(0)
	st.battle.result = -1
	await st.fx.play(st.battle.log)
	eq(st.seen, ["깃발이 꺾였다!"])
	_clear_stage(st)

func test_one_notice_for_a_batch_of_ambushers():
	var a := _named("매", "cavalry", Vector2i(0, 0))
	var b := _named("복", "cavalry", Vector2i(2, 2))
	a.hidden = true
	b.hidden = true
	var st: Dictionary = await _stage([a, b])
	a.hidden = false
	b.hidden = false
	await st.fx.play([{"type": "ambush", "unit": a, "cell": a.cell}, {"type": "ambush", "unit": b, "cell": b.cell}])
	eq(st.seen, ["매복이다!"])
	ok(st.sprites[a].visible and st.sprites[b].visible)
	_clear_stage(st)

func test_phalanx_supporters_blink():
	var foe := _named("기", "cavalry", Vector2i(0, 1))
	foe.side = 1
	foe.nation = "goguryeo"
	var st: Dictionary = await _stage([foe, _named("보", "foot", Vector2i(1, 1)),
		_named("옆", "foot", Vector2i(2, 1)), _named("뒤", "foot", Vector2i(1, 2))])
	var beside: UnitSprite = st.sprites[st.battle.units[2]]
	st.battle.attack(foe, st.battle.units[1])
	var shown := [true]  # each change of the supporter's visibility, with the line then up
	var lines := []
	var record := func():
		if beside.visible != shown[-1]:
			shown.append(beside.visible)
			lines.append(st.hud._message)
	Engine.get_main_loop().physics_frame.connect(record)
	await st.fx.play(st.battle.log)
	Engine.get_main_loop().physics_frame.disconnect(record)
	eq(st.seen, ["방진! 피해 20% 감소"])
	eq(shown, [true, false, true], "one blink")
	eq(lines, [st.seen[0], st.seen[0]], "while the line is up")
	var below: UnitSprite = st.sprites[st.battle.units[3]]
	var window := Hud.message_rect(Hud.message_box(st.seen[0]).size, st.hud._message_avoid)
	var cell := Rect2(st.map_view.cell_to_screen(Vector2i(below.position) / MapView.CELL), Vector2.ONE * MapView.CELL)
	ok(not window.intersects(cell), "the window leaves the one below uncovered")
	_clear_stage(st)

func test_run_and_heal_are_announced():
	var u := _named("기", "cavalry", Vector2i(0, 0))
	var st: Dictionary = await _stage([u])
	var at := []  # where the sprite stands as each line closes
	st.notice.closed.connect(func(): at.append(st.sprites[u].position))
	u.cell = Vector2i(1, 0)
	await st.fx.play([{"type": "move", "unit": u, "path": [u.cell] as Array[Vector2i], "to": u.cell, "run": true}])
	eq(at, [Vector2.ZERO], "before walking")
	u.morale = 80
	st.fx._morale[u] = 70
	var during := []
	st.notice.closed.connect(func(): during.append(st.fx._morale[u]))
	await st.fx.play([{"type": "heal", "unit": u, "amount": 0, "troops": 100, "morale": 10}])
	eq([during, st.seen], [[80], ["치고 빠지기!", "기의 사기가 회복됐습니다!"]])
	_clear_stage(st)

func test_level_up_is_announced():
	var st: Dictionary = await _stage([_named("근초고왕")])
	await st.fx.play([{"type": "level", "unit": st.battle.units[0]}])
	eq(st.seen, ["근초고왕의 레벨이 올랐습니다"])
	_clear_stage(st)

func test_retreat_line_before_the_blink():
	var unit := _named("근구수", "cavalry", Vector2i(1, 1))
	unit.id = "geungusu"
	var st: Dictionary = await _stage([unit])
	st.fx.retreat_lines = {"geungusu": "아직 끝나지 않았는데…. 대왕, 먼저 물러나겠습니다."}
	var done := []
	st.fx.played.connect(func(): done.append(true))
	st.fx.play([{"type": "down", "unit": unit}])
	await until(func(): return st.dialog.waiting(), 120, "the retreat line")
	ok(st.sprites[unit].visible and st.seen.is_empty(), "still there while it speaks")
	var box: DialogBox.Box = st.dialog.box(TalkSlots.TOP)
	if not box.visible:
		box = st.dialog.box(TalkSlots.BOTTOM)
	eq([box.speaker, st.dialog._pages.size()], ["근구수", 1])
	st.dialog.next()
	st.dialog.next()
	await until(func(): return not done.is_empty(), 300, "the retreat")
	ok(not st.sprites[unit].visible and not st.dialog.visible)
	eq(st.seen, ["근구수가 퇴각하였습니다"])
	_clear_stage(st)

func test_no_line_for_nameless_units():
	var unit := _named("백제 보병")
	unit.id = "baekje_foot_1"
	var st: Dictionary = await _stage([unit])
	st.fx.retreat_lines = {"geungusu": "…"}
	var spoke := []
	var done := []
	st.fx.played.connect(func(): done.append(true))
	st.fx.play([{"type": "down", "unit": unit}])
	await until(func():
		if st.dialog.waiting():
			spoke.append(true)
		return not done.is_empty(), 300, "the retreat")
	eq(spoke, [])
	eq(st.seen, ["백제 보병이 퇴각하였습니다"])
	_clear_stage(st)

func test_event_talk_notice_and_conditions():
	var st: Dictionary = await _stage([_named("근초고왕")])
	st.battle.victory_text = "성채에 이른다"
	st.battle.defeat_text = "8턴이 지난다"
	var talk := [{"cmd": "say", "who": "herald", "name": "전령", "text": "복병이다!"}]
	var done := []
	st.fx.played.connect(func(): done.append(true))
	st.fx.play([{"type": "event", "id": "x", "talk": talk, "changed": true}])
	await until(func(): return st.dialog.waiting(), 60, "the event talk")
	eq([st.seen, st.hud.conditions.size()], [[], 0], "the talk comes first")
	st.dialog.next()
	st.dialog.next()
	await until(func(): return not st.hud.conditions.is_empty(), 200, "the conditions")
	eq(st.seen, ["승리 조건이 바뀌었습니다"])
	eq(st.hud.conditions, ["성채에 이른다", "8턴이 지난다"] as Array[String])
	await st.fx.wait(Fx.MESSAGE_FRAMES * 2)
	ok(done.is_empty() and not st.hud.conditions.is_empty(), "stays until a click")
	st.notice._close()
	await until(func(): return not done.is_empty(), 60, "the end of the event")
	eq(st.hud.conditions.size(), 0)

	st.seen.clear()
	done.clear()
	st.fx.play([{"type": "event", "id": "y", "talk": talk, "changed": false}])
	await until(func(): return st.dialog.waiting(), 60, "the talk alone")
	st.dialog.next()
	st.dialog.next()
	await until(func(): return not done.is_empty(), 60, "nothing after the talk")
	eq([st.seen, st.hud.conditions.size()], [[], 0])
	_clear_stage(st)

func test_defeat_line_fits_its_window():
	var width := Hud.FONT.get_string_size(Fx.DEFEAT_LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
	ok(width <= Fx.DEFEAT_BOX.size.x - 32, "%d px" % width)

# The scroll when `att` first moves in its lunge at `def`.
func _scroll_at_the_lunge(att_side: int, type: String) -> Array:
	var att := _named("기", "cavalry", Vector2i(12, 8))
	att.side = att_side
	var def := _named("궁", "archer", Vector2i(11, 8))
	def.side = 1 - att_side
	var st: Dictionary = await _stage([att, def])
	var from: UnitSprite = st.sprites[att]
	var home := from.position
	var seen := []
	var record := func():
		if seen.is_empty() and from.position != home:
			seen.append(st.map_view.scroll)
	Engine.get_main_loop().physics_frame.connect(record)
	await st.fx.play([{"type": type, "unit": att, "target": def, "damage": 1, "troops": 99, "phalanx": 0.0}])
	Engine.get_main_loop().physics_frame.disconnect(record)
	seen.append(st.map_view.center_on(att.cell))
	_clear_stage(st)
	return seen

func test_enemy_attack_centres_the_attacker():
	var seen := await _scroll_at_the_lunge(1, "attack")
	eq(seen[0], seen[1], "centred before the strike")
	for other in [[0, "attack"], [1, "counter"]]:
		seen = await _scroll_at_the_lunge(other[0], other[1])
		ok(seen[0] != seen[1], "%s only follows" % [other])

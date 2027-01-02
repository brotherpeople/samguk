extends "res://tests/t.gd"

const MAP := "gggggggggggg\ngggggggggggg\ngggggggggggg"

var R: RulesData
var s: BattleState

func before_each():
	R = RulesData.load_default()
	s = BattleState.load_battle(MAP, '{"units": []}', R, 1)

func mk(cls: String, cell: Vector2i, equip := "", side := 0) -> Unit:
	var u := Unit.new()
	u.cls = cls; u.cell = cell; u.side = side; u.equip = equip
	u.nation = "baekje" if side == 0 else "goguryeo"
	u.might = 80; u.lead = 60; u.level = 5
	u.troops = 500; u.max_troops = 500; u.morale = 70
	s.units.append(u)
	return u

func test_attack_equipment_adds_to_damage():
	var king := mk("cavalry", Vector2i(0, 0))
	var foe := mk("foot", Vector2i(1, 0), "", 1)
	var bare := s.combat.expected(king, foe, s.units, 1)
	for id in ["hwandu", "gangcheol"]:
		king.equip = id
		var armed := s.combat.expected(king, foe, s.units, 1)
		ok(armed > bare, "%s: %d > %d" % [id, armed, bare])
		near(armed, bare * 1.05, 1.0, id)
	eq(s.combat.preview(king, foe, s.units, 1).damage, s.combat.expected(king, foe, s.units, 1))

func test_defence_equipment_cuts_damage_taken():
	var foe := mk("cavalry", Vector2i(0, 0), "", 1)
	var held := mk("foot", Vector2i(1, 0))
	var bare := s.combat.expected(foe, held, s.units, 1)
	for row: Array in [["soetugu", 0.95], ["cheolgap", 0.95], ["yongbineul", 0.92]]:
		held.equip = row[0]
		near(s.combat.expected(foe, held, s.units, 1), bare * row[1], 1.0, row[0])
		ok(s.combat.expected(foe, held, s.units, 1) < bare, row[0])
	held.equip = "hwandu"
	eq(s.combat.expected(foe, held, s.units, 1), bare, "attack equipment guards nothing")

func test_shoes_add_a_cell_of_movement():
	var u := mk("archer", Vector2i(0, 0))
	var far := Vector2i(R.classes.archer.move, 0)
	ok(s.move_range(u).has(far)); ok(not s.move_range(u).has(far + Vector2i(1, 0)))
	u.equip = "gajuksin"
	ok(s.move_range(u).has(far + Vector2i(1, 0))); ok(not s.move_range(u).has(far + Vector2i(2, 0)))

func test_bamboo_slips_widen_encouragement():
	var scholar := mk("scholar", Vector2i(2, 0), "jukgan")
	var beside := mk("foot", Vector2i(3, 0))
	var two_away := mk("foot", Vector2i(4, 0))
	var diagonal := mk("foot", Vector2i(3, 1))
	var three_away := mk("foot", Vector2i(5, 0))
	var foe := mk("foot", Vector2i(0, 0), "", 1)
	s.scholar_buff(scholar)
	for u: Unit in [beside, two_away, diagonal]:
		eq([u.buff_turn, u.morale], [2, 70 + int(R.classes.scholar.buff_morale)], str(u.cell))
	eq([three_away.buff_turn, foe.buff_turn, scholar.buff_turn], [-1, -1, -1])
	eq(s.log.filter(func(e): return e.type == "buff")[0].targets.size(), 3)

func test_without_equipment_nothing_changes():
	var scholar := mk("scholar", Vector2i(2, 0))
	var two_away := mk("cavalry", Vector2i(4, 0))
	var far := Vector2i(4 + R.classes.cavalry.move, 0)
	ok(s.move_range(two_away).has(far)); ok(not s.move_range(two_away).has(far + Vector2i(1, 0)))
	s.scholar_buff(scholar)
	eq(two_away.buff_turn, -1)

func test_equipment_comes_with_the_officer_and_is_saved():
	var txt := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var json := FileAccess.get_file_as_string("res://data/maps/chiyang.json")
	var b := BattleState.load_battle(txt, json, R, 1, Game.state.officer_records())
	eq(b.units[0].equip, "hwandu"); eq(b.units[-1].equip, "", "the nameless have none")
	var d: Dictionary = JSON.parse_string(JSON.stringify(b.to_dict()))
	var back := BattleState.from_dict(d, txt, R, json)
	ok(back != null)
	if back == null:
		return
	eq(back.units[0].equip, "hwandu")
	for entry: Dictionary in d.units:
		entry.erase("equip")
	ok(BattleState.valid_dict(d))
	back = BattleState.from_dict(d, txt, R, json)
	ok(back != null)
	if back == null:
		return
	eq(back.units[0].equip, "", "a save from before it")
	d.units[0].equip = 3
	ok(not BattleState.valid_dict(d))

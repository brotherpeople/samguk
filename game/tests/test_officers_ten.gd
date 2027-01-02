extends "res://tests/t.gd"

const NEW := ["aji", "mongnageunja", "geochil", "haeru", "sao", "gukji"]

func test_ten_officers_at_the_start():
	var s := GameState.new_game(Game.items)
	eq(s.officers.size(), 10)
	for id in NEW:
		ok(id in s.officers); ok(Game.officers.has(id)); ok(s.levels.has(id))
	eq(s.equip.get("aji"), "gajuksin"); eq(s.equip.get("mongnageunja"), "soetugu"); eq(s.equip.get("geochil"), "yongbineul")
	ok(not s.equip.has("haeru")); ok(not s.equip.has("sao")); ok(not s.equip.has("gukji"))

func test_new_officers_values():
	# 설계서 4.3절의 표 그대로
	var want := {"aji": ["archer", 66, 58, 64, 5], "mongnageunja": ["foot", 78, 70, 58, 6],
		"geochil": ["foot", 74, 68, 70, 6], "haeru": ["cavalry", 72, 70, 52, 6],
		"sao": ["archer", 64, 60, 58, 5], "gukji": ["scholar", 24, 50, 80, 5]}
	var names := {"aji": "아지", "mongnageunja": "목라근자", "geochil": "거칠", "haeru": "해루", "sao": "사오", "gukji": "국지"}
	for id in want:
		ok(Game.officers.has(id), id)
		var o: Dictionary = Game.officers.get(id, {})
		eq([o.get("cls"), int(o.get("might", 0)), int(o.get("lead", 0)), int(o.get("int", 0)),
				int(Game.items.start.levels.get(id, 0))], want[id], id)
		eq([o.get("name"), o.get("face")], [names[id], id])
	eq(Game.officers.values().map(func(o): return o.get("nation")),
			["baekje", "baekje", "baekje", "baekje", "mahan", "baekje", "gaya", "baekje", "baekje", "baekje"])

func test_new_equipment():
	for row: Array in [["gajuksin", "가죽신", "이동 +1"], ["soetugu", "쇠투구", "방어 +5%"],
			["yongbineul", "용의비늘", "방어 +8%"]]:
		var item: Dictionary = Game.items.equipment.get(row[0], {})
		eq([item.get("name"), item.get("effect")], [row[1], row[2]])

func test_old_save_with_four_officers_gets_the_rest():
	var d := GameState.new_game(Game.items).to_dict()
	d.officers = ["geunchogo", "geungusu", "makgohae", "goheung"]
	for id in NEW:
		d.bag.erase(id); d.equip.erase(id); d.levels.erase(id); d.exp.erase(id)
	d.equip.erase("makgohae")  # an officer the save has stays as saved
	d.levels.geunchogo = 10
	var s := GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	ok(s != null)
	if s == null:
		return
	eq(s.officers.size(), 10); eq(s.bag.get("aji"), [] as Array[String]); eq(s.equip.get("geochil"), "yongbineul")
	eq([s.levels.get("aji"), s.exp.get("aji"), s.levels.geunchogo], [5, 0, 10])
	ok(not s.equip.has("makgohae")); ok(not s.equip.has("haeru"))

func test_new_nations_have_unit_rows():
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/units.json"))
	for pair: Array in [["mahan", "archer"], ["gaya", "foot"]]:
		var u := Unit.new()
		u.nation = pair[0]
		u.cls = pair[1]
		ok(rows.has(UnitSprite.row_key(u)), UnitSprite.row_key(u))

func test_new_officers_have_story_figures():
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/people.json"))
	for id in NEW:
		ok(people.has(id), id)

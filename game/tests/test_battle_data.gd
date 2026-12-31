extends "res://tests/t.gd"

const CHIYANG := "res://data/maps/chiyang"

func test_battle_map_conditions():
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))
	var size := BattleMap.from_text(FileAccess.get_file_as_string(CHIYANG + ".txt"), RulesData.load_default()).size
	var ids: Array = data.units.map(func(entry): return entry.id)
	ok(not data.get("win", {}).is_empty() and not data.get("lose", {}).is_empty(), "win and lose")
	var events: Array = data.get("events", []).map(func(e): return e.id)
	for id in events:
		eq(events.count(id), 1, "event id used twice: " + id)
	# The map's own conditions, then those of each event.
	for group: Dictionary in [data] + data.get("events", []):
		var found: Array[Dictionary] = []
		ok(group.get("talk", []) is Array, "talk " + str(group.get("id")))
		for key in ["when", "win", "lose"]:
			ok(Conditions.valid(group.get(key, {})), "%s %s" % [key, group.get(key)])
			found.append_array(Conditions.leaves(group.get(key, {})))
		for leaf in found:
			ok(leaf.type in Conditions.LEAVES, str(leaf))
			for id in leaf.get("units", []):
				ok(id in ids, "unknown unit " + id)
			for c in leaf.get("cells", []):
				ok(Rect2i(Vector2i.ZERO, size).has_point(Vector2i(int(c[0]), int(c[1]))), "off the map " + str(c))
		for survive in found.filter(func(l): return l.type == "survive"):
			for over in found.filter(func(l): return l.type == "turn_over"):
				ok(survive.turn < over.turn, "survive must come before turn_over")

func test_battle_map_units():
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))
	var officers := {}  # unit id -> officer id
	for entry: Dictionary in data.units:
		if not entry.has("officer"):
			continue
		eq(int(entry.side), 0, "an enemy officer " + entry.id)
		ok(entry.officer in items.start.officers, "unknown officer " + entry.officer)
		ok(entry.officer not in officers.values(), "officer used twice " + entry.officer)
		officers[entry.id] = entry.officer
	eq(officers, {"geunchogo": "geunchogo", "geungusu": "geungusu", "makgohae": "makgohae",
			"baekje_scholar": "goheung"})
	var width := func(line: String):
		return Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
	var sides := [0, 0]
	for entry: Dictionary in data.units:
		sides[int(entry.side)] += 1
		ok(entry.has("thought"), "no thought " + entry.id)
		ok(DialogLayout._lines(entry.get("thought", ""), Hud.THOUGHT_WIDTH).size() <= 3, "long thought " + entry.id)
		var u := Unit.new()
		u.name = entry.name
		var name_end: float = Hud.row_rect(0).position.x + 4 + width.call(Hud.list_name(u))
		# the troops column ends 4 left of the row's end and holds the wider of 퇴각 and the number
		var column: float = maxf(width.call("퇴각"), width.call(str(int(entry.troops) * 2)))
		ok(width.call(Hud.list_name(u)) <= 112 and name_end + 4 <= Hud.row_rect(0).end.x + 4 - column,
				"long name " + entry.name)
	ok(sides.max() <= Hud.LIST_ROWS, "more units than rows %s" % [sides])

# Every talk of the map: only lines, each with a known speaker, on one page of the box.
func test_battle_map_talk():
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHIYANG + ".json"))
	var ids: Array = data.units.map(func(entry): return entry.id)
	var talks: Array = [data.get("start_talk", [])]
	for group: Dictionary in [data] + data.get("events", []):
		talks.append(group.get("talk", []))
		for key in ["when", "win", "lose"]:
			talks.append_array(Conditions.leaves(group.get(key, {})).map(func(leaf): return leaf.get("talk", [])))
	ok(not talks[0].is_empty(), "an opening talk")
	var retreats: Array = data.units.filter(func(u): return u.has("retreat_line"))
	eq(retreats.map(func(u): return u.id),
			["geunchogo", "geungusu", "makgohae", "baekje_scholar", "goguryeo_leader"], "named generals")
	talks.append(retreats.map(func(u): return {"cmd": "say", "who": u.id, "text": u.retreat_line}))
	for talk: Array in talks:
		for c: Dictionary in talk:
			ok(c.cmd == "say" or (c.cmd == "narrate" and c.get("over", false)), str(c))
			if c.cmd == "say":
				ok(c.who in ids or (c.has("face") and c.has("name")), "speaker " + str(c))
			eq(DialogLayout.pages(c.text).size(), 1, c.text)
			for line in DialogLayout.pages(c.text)[0].split("\n"):
				ok(DialogLayout.text_width(line) <= DialogLayout.MAX_WIDTH, line)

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

class_name BattleMap
extends RefCounted

const DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var size: Vector2i
var _rows: PackedStringArray
var _rules: RulesData

static func from_text(text: String, rules: RulesData) -> BattleMap:
	var map := BattleMap.new()
	map._rules = rules
	map._rows = text.replace("\r", "").split("\n", false)
	map.size = Vector2i(map._rows[0].length(), map._rows.size())
	return map

func in_bounds(c: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(c)

func terrain_at(c: Vector2i) -> String:
	return _rows[c.y][c.x]

# -1 means the unit cannot enter the cell.
func move_cost(cls: String, c: Vector2i) -> int:
	if not in_bounds(c):
		return -1
	var t := terrain_at(c)
	return _rules.classes[cls].move_cost.get(t, _rules.terrain[t].cost)

# Cell -> movement left there. Enemies block, allies can be passed but not stopped on.
func reachable(u: Unit, units: Array, budget: int) -> Dictionary:
	return _search(u, units, budget, {})

# Cells holding another visible unit that the movement would reach if they were empty.
func blocked(u: Unit, units: Array, budget: int) -> Array[Vector2i]:
	var passable := _search(u, units, budget, {}, true)
	var found: Array[Vector2i] = []
	for other: Unit in units:
		if other == u or other.hidden or not other.alive():
			continue
		var cost := move_cost(u.cls, other.cell)
		if cost >= 0 and DIRS.any(func(d: Vector2i): return passable.get(other.cell + d, -1) >= cost):
			found.append(other.cell)
	return found

# Cheapest path without the start cell, ending at `to`; empty if the unit cannot stop there.
func path_to(u: Unit, units: Array, to: Vector2i) -> Array[Vector2i]:
	var came_from := {}
	var path: Array[Vector2i] = []
	if not _search(u, units, 1 << 30, came_from).has(to):
		return path
	while to != u.cell:
		path.push_front(to)
		to = came_from[to]
	return path

# keep_allies leaves the cells held by allies, which can be passed but not stopped on.
func _search(u: Unit, units: Array, budget: int, came_from: Dictionary, keep_allies := false) -> Dictionary:
	var enemies := {}
	var allies := {}
	for other: Unit in units:
		if other == u or other.hidden or not other.alive():
			continue
		if other.side == u.side:
			allies[other.cell] = true
		else:
			enemies[other.cell] = true
	var left := {u.cell: budget}
	var open: Array[Vector2i] = [u.cell]
	while not open.is_empty():
		var best := 0
		for i in range(1, open.size()):
			if left[open[i]] > left[open[best]]:
				best = i
		var c: Vector2i = open.pop_at(best)
		for d in DIRS:
			var next := c + d
			var cost := move_cost(u.cls, next)
			if cost < 0 or enemies.has(next):
				continue
			var rest: int = left[c] - cost
			if rest >= 0 and rest > left.get(next, -1):
				left[next] = rest
				came_from[next] = c
				open.append(next)
	if not keep_allies:
		for cell in allies:
			left.erase(cell)
	return left

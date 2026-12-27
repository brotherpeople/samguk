class_name EnemyAI
extends RefCounted

# Works for either side. Ties go to the upper, then left cell unless stated otherwise.

const FAR := 1 << 30

# What the unit would do, without changing the state.
func plan(s: BattleState, u: Unit) -> Dictionary:
	var out := {"move_to": u.cell, "target": null, "retreat_to": null}
	var foes := _foes(s, u)
	if (u.is_flag or u.is_leader) and not foes.any(
			func(f: Unit): return _distance(f.cell, u.cell) <= s.rules.ai.hold_range):
		return out
	var reach := s.move_range(u)
	var cells: Array = reach.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	if u.cls == "scholar":
		out.move_to = _support_cell(s, u, cells)
		return out
	_pick_attack(s, u, foes, cells, out)
	if out.target == null:
		out.move_to = _advance_cell(s, u, foes, reach, cells)
	elif u.hit_and_run:
		out.retreat_to = _retreat_cell(s, u, foes, out.move_to, reach[out.move_to])
	return out

# Acts for every ready unit of the side to move. The caller ends the phase.
func run_phase(s: BattleState) -> void:
	for u in s.units:
		if s.result != 0:
			return
		if u.side != s.phase or not u.alive() or u.hidden or u.acted:
			continue
		act(s, u)

# Plans and carries out one unit's turn.
func act(s: BattleState, u: Unit) -> void:
	var p := plan(s, u)
	if p.move_to != u.cell:
		s.move(u, p.move_to)
	if u.cls == "scholar" and not _allies_beside(s, u, u.cell).is_empty():
		s.scholar_buff(u)
	elif p.target == null:
		s.finish(u)
	else:
		s.attack(u, p.target)
		if s.hit_and_run_pending(u):
			if p.retreat_to != u.cell:
				s.move(u, p.retreat_to)
			else:
				s.finish(u)

# Highest expected damage, then fewest target troops, then units order, then cell.
func _pick_attack(s: BattleState, u: Unit, foes: Array[Unit], cells: Array, out: Dictionary) -> void:
	var origin := u.cell
	var best_damage := -1
	for foe in foes:
		for c: Vector2i in cells:
			if not s.combat.can_attack(u, foe.cell, c):
				continue
			u.cell = c
			var damage := s.combat.expected(u, foe, s.units, s.turn)
			if damage > best_damage or (damage == best_damage and foe.troops < out.target.troops):
				best_damage = damage
				out.target = foe
				out.move_to = c
	u.cell = origin

# Cell with the least movement cost left to a cell beside an enemy; ties go to the shorter walk.
func _advance_cell(s: BattleState, u: Unit, foes: Array[Unit], reach: Dictionary, cells: Array) -> Vector2i:
	var cost := _cost_to_foes(s, u.cls, foes)
	var best := u.cell
	for c: Vector2i in cells:
		var d: int = cost.get(c, FAR)
		var best_d: int = cost.get(best, FAR)
		if d < best_d or (d == best_d and reach[c] > reach[best]):
			best = c
	return best

# Cell -> movement cost from there to the nearest cell beside an enemy, units in the way ignored.
func _cost_to_foes(s: BattleState, cls: String, foes: Array[Unit]) -> Dictionary:
	var cost := {}
	var open: Array[Vector2i] = []
	for foe in foes:
		for d in BattleMap.DIRS:
			var c := foe.cell + d
			if s.map.move_cost(cls, c) >= 0 and not cost.has(c):
				cost[c] = 0
				open.append(c)
	while not open.is_empty():
		var best := 0
		for i in range(1, open.size()):
			if cost[open[i]] < cost[open[best]]:
				best = i
		var c: Vector2i = open.pop_at(best)
		# Walked backwards: stepping from a neighbour into c costs what c costs to enter.
		var total: int = cost[c] + s.map.move_cost(cls, c)
		for d in BattleMap.DIRS:
			var from := c + d
			if s.map.move_cost(cls, from) >= 0 and total < cost.get(from, FAR):
				cost[from] = total
				open.append(from)
	return cost

# Farthest from the nearest enemy foot unit (any enemy if there is none), within what is left after moving.
func _retreat_cell(s: BattleState, u: Unit, foes: Array[Unit], from: Vector2i, budget: int) -> Vector2i:
	var threats := foes.filter(func(f: Unit): return f.cls == "foot")
	if threats.is_empty():
		threats = foes
	var origin := u.cell
	u.cell = from
	var reach := s.map.reachable(u, s.units, budget)
	u.cell = origin
	var best := from
	var best_distance := -1
	for y in s.map.size.y:
		for x in s.map.size.x:
			var c := Vector2i(x, y)
			if not reach.has(c):
				continue
			var nearest := FAR
			for t: Unit in threats:
				nearest = mini(nearest, _distance(c, t.cell))
			if nearest > best_distance:
				best = c
				best_distance = nearest
	return best

# Cell beside the most allies; ties go to the one closest to the start.
func _support_cell(s: BattleState, u: Unit, cells: Array) -> Vector2i:
	var best := u.cell
	var best_count := _allies_beside(s, u, u.cell).size()
	for c: Vector2i in cells:
		var count := _allies_beside(s, u, c).size()
		if count > best_count or (count == best_count and _distance(c, u.cell) < _distance(best, u.cell)):
			best = c
			best_count = count
	return best

func _allies_beside(s: BattleState, u: Unit, c: Vector2i) -> Array[Unit]:
	var found: Array[Unit] = []
	for d in BattleMap.DIRS:
		var other := s.unit_at(c + d)
		if other != null and other != u and other.side == u.side:
			found.append(other)
	return found

func _foes(s: BattleState, u: Unit) -> Array[Unit]:
	return s.units.filter(func(f: Unit): return f.side != u.side and f.alive() and not f.hidden)

func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

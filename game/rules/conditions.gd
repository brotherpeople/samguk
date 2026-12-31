class_name Conditions
extends RefCounted
# Victory and defeat conditions as data: a leaf {"type": ...}, or {"any": [...]} and {"all": [...]} of them.

const LEAVES: Array[String] = ["defeat", "defeat_all", "reach", "survive", "turn_over", "turn", "count"]

static func met(cond: Dictionary, s: BattleState) -> bool:
	if cond.has("any"):
		return cond.any.any(func(c): return met(c, s))
	if cond.has("all"):
		return cond.all.all(func(c): return met(c, s))
	match cond.get("type", ""):
		"defeat":
			return cond.units.all(func(id):
				var u := _unit(s, id)
				return u != null and not u.alive())
		"defeat_all":
			return _on_map(s, int(cond.get("side", 1))) == 0
		"reach":
			var cells: Array = cond.cells.map(func(c): return Vector2i(int(c[0]), int(c[1])))
			return cond.units.all(func(id):
				var u := _unit(s, id)
				return u != null and u.alive() and u.cell in cells)
		"survive", "turn_over":
			return s.ended_turn >= cond.turn
		"turn":  # has begun, or is past
			return s.turn * 2 + s.phase >= int(cond.turn) * 2 + int(cond.get("phase", 0))
		"count":
			var count := _on_map(s, int(cond.side))
			return count >= cond.get("at_least", 0) and count <= cond.get("at_most", count)
	return false

# The leaves that are true now.
static func deciding(cond: Dictionary, s: BattleState) -> Array[Dictionary]:
	return leaves(cond).filter(func(leaf): return met(leaf, s))

static func leaves(cond: Dictionary) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if cond.has("type"):
		found.append(cond)
	for c: Dictionary in cond.get("any", []) + cond.get("all", []):
		found.append_array(leaves(c))
	return found

# The earliest turn the tree ends at, 0 if it has none.
static func turn_limit(cond: Dictionary) -> int:
	var limit := 0
	for leaf in leaves(cond):
		if leaf.type in ["survive", "turn_over"] and (limit == 0 or leaf.turn < limit):
			limit = int(leaf.turn)
	return limit

static func _unit(s: BattleState, id: String) -> Unit:
	for u in s.units:
		if u.id == id:
			return u
	return null

static func _on_map(s: BattleState, side: int) -> int:
	return s.units.filter(func(u): return u.side == side and u.alive() and not u.hidden).size()

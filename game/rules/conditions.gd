class_name Conditions
extends RefCounted
# Victory and defeat conditions as data: a leaf {"type": ...}, or {"any": [...]} and {"all": [...]} of them.

const LEAVES: Array[String] = ["defeat", "defeat_all", "reach", "survive", "turn_over", "turn", "count"]
# What met reads of each, besides the type and the talk every leaf may have.
const _LEAF_KEYS := {"defeat": ["units"], "defeat_all": ["side"], "reach": ["units", "cells"],
		"survive": ["turn"], "turn_over": ["turn"], "turn": ["turn", "phase"],
		"count": ["side", "at_least", "at_most"]}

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

# Whether cond has all that met reads, in the right types, all the way down. {} is never met.
static func valid(cond) -> bool:
	if not cond is Dictionary or (cond.has("talk") and not (cond.talk is Array and cond.talk.all(_is_line))):
		return false
	if cond.is_empty():
		return true
	for key in ["any", "all"]:
		if cond.has(key):
			return cond[key] is Array and cond[key].all(valid)
	var type = cond.get("type")
	if not (type is String and type in LEAVES):
		return false
	if not cond.keys().all(func(k): return k in ["type", "talk"] or k in _LEAF_KEYS[type]):
		return false
	match type:
		"defeat":
			return SaveStore.is_strings(cond.get("units"))
		"defeat_all":
			return SaveStore.is_number(cond.get("side", 1))
		"reach":
			return SaveStore.is_strings(cond.get("units")) and cond.get("cells") is Array \
					and cond.cells.all(SaveStore.is_cell)
		"survive", "turn_over":
			return SaveStore.is_number(cond.get("turn"))
		"turn":
			return SaveStore.is_number(cond.get("turn")) and SaveStore.is_number(cond.get("phase", 0))
		_:  # count
			return ["side", "at_least", "at_most"].all(func(k): return SaveStore.is_number(cond.get(k, 0))) \
					and cond.has("side")

# A line of talk as fx.talk reads it.
static func _is_line(c) -> bool:
	return c is Dictionary and c.get("cmd") in ["say", "narrate"] and c.get("text") is String \
			and (c.cmd == "narrate" or c.get("who") is String)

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

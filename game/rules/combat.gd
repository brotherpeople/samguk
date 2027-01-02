class_name Combat
extends RefCounted

var _rules: RulesData
var _map: BattleMap

func _init(rules: RulesData, map: BattleMap) -> void:
	_rules = rules
	_map = map

# Damage without the random factor.
func expected(att: Unit, def: Unit, units: Array, turn: int) -> int:
	var power := float(att.might + att.level * _rules.misc.level_mult + _rules.classes[att.cls].atk)
	var guard := float(def.lead + def.level * _rules.misc.level_mult + _rules.classes[def.cls].def)
	if att.buff_turn >= turn:
		power *= 1.0 + _rules.classes.scholar.buff
	if def.buff_turn >= turn:
		guard *= 1.0 + _rules.classes.scholar.buff
	var damage: float = power * _rules.misc.atk_mult - guard
	damage *= _rules.morale.factor_base + att.morale / _rules.morale.factor_div
	damage *= _rules.classes[att.cls].attack_terrain.get(_map.terrain_at(att.cell), 1.0)
	damage *= _rules.terrain[_map.terrain_at(def.cell)].def
	damage *= 1.0 - phalanx_cut(def, units)
	damage *= 1.0 + _rules.gear(att, "atk")
	damage *= 1.0 - _rules.gear(def, "def")
	damage *= _rules.misc.damage_mult
	return maxi(_rules.misc.min_damage, roundi(damage))

func roll(exp: int, rng: RandomNumberGenerator) -> int:
	var spread: float = _rules.misc.rand
	return maxi(_rules.misc.min_damage, roundi(exp * rng.randf_range(1.0 - spread, 1.0 + spread)))

func can_attack(att: Unit, target_cell: Vector2i, from: Vector2i) -> bool:
	var reach: int = _rules.classes[att.cls].range_max
	if att.nation == "silla" and att.cls == "archer":
		reach = _rules.nation.silla_archer_range
	var distance := _distance(from, target_cell)
	return distance >= _rules.classes[att.cls].range_min and distance <= reach

func counter_ratio(def: Unit, att: Unit) -> float:
	if _distance(def.cell, att.cell) != 1 or def.morale <= _rules.morale.waver_at:
		return 0.0
	return _rules.classes[def.cls].counter

func preview(att: Unit, def: Unit, units: Array, turn: int) -> Dictionary:
	var counter := 0
	var ratio := counter_ratio(def, att)
	if ratio > 0.0:
		counter = roundi(expected(def, att, units, turn) * ratio)
	return {"damage": expected(att, def, units, turn), "counter": counter}

# Share of damage taken off a Baekje foot unit by the Baekje foot units beside it.
func phalanx_cut(def: Unit, units: Array) -> float:
	return minf(phalanx_supporters(def, units).size() * _rules.nation.phalanx_per, _rules.nation.phalanx_max)

func phalanx_supporters(def: Unit, units: Array) -> Array[Unit]:
	var found: Array[Unit] = []
	if def.nation != "baekje" or def.cls != "foot":
		return found
	for other: Unit in units:
		if other != def and other.alive() and not other.hidden and other.side == def.side \
				and other.nation == "baekje" and other.cls == "foot" and _distance(other.cell, def.cell) == 1:
			found.append(other)
	return found

func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

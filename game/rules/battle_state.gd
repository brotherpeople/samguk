class_name BattleState
extends RefCounted

var rules: RulesData
var map: BattleMap
var combat: Combat
var units: Array[Unit] = []
var turn := 1
var phase := 0  # side to act
var result := 0  # 0 ongoing, 1 victory, -1 defeat
var rng := RandomNumberGenerator.new()
var flag_fallen: Array[bool] = [false, false]
var log: Array = []  # events for the view, in order
var win := DEFAULT_WIN.duplicate()  # see Conditions
var lose := DEFAULT_LOSE.duplicate()
var victory_text := ""  # the conditions as the player reads them
var defeat_text := ""
var fired: Array[String] = []  # ids of the events that have happened
var events: Array = []
var ended_turn := 0  # the last turn whose enemy phase is over
var bag := {}  # GameState.bag itself, so that what is used is gone for good; not saved here
var start_bag := {}  # a copy of it as the battle began, for a retry; {} if not known

const LEADER := "geunchogo"  # the officer whose side it is

# For a map that names none.
const DEFAULT_WIN := {"type": "defeat_all"}
const DEFAULT_LOSE := {}

var _moves := {}  # Unit -> {cell, facing, cost} of a move not yet acted on
var _runner: Unit  # unit that attacked and may still move
var _runner_budget := 0  # movement it has left, fixed when it attacked
var _goal_given := false

# Every Unit field but cell, by the type it is saved as.
const _TEXT_FIELDS := ["id", "name", "nation", "cls"]
const _INT_FIELDS := ["side", "might", "lead", "level", "troops", "max_troops", "morale",
		"facing", "buff_turn", "appear_turn"]
const _BOOL_FIELDS := ["acted", "is_leader", "is_flag", "hit_and_run", "hidden"]
# Keys an older battle save lacks, by type: the battle's and each unit's. from_dict fills them in.
const _OPTIONAL := {"win": TYPE_DICTIONARY, "lose": TYPE_DICTIONARY, "victory": TYPE_STRING,
		"defeat": TYPE_STRING, "fired": TYPE_ARRAY, "start_bag": TYPE_DICTIONARY, "officer": TYPE_STRING, "equip": TYPE_STRING, "exp": TYPE_INT}

# Our side is the officers of `roster`, on the data's sortie slots in order; an empty roster is the
# recommended one. The data's units are the rest.
static func load_battle(map_txt: String, battle_json: String, rules_data: RulesData, seed_value: int,
		officers := {}, roster: Array[String] = []) -> BattleState:  # officers: id -> {level, exp, equip}
	var s := BattleState.new()
	s.rules = rules_data
	s.map = BattleMap.from_text(map_txt, rules_data)
	s.combat = Combat.new(rules_data, s.map)
	s.rng.seed = seed_value
	var data: Dictionary = JSON.parse_string(battle_json)
	s.read_conditions(data)
	var sortie: Dictionary = data.get("sortie", {})
	var going: Array = roster if not roster.is_empty() else sortie.get("recommended", [])
	for i in going.size():
		s.units.append(s._officer_unit(going[i], sortie.slots[i], officers.get(going[i], {})))
	for entry: Dictionary in data.units:
		var u := Unit.new()
		for key in _TEXT_FIELDS:
			u.set(key, entry[key])
		for key in ["side", "might", "lead", "level", "troops"]:
			u.set(key, int(entry[key]))
		u.max_troops = u.troops
		u.morale = rules_data.morale.start
		u.cell = Vector2i(int(entry.cell[0]), int(entry.cell[1]))
		u.facing = 1 if u.side == 0 else -1
		u.is_leader = entry.get("is_leader", false)
		u.is_flag = u.cls == "flag"
		u.hit_and_run = entry.get("hit_and_run", false)
		u.hidden = entry.get("hidden", false)
		u.appear_turn = int(entry.get("appear_turn", rules_data.flag.ambush_turn if u.hidden else -1))
		s.units.append(u)
	return s

# Without a record the officer comes at the start level, with nothing carried.
func _officer_unit(id: String, cell: Array, record: Dictionary) -> Unit:
	var data: Dictionary = rules.officers[id]
	var start := int(rules.start_levels[id])
	var u := Unit.new()
	u.id = id
	u.officer = id
	for key in ["name", "nation", "cls"]:
		u.set(key, data[key])
	u.might = int(data.might)
	u.lead = int(data.lead)
	u.level = int(record.get("level", start))
	u.exp = int(record.get("exp", 0))
	u.equip = record.get("equip", "")
	# The data's troops are those of the start level.
	u.max_troops = int(data.troops) + (u.level - start) * int(rules.growth.troops_per_level)
	u.troops = u.max_troops
	u.morale = rules.morale.start
	u.cell = Vector2i(int(cell[0]), int(cell[1]))
	u.is_leader = id == LEADER
	u.is_flag = u.cls == "flag"
	return u

# The conditions, their texts and the events of the battle's data file.
func read_conditions(data: Dictionary) -> void:
	win = data.get("win", DEFAULT_WIN)
	lose = data.get("lose", DEFAULT_LOSE)
	victory_text = data.get("victory", "")
	defeat_text = data.get("defeat", "")
	events = data.get("events", [])

# Only for a battle waiting for input: a move not yet acted on and a pending hit and run are not saved.
func to_dict() -> Dictionary:
	var saved_units := []
	for u in units:
		var entry := {"cell": [u.cell.x, u.cell.y]}
		for key in _TEXT_FIELDS + _INT_FIELDS + _BOOL_FIELDS:
			entry[key] = u.get(key)
		entry.officer = u.officer
		entry.equip = u.equip
		entry.exp = u.exp
		saved_units.append(entry)
	# The seed and state are 64-bit, more than a JSON number holds.
	return {"turn": turn, "phase": phase, "result": result, "flag_fallen": flag_fallen.duplicate(),
			"rng_seed": str(rng.seed), "rng_state": str(rng.state), "units": saved_units,
			"win": win, "lose": lose, "victory": victory_text, "defeat": defeat_text,
			"fired": fired.duplicate(), "start_bag": start_bag.duplicate(true)}

# Whether d has all that from_dict reads, in the right types.
static func valid_dict(d) -> bool:
	if not d is Dictionary:
		return false
	for key in ["turn", "phase", "result"]:
		if not SaveStore.is_number(d.get(key)):
			return false
	var fallen = d.get("flag_fallen")
	if not (fallen is Array and fallen.size() == 2 and fallen.all(func(x): return x is bool)):
		return false
	if not (d.get("rng_seed") is String and d.get("rng_state") is String and d.get("units") is Array):
		return false
	if not _valid_optional(d) or not SaveStore.is_strings(d.get("fired", [])) \
			or not d.get("start_bag", {}).values().all(SaveStore.is_strings):
		return false
	if not (Conditions.valid(d.get("win", {})) and Conditions.valid(d.get("lose", {}))):
		return false
	for entry in d.units:
		if not (entry is Dictionary and SaveStore.is_cell(entry.get("cell"))
				and _TEXT_FIELDS.all(func(k): return entry.get(k) is String)
				and _INT_FIELDS.all(func(k): return SaveStore.is_number(entry.get(k)))
				and _BOOL_FIELDS.all(func(k): return entry.get(k) is bool)
				and _valid_optional(entry)):
			return false
		var xp = entry.get("exp", 0)  # a level up takes each 100
		if xp < 0 or xp > 99 or xp != floorf(xp):
			return false
	return true

static func _valid_optional(d: Dictionary) -> bool:
	for key: String in _OPTIONAL:
		if not d.has(key):
			continue
		var type: int = _OPTIONAL[key]
		if not (SaveStore.is_number(d[key]) if type == TYPE_INT else typeof(d[key]) == type):
			return false
	return true

# Whether every unit of d, which is valid_dict, is one of the battle's: an enemy of its data or an officer.
static func known_units(d: Dictionary, battle_json: String) -> bool:
	var ids: Array = JSON.parse_string(battle_json).units.map(func(entry): return entry.id)
	ids.append_array(SaveStore.read_json("res://data/officers.json").keys())
	return d.units.all(func(entry): return entry.id in ids)

# null unless valid_dict(d). The battle's data file gives the events, which are not saved, and
# what an older save lacks.
static func from_dict(d: Dictionary, map_txt: String, rules_data: RulesData, battle_json: String) -> BattleState:
	if not valid_dict(d):
		return null
	var s := BattleState.new()
	s.rules = rules_data
	s.map = BattleMap.from_text(map_txt, rules_data)
	s.combat = Combat.new(rules_data, s.map)
	s.turn = int(d.turn)
	s.phase = int(d.phase)
	s.result = int(d.result)
	s.ended_turn = s.turn - 1
	s.flag_fallen.assign(d.flag_fallen)
	s.rng.seed = int(d.rng_seed)
	s.rng.state = int(d.rng_state)  # after the seed, which resets the state
	var data: Dictionary = JSON.parse_string(battle_json)
	s.read_conditions(data)
	s.win = d.get("win", s.win)
	s.lose = d.get("lose", s.lose)
	s.victory_text = d.get("victory", s.victory_text)
	s.defeat_text = d.get("defeat", s.defeat_text)
	s.fired.assign(d.get("fired", []))
	s.start_bag = d.get("start_bag", {}).duplicate(true)
	for entry: Dictionary in d.units:
		var u := Unit.new()
		for key in _TEXT_FIELDS + _BOOL_FIELDS:
			u.set(key, entry[key])
		for key in _INT_FIELDS:
			u.set(key, int(entry[key]))
		u.cell = Vector2i(int(entry.cell[0]), int(entry.cell[1]))
		u.officer = entry.get("officer", u.id if rules_data.officers.has(u.id) else "")
		u.exp = int(entry.get("exp", 0))
		u.equip = entry.get("equip", "")
		s.units.append(u)
	return s

func unit_at(c: Vector2i) -> Unit:
	for u in units:
		if u.cell == c and u.alive() and not u.hidden:
			return u
	return null

func move_range(u: Unit) -> Dictionary:
	return map.reachable(u, units, _move_budget(u))

# Cells within that range which another unit keeps u from stopping on.
func blocked_cells(u: Unit) -> Array[Vector2i]:
	return map.blocked(u, units, _move_budget(u))

func move(u: Unit, to: Vector2i) -> void:
	var running := hit_and_run_pending(u)
	if u.acted or (_moves.has(u) and not running):
		return
	var reach := move_range(u)
	if not reach.has(to):
		return
	if not running:
		_moves[u] = {"cell": u.cell, "facing": u.facing, "cost": reach[u.cell] - reach[to]}
	log.append({"type": "move", "unit": u, "from": u.cell, "to": to, "path": map.path_to(u, units, to),
			"run": running and to != u.cell})
	_face(u, to)
	u.cell = to
	if running:
		finish(u)
	_check_result()

func cancel_move(u: Unit) -> bool:
	if u.acted or hit_and_run_pending(u) or not _moves.has(u):
		return false
	var origin: Vector2i = _moves[u].cell
	var other := unit_at(origin)
	if other != null and other != u:
		return false
	u.cell = origin
	u.facing = _moves[u].facing
	_moves.erase(u)
	return true

func attack(att: Unit, def: Unit) -> Dictionary:
	var out := {"damage": 0, "counter": 0, "killed": [] as Array[Unit], "flag_fell": -1}
	if att.acted or hit_and_run_pending(att):
		return out
	if _runner != null:
		finish(_runner)
	var run_budget := maxi(0, _budget(att) - _moves.get(att, {}).get("cost", 0))
	_face(att, def.cell)
	# Both counter inputs are read before the hit changes morale, so they match the preview.
	var ratio := combat.counter_ratio(def, att)
	var counter_base := combat.expected(def, att, units, turn)
	out.damage = combat.roll(combat.expected(att, def, units, turn), rng)
	def.troops = maxi(0, def.troops - out.damage)
	_shift_morale(def, rules.morale.hit)
	log.append({"type": "attack", "unit": att, "target": def, "damage": out.damage, "troops": def.troops,
			"phalanx": combat.phalanx_cut(def, units), "supporters": combat.phalanx_supporters(def, units)})
	if not def.alive():
		_down(def, att, out)
	elif ratio > 0.0:
		_face(def, att.cell)
		out.counter = roundi(combat.roll(counter_base, rng) * ratio)
		att.troops = maxi(0, att.troops - out.counter)
		_shift_morale(att, rules.morale.hit)
		log.append({"type": "counter", "unit": def, "target": att, "damage": out.counter, "troops": att.troops,
				"phalanx": combat.phalanx_cut(att, units), "supporters": combat.phalanx_supporters(att, units)})
		if not att.alive():
			_down(att, def, out)
	_gain_exp(att, rules.growth.exp_down if not def.alive() else rules.growth.exp_attack)
	if att.alive() and att.hit_and_run:
		_runner = att
		_runner_budget = run_budget
	else:
		finish(att)
	_check_result()
	return out

func scholar_buff(u: Unit) -> void:
	var targets: Array[Unit] = _buff_targets(u)
	var morale: Array[int] = []  # of each target, after the buff
	for other in targets:
		other.buff_turn = turn + 1
		_shift_morale(other, int(rules.classes.scholar.buff_morale))
		morale.append(other.morale)
	log.append({"type": "buff", "unit": u, "targets": targets, "morale": morale})
	if not targets.is_empty():  # nobody to encourage, nothing learned
		_gain_exp(u, rules.growth.exp_buff)
	finish(u)

# What the item would add to target, as {troops, morale}; {} if nothing.
func item_gain(target: Unit, item: String) -> Dictionary:
	var data: Dictionary = rules.consumables[item]
	var troops := mini(int(data.get("troops", 0)), target.max_troops - target.troops)
	var morale := mini(int(data.get("morale", 0)), rules.morale.max - target.morale)
	return {"troops": troops, "morale": morale} if troops > 0 or morale > 0 else {}

# One of the things user carries, on itself or an ally right beside. {troops, morale}: what it really
# gave; {} if it cannot be used so or would give nothing, and nothing changes. The user has then acted.
func use_item(user: Unit, target: Unit, item: String) -> Dictionary:
	var carried: Array = bag.get(user.officer, [])
	if user.acted or hit_and_run_pending(user) or item not in carried \
			or not (target == user or target in _adjacent_allies(user)):
		return {}
	var gain := item_gain(target, item)
	if gain.is_empty():
		return {}
	target.troops += gain.troops
	_shift_morale(target, gain.morale)
	carried.erase(item)  # the first of its kind
	log.append({"type": "item", "unit": user, "target": target, "item": item,
			"stat": "troops" if rules.consumables[item].has("troops") else "morale",
			"amount": gain.troops, "troops": target.troops, "morale": gain.morale})
	finish(user)
	return gain

func finish(u: Unit) -> void:
	u.acted = true
	_moves.erase(u)
	if _runner == u:
		_runner = null

func hit_and_run_pending(u: Unit) -> bool:
	return _runner == u

func end_phase() -> void:
	_check_result()
	if result != 0:
		return
	if phase == 1:
		ended_turn = turn
		_check_result()
		if result != 0:
			return
		turn += 1
	phase = 1 - phase
	_moves.clear()
	_runner = null
	if phase == 1:
		_reveal_ambush()
	for u in units:
		if u.side != phase or not u.alive() or u.hidden:
			continue
		u.acted = false
		var ground: Dictionary = rules.terrain[map.terrain_at(u.cell)]
		var heal := mini(int(u.max_troops * ground.heal), u.max_troops - u.troops)
		var cheer := mini(ground.heal_morale, rules.morale.max - u.morale)
		if heal > 0 or cheer > 0:
			u.troops += heal
			_shift_morale(u, cheer)
			log.append({"type": "heal", "unit": u, "amount": heal, "troops": u.troops, "morale": cheer})
	_check_result()

# For a victory by reaching a place or holding out, every officer of the battle gets more experience,
# those who retreated too. Returns the units that went up a level. Only the first call does anything.
func goal_bonus() -> Array[Unit]:
	var levelled: Array[Unit] = []
	if result != 1 or _goal_given \
			or not Conditions.deciding(win, self).any(func(leaf): return leaf.type in ["reach", "survive"]):
		return levelled
	_goal_given = true
	for u in units:
		var before := u.level
		_gain_exp(u, rules.growth.exp_goal)
		if u.level > before:
			levelled.append(u)
	return levelled

# The developer commands. Ending the battle takes the losers off the field, so that the usual
# conditions have something to say about it: every enemy, or our leader.
func dev_finish(to: int) -> void:
	for u in units:
		if (to > 0 and u.side != 0) or (to < 0 and u.side == 0 and u.is_leader):
			u.troops = 0
	result = to

# The start of our turn `to`.
func dev_set_turn(to: int) -> void:
	turn = to
	phase = 0
	ended_turn = to - 1
	_moves.clear()
	_runner = null
	for u in units:
		if u.side == 0:
			u.acted = false
	_check_result()

# A unit that has retreated stays gone.
func dev_full_troops() -> void:
	for u in units:
		if u.side == 0 and u.alive():
			u.troops = u.max_troops

# Officer id -> {level, exp} of the battle's officers, to carry on after it.
func officer_records() -> Dictionary:
	var records := {}
	for u in units:
		if u.side == 0 and u.officer != "":
			records[u.officer] = {"level": u.level, "exp": u.exp}
	return records

# Only an officer of our side gains experience. A retreated one levels up but gets no troops back.
func _gain_exp(u: Unit, amount: int) -> void:
	if u.side != 0 or u.officer == "":
		return
	u.exp += amount
	while u.exp >= rules.growth.exp_level:
		u.exp -= rules.growth.exp_level
		u.level += 1
		u.max_troops += rules.growth.troops_per_level
		if u.alive():
			u.troops = mini(u.troops + rules.growth.troops_per_level, u.max_troops)
		log.append({"type": "level", "unit": u})

func _move_budget(u: Unit) -> int:
	return _runner_budget if hit_and_run_pending(u) else _budget(u)

func _budget(u: Unit) -> int:
	var budget: int = rules.classes[u.cls].move + int(rules.gear(u, "move"))
	if u.morale <= rules.morale.waver_at:
		budget -= rules.morale.waver_move
	return budget

func _face(u: Unit, toward: Vector2i) -> void:
	if toward.x != u.cell.x:
		u.facing = signi(toward.x - u.cell.x)

func _shift_morale(u: Unit, delta: int) -> void:
	u.morale = clampi(u.morale + delta, 0, rules.morale.max)

func _adjacent_allies(u: Unit) -> Array[Unit]:
	var found: Array[Unit] = []
	for d in BattleMap.DIRS:
		var other := unit_at(u.cell + d)
		if other != null and other.side == u.side:
			found.append(other)
	return found

# The allies beside u, and those farther off that its equipment reaches.
func _buff_targets(u: Unit) -> Array[Unit]:
	var found := _adjacent_allies(u)
	var reach := 1 + int(rules.gear(u, "buff_range"))
	for other in units:
		var distance := absi(other.cell.x - u.cell.x) + absi(other.cell.y - u.cell.y)
		if distance > 1 and distance <= reach and other.side == u.side and other.alive() and not other.hidden:
			found.append(other)
	return found

func _down(dead: Unit, killer: Unit, out: Dictionary) -> void:
	out.killed.append(dead)
	log.append({"type": "down", "unit": dead})
	_shift_morale(killer, rules.morale.kill)
	for other in _adjacent_allies(dead):
		_shift_morale(other, rules.morale.ally_down)
	if dead.is_flag and not flag_fallen[dead.side]:
		_collapse(dead.side)
		out.flag_fell = dead.side

func _collapse(side: int) -> void:
	flag_fallen[side] = true
	var ratio: float = rules.flag.collapse_ratio
	var on_field: Array[Unit] = []
	for u in units:
		if u.side == side and u.alive():
			u.troops = maxi(1, int(u.troops * ratio))
			u.morale = maxi(1, int(u.morale * ratio))
			if not u.hidden:
				on_field.append(u)
	log.append({"type": "flag", "side": side, "units": on_field})

func _reveal_ambush() -> void:
	for u in units:
		if u.hidden and u.appear_turn == turn and u.alive():
			u.cell = _nearest_free(u.cls, u.cell)
			u.hidden = false
			log.append({"type": "ambush", "unit": u, "cell": u.cell})

# Closest cell by Manhattan distance that the class can stand on; ties go to the upper, then left one.
func _nearest_free(cls: String, from: Vector2i) -> Vector2i:
	var best := from
	var best_distance := -1
	for y in map.size.y:
		for x in map.size.x:
			var c := Vector2i(x, y)
			var distance := absi(x - from.x) + absi(y - from.y)
			if (best_distance < 0 or distance < best_distance) and map.move_cost(cls, c) >= 0 and unit_at(c) == null:
				best = c
				best_distance = distance
	return best

# Events first, as they may change the conditions. Then defeat: an action that meets both loses.
func _check_result() -> void:
	if result != 0:
		return
	_check_events()
	if Conditions.met(lose, self):
		result = -1
	elif Conditions.met(win, self):
		result = 1

# Each event happens once, in the data's order, and changes only what it names.
func _check_events() -> void:
	for event: Dictionary in events:
		if event.id in fired or not Conditions.met(event.when, self):
			continue
		fired.append(event.id)
		win = event.get("win", win)
		lose = event.get("lose", lose)
		victory_text = event.get("victory", victory_text)
		defeat_text = event.get("defeat", defeat_text)
		log.append({"type": "event", "id": event.id, "talk": event.get("talk", []),
				"changed": ["win", "lose", "victory", "defeat"].any(func(k): return event.has(k))})

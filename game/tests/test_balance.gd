extends "res://tests/t.gd"

# 치양의 난이도(기획 기록 49). 자동 백제군이 추천 편성과 다른 편성으로 40판씩 싸운다.
# 느린 묶음(약 2분): <godot> --headless --path game -s res://tests/run_tests.gd -- --slow

const SEEDS := 40
const KING_ADVANCES := 8  # 왕은 이 턴부터 적이 멀어도 나아간다
# 전투 데이터의 추천 편성. 출진 화면처럼 officers.json 순서로 선다.
static var RECOMMENDED := _recommended()
const OTHERS: Array[String] = ["geunchogo", "geungusu", "makgohae", "goheung", "mongnageunja", "geochil", "sao", "gukji"]
const MINIMAL: Array[String] = ["geunchogo", "geungusu"]

# 단순한 자동 백제군: 꺾을 수 있는 적, 왕과 깃발, 거의 꺾인 적 순으로 노린다. 도구는 쓰지 않는다.
class Baekje extends EnemyAI:
	func plan(s: BattleState, u: Unit) -> Dictionary:
		var leader := u.is_leader
		if s.turn >= KING_ADVANCES:
			u.is_leader = false
		var out := super(s, u)
		u.is_leader = leader
		return out

	func _pick_attack(s: BattleState, u: Unit, foes: Array[Unit], cells: Array, out: Dictionary) -> void:
		var origin := u.cell
		var best := -INF
		for foe in foes:
			for c: Vector2i in cells:
				if not s.combat.can_attack(u, foe.cell, c):
					continue
				u.cell = c
				var damage := s.combat.expected(u, foe, s.units, s.turn)
				var score := float(mini(damage, foe.troops)) - foe.troops * 0.2
				if damage >= foe.troops:
					score += 2000.0
				if foe.is_leader or foe.is_flag:
					score += 1000.0
				if score > best:
					best = score
					out.target = foe
					out.move_to = c
		u.cell = origin

static func _recommended() -> Array[String]:
	var picked: Array = SaveStore.read_json("res://data/maps/chiyang.json").sortie.recommended
	var out: Array[String] = []
	out.assign(SaveStore.read_json("res://data/officers.json").keys().filter(func(id): return id in picked))
	return out

class Balance:
	# {"wins", "hits_to_rout"(퇴각한 적이 맞은 횟수의 평균), "own_hits", "turns"(이긴 판의 [최소, 평균, 최대])}
	static func run(roster: Array[String], seeds: int) -> Dictionary:
		var rules := RulesData.load_default()
		var state := GameState.new_game(Game.items)
		var records := {}
		for id in state.officers:
			records[id] = {"level": state.levels[id], "exp": 0, "equip": state.equip.get(id, "")}
		var map_text := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
		var json := FileAccess.get_file_as_string("res://data/maps/chiyang.json")
		var ours := Baekje.new()
		var theirs := EnemyAI.new()
		var wins := 0
		var routs: Array = [[], []]  # 편마다, 퇴각한 부대가 맞은 횟수
		var turns: Array[int] = []
		for seed_value in range(1, seeds + 1):
			var s := BattleState.load_battle(map_text, json, rules, seed_value, records, roster)
			for i in Conditions.turn_limit(s.lose) * 2:
				if s.result != 0:
					break
				(ours if s.phase == 0 else theirs).run_phase(s)
				s.end_phase()
			if s.result == 1:
				wins += 1
				turns.append(s.turn)
			var hits := {}
			for e: Dictionary in s.log:
				if e.type in ["attack", "counter"]:
					hits[e.target] = hits.get(e.target, 0) + 1
				elif e.type == "down":
					routs[e.unit.side].append(hits.get(e.unit, 0))
		return {"wins": wins, "hits_to_rout": _mean(routs[1]), "own_hits": _mean(routs[0]),
				"turns": [turns.min(), _mean(turns), turns.max()] if not turns.is_empty() else []}

	static func _mean(values: Array) -> float:
		return snappedf(values.reduce(func(a, b): return a + b, 0.0) / maxi(1, values.size()), 0.01)

func _run(roster: Array[String]) -> Dictionary:
	var r := Balance.run(roster, SEEDS)
	print("balance chiyang %s: %s" % [",".join(roster), r])
	return r

func _check(roster: Array[String], wins: int) -> void:
	var r := _run(roster)
	ok(r.wins >= wins, "%s: %d/%d wins" % [roster, r.wins, SEEDS])
	ok(r.hits_to_rout >= 2.0 and r.hits_to_rout <= 3.0, "hits to rout %s" % r.hits_to_rout)

func test_slow_balance_recommended():
	_check(RECOMMENDED, 35)

func test_slow_balance_others():
	_check(OTHERS, 25)

# 왕과 근구수만으로는 이 자동 백제군이 이기지 못한다. 이길 만큼 적을 줄이면 추천 편성이
# 너무 쉬워져 맞추지 않았다. 숫자만 남긴다.
func test_slow_balance_minimal():
	_run(MINIMAL)

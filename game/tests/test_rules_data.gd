extends "res://tests/t.gd"
var R
func before_each(): R = RulesData.load_default()
func test_classes():
	eq(R.classes.foot.move, 4); eq(R.classes.cavalry.move, 6); eq(R.classes.archer.move, 4)
	eq(R.classes.horse_archer.move, 5); eq(R.classes.scholar.move, 4); eq(R.classes.tiger.move, 5); eq(R.classes.flag.move, 6)
	eq([R.classes.archer.range_min, R.classes.archer.range_max], [2, 2])
	eq([R.classes.foot.atk, R.classes.foot.def], [10, 14]); eq([R.classes.tiger.atk, R.classes.tiger.def], [18, 6])
	near(R.classes.tiger.counter, 0.5); near(R.classes.foot.counter, 0.0); near(R.classes.archer.counter, 0.0)
	eq(R.classes.cavalry.move_cost.f, 4); eq(R.classes.cavalry.move_cost.m, 6); eq(R.classes.tiger.move_cost.m, 1)
func test_terrain():
	eq(R.terrain.f.cost, 2); eq(R.terrain.m.cost, 3); eq(R.terrain.w.cost, -1)
	near(R.terrain.f.def, 0.85); near(R.terrain.m.def, 0.75); near(R.terrain.v.def, 0.9); near(R.terrain.v.heal, 0.1)
	eq([R.terrain.v.heal_morale, R.terrain.g.heal_morale], [10, 0])
	eq(typeof(R.terrain.v.heal_morale), TYPE_INT)
func test_attack_terrain():
	near(R.classes.cavalry.attack_terrain.g, 1.1); near(R.classes.cavalry.attack_terrain.m, 0.7)
	near(R.classes.archer.attack_terrain.f, 1.1); near(R.classes.tiger.attack_terrain.m, 1.2); near(R.classes.foot.attack_terrain.v, 1.1)
	near(R.classes.flag.attack_terrain.g, 1.1)
func test_morale_flag_nation():
	eq(R.morale.start, 70); eq(R.morale.max, 100); eq(R.morale.hit, -5); eq(R.morale.ally_down, -10); eq(R.morale.kill, 10); eq(R.morale.waver_at, 20)
	near(R.nation.phalanx_per, 0.1); near(R.nation.phalanx_max, 0.3)
	eq(R.nation.silla_archer_range, 3); near(R.misc.rand, 0.1); eq(R.misc.min_damage, 10)
	near(R.classes.scholar.buff, 0.2)
func test_formula_constants():
	eq(R.misc.level_mult, 2); eq(R.misc.atk_mult, 2); near(R.misc.damage_mult, 1.8); near(R.morale.factor_base, 0.6); eq(R.morale.factor_div, 250.0)
	eq(R.morale.waver_move, 1); eq(R.ai.hold_range, 4)
	near(R.flag.collapse_ratio, 0.5); eq(R.flag.ambush_turn, 5)
func test_number_types():
	near(R.terrain.g.def, 1.0)
	eq(typeof(R.terrain.g.def), TYPE_FLOAT); eq(typeof(R.morale.factor_div), TYPE_FLOAT)
	eq(typeof(R.terrain.g.heal), TYPE_FLOAT); eq(typeof(R.classes.foot.attack_terrain.g), TYPE_FLOAT)
	eq(typeof(R.classes.archer.counter), TYPE_FLOAT)
	eq(typeof(R.classes.foot.def), TYPE_INT); eq(typeof(R.classes.cavalry.move_cost.f), TYPE_INT); eq(typeof(R.terrain.g.cost), TYPE_INT)
func test_growth():
	var expected := {"exp_attack": 10, "exp_down": 30, "exp_buff": 10, "exp_goal": 50, "exp_level": 100, "troops_per_level": 20}
	eq(R.growth, expected)
	for key in expected:
		eq(typeof(R.growth[key]), TYPE_INT, key)

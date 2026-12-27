extends Node2D

# The battle screen. Rules state changes only through BattleState methods.

enum State {IDLE, SELECTED, MOVED, TARGET, ANIM, HIT_AND_RUN, ENEMY_PHASE, RESULT}

const MENU_POSITION := Vector2(476, 48)

var battle: BattleState
var state := State.IDLE
var selected: Unit

var map_view := MapView.new()
var cursor := Cursor.new()
var menu := ActionMenu.new()
var sprites := {}  # Unit -> UnitSprite

func _ready() -> void:
	battle = BattleState.load_battle(
		FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
		FileAccess.get_file_as_string("res://data/maps/chiyang.json"),
		RulesData.load_default(), randi())
	add_child(map_view)
	map_view.map_size = battle.map.size
	for u in battle.units:
		var sprite := UnitSprite.new()
		sprite.set_unit(u)
		map_view.layer.add_child(sprite)
		sprites[u] = sprite
	cursor.setup(map_view)
	map_view.layer.add_child(cursor)
	menu.position = MENU_POSITION
	add_child(menu)
	cursor.accepted.connect(_on_accept)
	cursor.cancelled.connect(_on_cancel)
	menu.chosen.connect(_on_menu)
	menu.cancelled.connect(_on_menu.bind("취소"))
	for u in battle.units:
		if u.is_leader and u.side == 0:
			cursor.jump(u.cell)

func _unhandled_input(event: InputEvent) -> void:
	if state == State.IDLE and event.is_action_pressed("end_turn"):
		get_viewport().set_input_as_handled()
		_end_turn()

func _on_accept(cell: Vector2i) -> void:
	match state:
		State.IDLE:
			var u := battle.unit_at(cell)
			if u != null and u.side == 0 and battle.phase == 0 and not u.acted:
				_select(u)
		State.SELECTED:
			if battle.move_range(selected).has(cell):
				await _move_selected(cell)
				_open_menu()
		State.TARGET:
			cursor.targets = []
			battle.attack(selected, battle.unit_at(cell))
			_sync()
			if battle.result == 0 and battle.hit_and_run_pending(selected):
				state = State.HIT_AND_RUN
				map_view.show_range(battle.move_range(selected))
				cursor.jump(selected.cell)
			else:
				_after_action()
		State.HIT_AND_RUN:
			if battle.move_range(selected).has(cell):
				await _move_selected(cell)
				_after_action()

func _on_cancel() -> void:
	match state:
		State.SELECTED:
			map_view.clear_range()
			state = State.IDLE
		State.TARGET:
			cursor.targets = []
			cursor.jump(selected.cell)
			_open_menu()
		State.HIT_AND_RUN:
			battle.finish(selected)
			_after_action()

func _select(u: Unit) -> void:
	selected = u
	state = State.SELECTED
	map_view.show_range(battle.move_range(u))

# Moves the selected unit in the rules, then walks its sprite there.
func _move_selected(to: Vector2i) -> void:
	var path := battle.map.path_to(selected, battle.units, to)
	battle.move(selected, to)
	map_view.clear_range()
	state = State.ANIM
	cursor.active = false
	if not path.is_empty():
		await sprites[selected].walk(path)
	cursor.active = true

func _attackable() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if selected.cls == "scholar":
		return cells
	for u in battle.units:
		if u.side != selected.side and u.alive() and not u.hidden \
				and battle.combat.can_attack(selected, u.cell, selected.cell):
			cells.append(u.cell)
	return cells

func _open_menu() -> void:
	state = State.MOVED
	cursor.active = false
	var options := ["대기", "취소"]
	if selected.cls == "scholar":
		options.push_front("격려")
	elif not _attackable().is_empty():
		options.push_front("공격")
	menu.open(options)

func _on_menu(option: String) -> void:
	cursor.active = true
	match option:
		"공격":
			state = State.TARGET
			cursor.targets = _attackable()
			cursor.jump(cursor.targets[0])
		"격려":
			battle.scholar_buff(selected)
			_after_action()
		"대기":
			battle.finish(selected)
			_after_action()
		"취소":
			if battle.cancel_move(selected):
				_sync()
				cursor.jump(selected.cell)
				_select(selected)
			else:
				_open_menu()

func _after_action() -> void:
	map_view.clear_range()
	state = State.IDLE
	_sync()
	if battle.result != 0:
		state = State.RESULT
	elif not battle.units.any(func(u: Unit): return u.side == 0 and u.alive() and not u.hidden and not u.acted):
		_end_turn()

func _end_turn() -> void:
	state = State.ENEMY_PHASE
	battle.end_phase()
	if battle.result == 0:
		EnemyAI.new().run_phase(battle)
		battle.end_phase()
	state = State.IDLE if battle.result == 0 else State.RESULT
	_sync()

func _sync() -> void:
	for u: Unit in sprites:
		sprites[u].refresh()
		sprites[u].set_dim(u.acted and u.side == battle.phase)

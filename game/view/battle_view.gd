extends Node2D

# The battle screen. Rules state changes only through BattleState methods.

signal conditions_closed

enum State {IDLE, SELECTED, MOVED, TARGET, ANIM, HIT_AND_RUN, ENEMY_PHASE, RESULT, NOTICE, MENU, TALK, SORTIE, ITEM_TARGET}

const MAP := "chiyang"  # the only map so far

const NOT_MOVABLE := "이동 가능한 유닛이 아닙니다"
const NOTICE_FRAMES := 180
const VICTORY_LINE := "승리하였습니다!"
const NO_ITEMS := "도구가 없습니다!"
const NOBODY_TO_USE_ON := "효과를 볼 장수가 없습니다"

var battle: BattleState
var state := State.IDLE:
	set(value):
		state = value
		hud.set_end_turn_enabled(value == State.IDLE)
		if value == State.MENU:
			cursor.active = false
var selected: Unit

var map_view := MapView.new()
var cursor := Cursor.new()
var hud := Hud.new()
var fx := Fx.new()
var notice := Notice.new()
var func_menu := FuncMenu.new()
var items_menu := ListMenu.new()  # what the selected unit carries
var _item := ""  # the one being used
var sortie: SortieView  # the first step of a new battle; null if there was none
var dialog := DialogBox.new()
var _before_talk := State.IDLE  # the state and cursor a talk gives back
var _cursor_before_talk := true
var battle_name := ""
var win := ""  # the scene after a victory
var no_scene_change := false  # tests set it to stay on this screen
var last_action := ""  # what the result screen's click did
var _info := {}  # the battle's data file
var _battle_json := ""
var _roster: Array[String] = []  # who sorties; empty until picked
var sprites := {}  # Unit -> UnitSprite
var _played := 0  # log events already shown
var _playing := false  # the panel and minimap wait for the effects

func _ready() -> void:
	add_to_group("dev_view")
	_battle_json = FileAccess.get_file_as_string("res://data/maps/%s.json" % MAP)
	_info = JSON.parse_string(_battle_json)
	battle_name = _info.name
	win = Game.pending_win if Game.pending_win != "" else "goguryeo_retreat"
	if _roster.is_empty() and not _restorable():
		_pick_roster()
	else:
		_start()

# The screen's nodes are parented only in _start(): freed before that, on the sortie screen, it
# takes them with it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for node in [map_view, cursor, hud, fx, notice, func_menu, items_menu, dialog]:
			if is_instance_valid(node) and node.get_parent() == null:
				node.free()

# The officers who go into the battle, from the sortie screen.
func begin(roster: Array[String]) -> void:
	_roster = roster.duplicate()
	if is_node_ready() and battle == null:
		_start()

# A new battle begins with the officers picked on the sortie screen.
func _pick_roster() -> void:
	state = State.SORTIE
	sortie = SortieView.new()
	add_child(sortie)
	var last := Game.last_roster
	Game.last_roster = []
	begin(await sortie.open(_info, Game.state, last))

# Builds the battle and its screen.
func _start() -> void:
	var restored := _load_battle(_battle_json)
	add_child(map_view)
	map_view.map_size = battle.map.size
	for u in battle.units:
		var sprite := UnitSprite.new()
		sprite.set_unit(u)
		map_view.layer.add_child(sprite)
		sprites[u] = sprite
	map_view.layer.move_child(map_view.marks, -1)  # above the units, below the cursor
	cursor.setup(map_view)
	map_view.layer.add_child(cursor)
	hud.setup(battle.rules)
	for id: String in _info.officer_lines:
		hud.faces[id] = Game.officers[id].face
	var lines: Dictionary = _info.officer_lines.duplicate()
	for entry: Dictionary in _info.units:
		if entry.has("face"):
			hud.faces[entry.id] = entry.face
		lines[entry.id] = entry
	for id: String in lines:
		if lines[id].has("thought"):
			hud.thoughts[id] = lines[id].thought
		if lines[id].has("retreat_line"):
			fx.retreat_lines[id] = lines[id].retreat_line
	for u in battle.units:
		if u.hidden:
			hud.unshown[u] = true
	add_child(hud)
	add_child(fx)
	add_child(notice)
	add_child(func_menu)
	add_child(items_menu)
	dialog.window = Rect2(MapView.ORIGIN, MapView.VIEW * MapView.CELL)
	add_child(dialog)  # last: it hears the mouse before the notice and the menu
	dialog.advanced.connect(fx.sound.bind("accept"))
	fx.talk_changed.connect(_on_talk_changed)
	func_menu.sound.connect(fx.sound)
	func_menu.fx = fx
	fx.setup(battle, map_view, cursor, hud, sprites, notice, dialog)
	hud.menu_accepted.connect(fx.sound.bind("accept"))
	items_menu.chosen.connect(_on_item_chosen)
	cursor.accepted.connect(_on_accept)
	cursor.cancelled.connect(_on_cancel)
	cursor.moved.connect(func(_cell: Vector2i): _refresh_hud())
	hud.end_turn_pressed.connect(_on_end_turn_pressed)
	hud.func_pressed.connect(_on_func_pressed)
	hud.unit_listed.connect(_on_unit_listed)
	fx.result_clicked.connect(after_result)
	hud.minimap_clicked.connect(_on_minimap_clicked)
	cursor.scrolled.connect(func(): hud.scroll_minimap(map_view.scroll))
	for u in battle.units:
		if u.is_leader and u.side == 0:
			cursor.jump(u.cell)
	cursor.stepped.connect(fx.sound.bind("cursor"))
	_sync()  # a restored battle has units that are down or have acted
	_fade_in(not restored)

# The saved battle Game holds, used up here, or a new one from the map. True if restored.
func _load_battle(battle_json: String) -> bool:
	var map_txt := FileAccess.get_file_as_string("res://data/maps/%s.txt" % MAP)
	var rules := RulesData.load_default()
	var saved: Dictionary = Game.battle_dict
	var restore := _restorable()
	Game.battle_dict = {}
	if restore:
		battle = BattleState.from_dict(saved.state, map_txt, rules, battle_json)
		battle.bag = Game.state.bag
		if battle.start_bag.is_empty():  # a save from before it was kept
			battle.start_bag = Game.state.bag.duplicate(true)
		return true
	battle = BattleState.load_battle(map_txt, battle_json, rules, randi(), Game.state.officer_records(), _roster)
	battle.bag = Game.state.bag
	battle.start_bag = Game.state.bag.duplicate(true)
	return false

func _restorable() -> bool:
	var saved: Dictionary = Game.battle_dict
	return BattleState.valid_dict(saved.get("state")) \
			and BattleState.known_units(saved.state, _battle_json)

# From black to the map; input stays locked until it is light.
func _fade_in(conditions_first: bool) -> void:
	state = State.ANIM
	cursor.active = false
	fx.black_out()
	await fx.fade(Fx.LEVELS.size() - 1, false)
	if conditions_first:
		await fx.talk(_info.get("start_talk", []))
		await start_conditions()
		state = State.ANIM
	await _announce_turn()
	cursor.active = true
	state = State.IDLE
	_refresh_hud()

func _unhandled_input(event: InputEvent) -> void:
	if battle == null:  # still picking who goes
		return
	if state == State.TALK and event.is_action_pressed("ui_accept"):  # the box takes the mouse itself
		get_viewport().set_input_as_handled()
		dialog.next()
	elif event.is_action_pressed("end_turn"):
		get_viewport().set_input_as_handled()
		_on_end_turn_pressed()

func _on_end_turn_pressed() -> void:
	if state == State.IDLE:
		fx.sound("accept")
		_ask_end_turn()

# The end turn question; the map is locked until it is answered.
func _ask_end_turn() -> void:
	state = State.NOTICE
	cursor.active = false
	_refresh_hud()
	if await hud.ask_end_turn():
		_end_turn()
		return
	cursor.active = true
	state = State.IDLE
	_refresh_hud()

func _on_talk_changed(on: bool) -> void:
	if on:
		_before_talk = state
		_cursor_before_talk = cursor.active
		state = State.TALK
		cursor.active = false
		cursor.visible = false
	else:
		state = _before_talk
		cursor.active = _cursor_before_talk
		cursor.visible = true

# The victory and defeat conditions until a click. The caller sets the state that follows.
func start_conditions() -> Signal:
	_show_conditions()
	return conditions_closed

func _show_conditions() -> void:
	state = State.NOTICE
	cursor.active = false
	_refresh_hud()
	var lines: Array[String] = [battle.victory_text, battle.defeat_text]
	hud.show_conditions(lines)
	await notice.wait(0)
	hud.show_conditions([] as Array[String])
	conditions_closed.emit()

# The 기능 menu, only from IDLE, so it is never opened over itself.
func _on_func_pressed() -> void:
	if state != State.IDLE:
		return
	fx.sound("accept")
	state = State.MENU
	_refresh_hud()
	func_menu.battle_save = {"map": MAP, "win": win, "state": battle.to_dict()}
	var choice: String = await func_menu.open(true)
	match choice:
		"loaded", "quit":
			return  # the scene is changing
		"conditions":
			await start_conditions()
	cursor.active = true
	state = State.IDLE
	_refresh_hud()
	if choice == "end_turn":
		_on_end_turn_pressed()

# The click on the result screen: on to the story, or the same battle from the start.
func after_result() -> void:
	if battle.result > 0:
		last_action = "goto " + win
		if not no_scene_change:
			Game.goto_scene(win)
	else:
		last_action = "restart"
		for officer: String in battle.start_bag:  # what the lost attempt used comes back
			if Game.state.bag.has(officer):
				Game.state.bag[officer].assign(battle.start_bag[officer])
		Game.last_roster.assign(battle.units.filter(
				func(u): return u.side == 0 and Game.officers.has(u.id)).map(func(u): return u.id))
		if not no_scene_change:
			Game.goto_battle(MAP, win)

# The developer menu's side of this screen; each command starts from the player's turn.
func dev_where() -> String:
	return "battle"

func dev_busy() -> bool:
	return state != State.IDLE

func dev_lock(on: bool) -> void:
	state = State.MENU if on else State.IDLE
	cursor.active = not on
	_refresh_hud()

func dev_refresh() -> void:
	pass  # this screen shows no gold

func dev_win() -> void:
	_dev_finish(1)

func dev_lose() -> void:
	_dev_finish(-1)

func _dev_finish(to: int) -> void:
	if state != State.IDLE:
		return
	battle.dev_finish(to)
	_sync()
	_show_result()

# Ends the player's turn and the enemy's with nobody on the enemy side acting.
func dev_skip_enemy() -> void:
	if state != State.IDLE:
		return
	selected = null
	_begin_animation()
	battle.end_phase()
	battle.end_phase()  # does nothing if the first one ended the battle
	await _dev_settle()

func dev_turn_limit() -> int:
	var limit := Conditions.turn_limit(battle.lose)
	if limit == 0:
		limit = Conditions.turn_limit(battle.win)
	return limit if limit > 0 else 99

func dev_goto_turn(turn: int) -> void:
	if state != State.IDLE:
		return
	_begin_animation()
	battle.dev_set_turn(turn)
	await _dev_settle()

func dev_full_troops() -> void:
	if state != State.IDLE:
		return
	battle.dev_full_troops()
	_sync()

# Shows what a developer command did to the rules, then gives the player the turn.
func _dev_settle() -> void:
	await _announce_turn()
	await _play_new()
	cursor.active = true
	state = State.IDLE
	_sync()
	if battle.result != 0:
		_show_result()

func _on_minimap_clicked(cell: Vector2i) -> void:
	if cursor.active:
		map_view.center(cell)
		hud.scroll_minimap(map_view.scroll)

# A click on the unit list: the camera glides to the unit, then it is as if it were picked there,
# except that an ally that has acted is only shown.
func _on_unit_listed(u: Unit) -> void:
	if battle.phase != 0 or state not in [State.IDLE, State.SELECTED]:
		return
	fx.sound("accept")
	map_view.clear_range()
	state = State.ANIM
	cursor.active = false
	_refresh_hud()
	await fx.glide(u.cell)
	cursor.jump(u.cell)
	if u.side != 0:
		_show_enemy(u)
	elif not u.acted:
		_select(u)
	else:
		cursor.active = true
		state = State.IDLE
		_refresh_hud()

func _on_accept(cell: Vector2i) -> void:
	match state:
		State.IDLE:
			var u := battle.unit_at(cell)
			if u == null:
				fx.sound("accept")
				_show_terrain(cell)
			elif u.side != 0:
				fx.sound("accept")
				_show_enemy(u)
			elif battle.phase == 0 and not u.acted:
				fx.sound("accept")
				_select(u)
		State.SELECTED:
			var u := battle.unit_at(cell)
			if u != null and u.side != 0:
				fx.sound("accept")
				_show_enemy(u)
			elif u != null and u != selected and not u.acted:
				fx.sound("accept")
				_select(u)
			elif battle.move_range(selected).has(cell):
				fx.sound("accept")
				await _move_selected(cell)
				if battle.result != 0:  # the move reached the goal
					_after_action()
				else:
					_open_menu()
		State.TARGET:
			var target := battle.unit_at(cell)
			fx.sound("accept")
			cursor.targets = []
			map_view.clear_range()
			_begin_animation()
			battle.attack(selected, target)
			await _play_new()
			cursor.active = true
			_sync()
			if battle.result == 0 and battle.hit_and_run_pending(selected):
				state = State.HIT_AND_RUN
				map_view.show_range(battle.move_range(selected), blocked_cells(selected))
				cursor.jump(selected.cell)
			else:
				_after_action()
		State.ITEM_TARGET:
			var target := battle.unit_at(cell)
			fx.sound("accept")
			cursor.targets = []
			map_view.clear_range()
			_begin_animation()
			var used := battle.use_item(selected, target, _item)
			await _play_new()
			cursor.active = true
			cursor.jump(selected.cell)
			if used.is_empty():  # nothing was used: the unit still has its action
				_open_menu()
			else:
				_after_action()
		State.HIT_AND_RUN:
			if battle.move_range(selected).has(cell):
				fx.sound("accept")
				await _move_selected(cell)
				_after_action()

func _on_cancel() -> void:
	match state:
		State.SELECTED:
			map_view.clear_range()
			state = State.IDLE
			_refresh_hud()
		State.TARGET:
			cursor.targets = []
			map_view.clear_range()
			cursor.jump(selected.cell)
			_open_menu()
		State.ITEM_TARGET:
			cursor.targets = []
			map_view.clear_range()
			cursor.jump(selected.cell)
			_choose_item()
		State.HIT_AND_RUN:
			battle.finish(selected)
			_after_action()

func _select(u: Unit) -> void:
	selected = u
	await _focus(u)
	cursor.active = true
	_show_moves()

func _show_moves() -> void:
	state = State.SELECTED
	map_view.show_range(battle.move_range(selected), blocked_cells(selected))
	_refresh_hud()

func blocked_cells(u: Unit) -> Array[Vector2i]:
	return battle.blocked_cells(u)

# With input locked: blinks the unit twice. The camera stays.
func _focus(u: Unit) -> void:
	map_view.clear_range()
	state = State.ANIM
	cursor.active = false
	_refresh_hud()
	await sprites[u].blink(2)

# An enemy's range with a message over it, then back to nothing selected.
func _show_enemy(u: Unit) -> void:
	selected = null
	await _focus(u)
	map_view.show_range(battle.move_range(u), blocked_cells(u))
	hud.show_message(NOT_MOVABLE, Rect2(map_view.cell_to_screen(u.cell), Vector2.ONE * MapView.CELL))
	await _hold_input(NOTICE_FRAMES)
	hud.show_message("")
	map_view.clear_range()

func _show_terrain(cell: Vector2i) -> void:
	hud.show_terrain_popup(map_view.cell_to_screen(cell), battle.map.terrain_at(cell), "")
	await _hold_input(0)
	hud.close_popup()

# Waits on the notice, then goes back to IDLE.
func _hold_input(frames: int) -> void:
	state = State.NOTICE
	cursor.active = false
	_refresh_hud()
	await notice.wait(frames)
	cursor.active = true
	state = State.IDLE
	_refresh_hud()

# Moves the selected unit in the rules, then walks its sprite there.
func _move_selected(to: Vector2i) -> void:
	_begin_animation()
	battle.move(selected, to)
	map_view.clear_range()
	await _play_new()
	cursor.active = true

# Call before changing the rules: locks input and keeps the sprites as they are.
func _begin_animation() -> void:
	state = State.ANIM
	cursor.active = false
	fx.hold()
	_refresh_hud()

# Shows the log events that have not been shown yet.
func _play_new() -> void:
	var events := battle.log.slice(_played)
	_played = battle.log.size()
	_playing = true
	await fx.play(events)
	_playing = false
	map_view.set_goals(_goal_cells())  # an event may have changed them, and a move's menu comes before _sync

func _attackable() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if selected.cls == "scholar":
		return cells
	for u in battle.units:
		if u.side != selected.side and u.alive() and not u.hidden \
				and battle.combat.can_attack(selected, u.cell, selected.cell):
			cells.append(u.cell)
	return cells

# Every cell the selected unit's attack reaches from where it stands.
func _attack_cells() -> Dictionary:
	var cells := {}
	for y in battle.map.size.y:
		for x in battle.map.size.x:
			var c := Vector2i(x, y)
			if battle.combat.can_attack(selected, c, selected.cell):
				cells[c] = true
	return cells

func _open_menu() -> void:
	state = State.MOVED
	cursor.active = false
	_refresh_hud()
	var option: String = await hud.open_menu(Hud.menu_options(selected.cls, not _attackable().is_empty()),
		map_view.cell_to_screen(selected.cell))
	cursor.active = true
	match option:
		"공격":
			state = State.TARGET
			cursor.targets = _attackable()
			map_view.show_range(_attack_cells())
			cursor.jump(cursor.targets[0])
		"격려":
			_begin_animation()
			battle.scholar_buff(selected)
			await _play_new()
			cursor.active = true
			_after_action()
		"도구":
			_choose_item()
		"대기":
			battle.finish(selected)
			_after_action()
		"취소":
			if battle.cancel_move(selected):
				_sync()
				cursor.jump(selected.cell)
				_show_moves()
			else:
				_open_menu()

# The list of what the selected unit carries, beside it; with nothing, a notice and the menu again.
func _choose_item() -> void:
	state = State.MOVED
	cursor.active = false
	_refresh_hud()
	var carried: Array = Game.state.bag.get(selected.officer, [])
	if carried.is_empty():
		state = State.NOTICE
		fx.sound("blocked")
		await fx.notice(NO_ITEMS, Fx.MESSAGE_FRAMES, selected)
		_open_menu()
		return
	var names: Array[String] = []
	for id: String in carried:
		names.append("%s %s" % [Game.items.consumables[id].name, Game.items.consumables[id].effect])
	var title := "%s의 도구" % selected.name
	items_menu.open(names, Vector2i.ZERO, [] as Array[int], title)  # to learn its size
	var at := Hud.menu_position(map_view.cell_to_screen(selected.cell), Vector2i(items_menu.box().size))
	items_menu.open(names, at, [] as Array[int], title)

# Then who gets it: the unit itself or an ally right beside that would gain by it, picked as an
# attack's target is.
func _on_item_chosen(index: int) -> void:
	if index < 0:
		_open_menu()
		return
	fx.sound("accept")
	_item = Game.state.bag[selected.officer][index]
	var cells := {}
	var targets: Array[Vector2i] = []
	for d: Vector2i in [Vector2i.ZERO] + BattleMap.DIRS:
		var c := selected.cell + d
		if not Rect2i(Vector2i.ZERO, battle.map.size).has_point(c):
			continue
		cells[c] = true
		var u := battle.unit_at(c)
		if u != null and u.side == selected.side and not battle.item_gain(u, _item).is_empty():
			targets.append(c)
	if targets.is_empty():  # the cursor would be free with no targets
		state = State.NOTICE
		fx.sound("blocked")
		await fx.notice(NOBODY_TO_USE_ON, Fx.MESSAGE_FRAMES, selected)
		_choose_item()
		return
	state = State.ITEM_TARGET
	cursor.active = true
	cursor.targets = targets
	map_view.show_range(cells)
	cursor.jump(targets[0])

func _after_action() -> void:
	map_view.clear_range()
	state = State.IDLE
	_sync()
	if battle.result != 0:
		_show_result()
	elif not battle.units.any(func(u: Unit): return u.side == 0 and u.alive() and not u.hidden and not u.acted):
		_ask_end_turn()

# The enemy phase, one unit at a time, then back to the player.
func _end_turn() -> void:
	var scroll := map_view.scroll
	var cell := cursor.cell
	selected = null
	_begin_animation()
	state = State.ENEMY_PHASE
	battle.end_phase()
	await _announce_turn()  # the top bar and banner first; the rest follows the effects
	await _play_new()
	_sync()
	if battle.result == 0:
		var ai := EnemyAI.new()
		for u in battle.units:
			if battle.result != 0:
				break
			if u.side != battle.phase or not u.alive() or u.hidden or u.acted:
				continue
			await _cursor_to(u.cell)
			await fx.wait(Fx.STEP_PAUSE)
			fx.hold()
			ai.act(battle, u)
			await _play_new()
			_sync()
			await fx.wait(Fx.STEP_PAUSE)
	if battle.result == 0:
		# The player's view at once, before the rules move on and the minimap would show it.
		cursor.jump(cell)
		map_view.scroll_by(scroll - map_view.scroll)
		hud.scroll_minimap(map_view.scroll)
		fx.hold()
		battle.end_phase()
		await _announce_turn()
		await _play_new()
	cursor.active = true
	state = State.IDLE
	_sync()
	if battle.result != 0:
		_show_result()

# Jumps cell by cell, across first, 2 frames a cell.
func _cursor_to(to: Vector2i) -> void:
	while cursor.cell != to:
		var step := Vector2i(signi(to.x - cursor.cell.x), 0)
		if step.x == 0:
			step.y = signi(to.y - cursor.cell.y)
		cursor.jump(cursor.cell + step)
		await fx.wait(2)

func _announce_turn() -> void:
	if battle.result != 0:
		return
	_show_top()
	await fx.notice(Fx.turn_line(battle.phase, battle.turn), Fx.MESSAGE_FRAMES)

func _show_result() -> void:
	state = State.RESULT
	cursor.active = false
	_refresh_hud()
	if battle.result > 0:
		_victory()
	else:
		_defeat()

static func gold_line(gold: int) -> String:
	return "금 %dG를 얻었습니다" % gold

# The talk and the windows of a victory, each passed by a click, then on to the story.
func _victory() -> void:
	await _result_talk(battle.win)
	hud.show_message(VICTORY_LINE, Rect2(), Hud.Y, true)
	await notice.wait(0)
	var gold := int(_info.get("reward_gold", 0))
	if gold > 0:
		Game.state.gold += gold
		fx.sound("coin")
		hud.show_message(gold_line(gold), Rect2(), Hud.W, true)
		await notice.wait(0)
	for u in battle.goal_bonus():
		await fx.level_up(u, 0)
	Game.state.take_officers(battle.officer_records())
	Game.state.set_flag("%s_flag_fell" % MAP, battle.flag_fallen[1])
	await fx.fade(Fx.LEVELS.size() - 1, true)
	after_result()

func _defeat() -> void:
	await _result_talk(battle.lose)
	fx.show_result(battle.result)

# What the condition that ended the battle has to say.
func _result_talk(cond: Dictionary) -> void:
	for leaf in Conditions.deciding(cond, battle):
		await fx.talk(leaf.get("talk", []))

func _sync() -> void:
	for u: Unit in sprites:
		sprites[u].refresh()
		sprites[u].set_dim(u.acted and u.side == battle.phase)
	map_view.set_goals(_goal_cells())
	_refresh_hud()

func _goal_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for leaf in Conditions.leaves(battle.win):
		if leaf.type == "reach":
			for c in leaf.cells:
				cells.append(Vector2i(int(c[0]), int(c[1])))
	return cells

# The panel follows the cursor.
func _refresh_hud() -> void:
	if _playing:
		return
	var u := battle.unit_at(cursor.cell)
	hud.show_unit(u)
	var targeting := state == State.TARGET and cursor.cell in cursor.targets
	hud.show_preview(battle.combat.preview(selected, u, battle.units, battle.turn) if targeting else {})
	_show_top()
	hud.draw_minimap(battle, map_view.scroll)

func _show_top() -> void:
	var limit := Conditions.turn_limit(battle.lose)
	if limit == 0:
		limit = Conditions.turn_limit(battle.win)
	hud.show_top(battle_name, battle.turn, limit, battle.phase)

class_name SceneView
extends Node2D

# A quarter view town or room: the floor, the props, the figures and walking among them.

signal arrived(c: Vector2i)  # the hero's walk ended at c

const HERO := "geunchogo"  # whose portrait the panel shows, in every scene
const FALLBACK := "hanseong_town"  # for a scene id without a file
const WALKABLE: Array[String] = ["dirt", "yard", "wood", "mat", "tent", "tent_inside"]  # floors; grass and field are not
const INDOOR: Array[String] = ["wood", "mat", "tent", "tent_inside"]
# The edge overlay for each side of a cell, by the neighbour on that side.
const EDGES := {"edge_ul": Vector2i.LEFT, "edge_ur": Vector2i.UP, "edge_dr": Vector2i.RIGHT,
		"edge_dl": Vector2i.DOWN}
const TILES := preload("res://assets/story/tiles.png")
const PROPS := preload("res://assets/story/props.png")
const UI := preload("res://assets/story/story_ui.png")
const TILE := Vector2(Iso.TILE_W, Iso.TILE_H)
const VIEW := Vector2i(FrameUi.WINDOW.size)
const MIDDLE := Rect2i(112, 88, 224, 176)  # of the window; the hero is followed out of it
const HEADROOM := 64  # above the back cells, for walls and pillars
const EDGE := 8  # the mouse this close to the window's edge pushes the view
const PUSH := 16
const PUSH_FRAMES := 8
const HELD_MULT := 2  # of the edge scrolling, once the left button has been held
const TAP_FRAMES := 12  # a press on an edge let go within this many physics frames is a click
const BACK := -2000  # z of the floor; keeps every prop and figure under the frame
const NOWHERE := Vector2i(-1, -1)
# What a figure that stands still is for, if it keeps no shop.
const ROLES: Array[String] = ["give", "move", "talk", "join", "guard", "event"]
const ONCE_ROLES: Array[String] = ["give", "move", "talk", "join", "event"]  # done once its "flag" is set
const LEAVING_ROLES: Array[String] = ["move", "join"]  # gone from the scene for good once done
const BAG_FULL := "도구가 모두 찼습니다. 정리한 뒤 다시 오십시오"
const ARROW_LIFT := 8  # an exit's arrow stands this far above its cell
const ARROW_FRAMES := 32  # bright and dimmed, in turn
# Commands before which a narration's picture stays up, so the scene behind does not flash by.
# A "picture" command's stays up before any of them, until "unpicture" or the end of the script.
const KEEPS_PICTURE: Array[String] = ["narrate", "say", "goto", "battle", "title"]
const LEAVES: Array[String] = ["goto", "battle", "title"]  # no window stays up through their fade
const ACTS: Array[String] = ["walk", "look", "show", "hide", "face"]  # their "who" must be a figure
const MOVES: Array[String] = ["walk", "hide", "show"]  # figures come and go: no window stays over them

var player: ActorSprite
var rng_seed: int = randi()  # for the residents' walks
var no_scene_change := false  # tests: only record where the scene would go
var last_goto := ""
var scroll := Vector2i.ZERO  # scene pixel at the window's top left
var grid: SceneGrid
var dialog := DialogBox.new()
var shop: ShopView
var notice := AskBox.new()  # the system's messages
# Where the mouse is on screen; tests replace it.
var mouse := func() -> Vector2: return get_viewport().get_mouse_position()
# Whether the left button is down; tests replace it.
var held := func() -> bool: return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

var _slots := TalkSlots.new()
var _data := {}
var _world := Node2D.new()
var _frame := FrameUi.new()
var _officers := OfficerView.new()
var _items := ItemsView.new()
var _func := FuncMenu.new()
var _fx := Fx.new()
var _tag := Cursors.NameTag.new()
var _glows: Array[Sprite2D] = []  # the outlines over the pictures of doors and exits
var _lit_prop := ""  # the prop kind under the mouse
var _lit_frames := 0
var _actors: Array[ActorSprite] = []
var _residents := {}  # ActorSprite -> {wander, pause}
var _doors := {}  # cell -> door or exit entry
var _arrows: Array[Sprite2D] = []  # over the exits
var _arrow_frames := 0
var _goal := NOWHERE  # of the hero's walk; NOWHERE once it is called off
var _talk_to: ActorSprite  # who the hero is walking to; stands still until then
var _menu_open := false
var _leaving := false
var _fading := false  # in; fading out is _leaving
var _following := false
var _tracked: ActorSprite  # a figure walking off, that the view stays with
var _talking := false  # a script or a conversation holds the scene
var _pinned := ""  # the image a "picture" command put up; "" if none
var _lines_said := {}  # ActorSprite -> how many of its lines were heard
var _push_wait := 0
var _held_frames := 0  # physics frames the left button has been down
var _tap := NOWHERE  # the cell of a press on an edge, until it is let go
var _tap_frames := 0
var _props_image: Image  # of PROPS, taken at the first click that needs it

var _tiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/tiles.json"))

func _init() -> void:
	_world.z_index = BACK
	_world.draw.connect(_draw_floor)
	add_child(_world)
	add_child(_frame)
	add_child(_tag)
	add_child(dialog)
	add_child(_officers)
	add_child(_items)
	add_child(_func)
	notice.z_index = 200  # above the scene and its frame
	add_child(notice)
	add_child(_fx)
	_fx.setup_screen()
	shop = ShopView.new(dialog, _fx)
	add_child(shop)
	shop.bought.connect(_show_info)
	dialog.advanced.connect(_fx.sound.bind("accept"))
	_func.sound.connect(_fx.sound)
	_func.fx = _fx
	_frame.button_pressed.connect(_on_button)

func _ready() -> void:
	add_to_group("dev_view")
	_start.call_deferred()

func _exit_tree() -> void:
	Cursors.set_kind("arrow")

# As the game's current scene, nobody else calls load_scene.
func _start() -> void:
	if not _data.is_empty() or _leaving:
		return
	_fx.black_out()
	_fading = true  # load_scene leaves the script for after the fade
	load_scene(Game.state.scene)
	if not _leaving:
		var script: Array = _once().get("script", _data.get("script", []))
		var first: Dictionary = ScriptRunner.new(script, Game.state.flags).current()
		if first.get("cmd", "") in ["narrate", "picture"]:
			dialog.show_picture(first.get("image", ""))  # fade in on the picture, not an empty window
		await _fx.fade(Fx.LEVELS.size() - 1, false)
		_fading = false
		_play()

static func read_scene(id: String) -> Dictionary:
	return SaveStore.read_json("res://data/scenes/%s.json" % id)

# The walkable cells of a scene: walkable floor without the props' footprints.
static func grid_for(d: Dictionary) -> SceneGrid:
	var size := _cell(d.get("size", [0, 0]))
	var blocked: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			if not _floor_at(d, Vector2i(x, y)) in WALKABLE:
				blocked.append(Vector2i(x, y))
	var props := _prop_sheet()
	for prop: Dictionary in d.get("props", []):
		for part in props.get(prop.kind, {}).get("footprint", []):
			blocked.append(_cell(prop.cell) + _cell(part))
	return SceneGrid.new(size, blocked)

# The scroll held inside the scene; a scene smaller than the window is centred.
static func clamp_scroll(at: Vector2i, bounds: Rect2i) -> Vector2i:
	var out := Vector2i.ZERO
	for axis in 2:
		var spare := bounds.size[axis] - VIEW[axis]
		out[axis] = bounds.position[axis] + (spare / 2 if spare < 0 else clampi(at[axis] - bounds.position[axis], 0, spare))
	return out

# One frame of following: toward the hero until it is back in the middle of the window.
static func follow_step(at: Vector2i, hero: Vector2i, step: Vector2i) -> Vector2i:
	var on_screen := hero - at
	var off := on_screen - on_screen.clamp(MIDDLE.position, MIDDLE.end)
	return at + off.clamp(-step, step)

# Which way a mouse at a screen position pushes the view.
static func push_dir(mouse: Vector2) -> Vector2i:
	var window := FrameUi.WINDOW
	if not window.has_point(mouse):
		return Vector2i.ZERO
	var at := mouse - window.position
	return Vector2i(int(at.x >= window.size.x - EDGE) - int(at.x < EDGE),
			int(at.y >= window.size.y - EDGE) - int(at.y < EDGE))

static func push_frames(fast: bool) -> int:
	return PUSH_FRAMES / (HELD_MULT if fast else 1)

func load_scene(id: String) -> void:
	var d := read_scene(id)
	if d.is_empty():
		Game.state.player_cell = Vector2i(-1, -1)
		id = FALLBACK
		d = read_scene(id)
		if d.is_empty():
			_leaving = true
			last_goto = "title"
			if not no_scene_change:
				Game.goto_title()
			return
	_data = d
	_slots.reset()
	dialog.clear()
	Game.state.scene = id
	Game.state.chapter = d.get("chapter", Game.state.chapter)
	Game.state.place = d.get("place", Game.state.place)
	Game.state.city = d.get("city", Game.state.city)  # a script may bring the story to another city
	grid = grid_for(d)
	for door: Dictionary in d.get("doors", []) + d.get("exits", []):
		_doors[_cell(door.cell)] = door
	_build_props()
	_build_actors()
	_build_arrows()
	_world.queue_redraw()
	var start := Vector2i.ZERO
	if player != null:
		start = Vector2i(player.position) - VIEW / 2
	scroll = clamp_scroll(start, _bounds())
	_place_world()
	_show_info()
	if not _fading:
		_play()

# The scene's "once" entry {"flag", "script"} while its flag is not set, else {}.
func _once() -> Dictionary:
	var once: Dictionary = _data.get("once", {})
	return {} if once.is_empty() or once.flag in Game.state.flags else once

# The scripts of entering the scene: the one that runs only once, then the usual one.
func _play() -> void:
	var once := _once()
	if not once.is_empty():
		await run_script(once.script)
		Game.state.set_flag(once.flag, true)
		if _leaving:
			return
	run_script(_data.get("script", []))

func _show_info() -> void:
	_frame.show_info(HERO, Game.officer_name(HERO), Game.state.gold, Game.state.levels.get(HERO, 1),
			Game.state.place, Game.state.chapter, _data.get("building", ""))

# Carries out the commands in turn; "free" or the end of the list hands the scene to the player.
func run_script(commands: Array) -> void:
	var runner := ScriptRunner.new(commands, Game.state.flags)
	_talking = true
	_pinned = ""
	dialog.keeps = true
	_stop_all()
	while not (runner.finished() or _leaving or runner.current().cmd == "free"):
		var command := runner.current()
		if command.cmd in LEAVES:
			_mark(null)
			dialog.close_windows()
		elif dialog.narrating() and _pinned == "" and not command.cmd in KEEPS_PICTURE:
			dialog.clear()
		elif command.cmd == "say" and dialog.narrating() and not dialog.has_picture():
			dialog.clear()  # words on black: the scene is back before the speaker scrolls in and hops
		elif command.cmd in MOVES and not dialog.has_picture():
			_mark(null)  # nothing covers the figures while they come and go
			dialog.close_windows()
		await _run_command(command)
		runner.done()
	_mark(null)
	dialog.keeps = false
	if not _leaving:
		dialog.clear()
	_talking = false

func actor(id: String) -> ActorSprite:
	for a in _actors:
		if a.id == id:
			return a
	return null

# Every figure, the hero included.
func actors() -> Array[ActorSprite]:
	return _actors

func busy() -> bool:
	return _menu_open or _leaving or _fading or _talking

# The developer menu's side of this screen.
func dev_where() -> String:
	return "scene"

func dev_busy() -> bool:
	return busy() or dialog.waiting()

func dev_lock(on: bool) -> void:
	_menu_open = on
	if on:
		_stop_all()
		_frame.unlight()

func dev_refresh() -> void:
	_show_info()

# The mouse marks figures and doors only while a click on them would be taken.
func hoverable() -> bool:
	return not (busy() or dialog.waiting() or (player != null and player.walking() and _doors.has(_goal)))

# The arrows over the ways out: [{"cell", "facing"}].
func exit_arrows() -> Array[Dictionary]:
	var arrows: Array[Dictionary] = []
	for exit: Dictionary in _data.get("exits", []):
		arrows.append({"cell": _cell(exit.cell), "facing": exit.facing})
	return arrows

# The door or exit entry at a cell, {} if none.
func door_at(c: Vector2i) -> Dictionary:
	return _doors.get(c, {})

func is_exit(door: Dictionary) -> bool:
	return _data.get("exits", []).has(door)

# The outline of a door's picture, null if it has none.
func glow(kind: String) -> Sprite2D:
	for g in _glows:
		if g.get_meta("glow") == kind:
			return g
	return null

func click_cell(c: Vector2i) -> void:
	if busy() or player == null:
		return
	var other := other_at(c)
	var to := c
	if other != null:
		other.stop_after_step()
		to = _beside(other.cell)
		if to == Vector2i(-1, -1):
			return
	elif not grid.walkable(c, _occupied(player)):
		return
	var path := grid.path(player.cell, to, _occupied(player))
	if path.is_empty() and to != player.cell:
		return
	if other != null:
		other.face_to(player.cell)
	_talk_to = other
	_goal = to
	_following = true
	player.walk(path)

# The ids of a scene's still figures that have neither a role nor a shop.
static func roles_ok(scene: Dictionary) -> Array[String]:
	var without: Array[String] = []
	for entry: Dictionary in scene.get("actors", []):
		if entry.get("still", true) and not entry.has("shop") and not entry.get("role", "") in ROLES:
			without.append(entry.id)
	return without

# The hero and a figure turn to each other, and it plays its role if that is still to be done;
# else it says its next line. A merchant then serves. A "move" waits until every line was heard.
func talk(who: ActorSprite) -> void:
	player.face_to(who.cell)
	who.face_to(player.cell)
	if who.data.get("role", "") in ONCE_ROLES and not who.data.flag in Game.state.flags \
			and (who.data.role != "move" or _lines_said.get(who, 0) >= who.data.get("lines", []).size()):
		await _play_role(who)
		return
	var line := next_line(who)
	var sells: bool = who.data.has("shop")
	if line.is_empty() and not sells:
		return
	_talking = true
	_stop_all()
	_slots.reset()  # a talk in passing is placed by where the speaker stands
	if not line.is_empty():
		await _say(who.id, player.id, line)
		_mark(null)
	if sells:
		await shop.run(who.data.shop, who.data.get("face", who.id))
	_talking = false

func _play_role(who: ActorSprite) -> void:
	var d := who.data
	_slots.reset()
	match d.role:
		"talk":
			await run_script(d.talk.map(func(t): return {"cmd": "say", "who": t.who,
					"to": who.id if t.who == player.id else player.id, "text": t.text}))
			Game.state.set_flag(d.flag, true)
		"event":
			Game.state.set_flag(d.flag, true)  # first: its script may save on the way out
			await run_script(d.script)
		_:  # give, move, join: one line, then the deed
			_talking = true
			_stop_all()
			await _say(who.id, player.id, d.line)
			_mark(null)
			match d.role:
				"give":
					var bag: Array = Game.state.bag[HERO]
					if bag.size() >= GameState.BAG_SIZE:
						dialog.release_right()  # the window takes the button's release
						await notice.tell(BAG_FULL)
					else:
						bag.append(d.item)
						Game.state.set_flag(d.flag, true)
						var got: String = Game.items.consumables[d.item].name
						_fx.sound("coin")
						dialog.release_right()
						await notice.tell("%s이 %s%s 받았습니다" % [Game.officer_name(HERO), got,
								ItemsView.object_particle(got)])
				"move":
					_tracked = who
					await _walk(who, _cell(d.to))
					_tracked = null
					if who.cell == _cell(d.to):  # else the way is shut: asked again, it tries again
						Game.state.set_flag(d.flag, true)
						_remove(who)
					await _show(player)  # back to the king
				"join":
					Game.state.join(d.officer, Game.items)
					Game.state.set_flag(d.flag, true)
					_remove(who)
			_talking = false

func _remove(a: ActorSprite) -> void:
	_actors.erase(a)
	a.queue_free()

# A figure's lines come one a talk, the last one over again; "" if it has none.
func next_line(who: ActorSprite) -> String:
	var lines: Array = who.data.get("lines", [])
	if lines.is_empty():
		return ""
	var i: int = _lines_said.get(who, 0)
	_lines_said[who] = i + 1
	return lines[mini(i, lines.size() - 1)]

static func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

static func _prop_sheet() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/props.json"))

static func _floor_at(d: Dictionary, c: Vector2i) -> String:
	return d.get("floor_keys", {}).get(d.floor[c.y][c.x], "")

static func _rect(a: Array) -> Rect2:
	return Rect2(a[0], a[1], a[2], a[3])

func _build_props() -> void:
	var sheet := _prop_sheet()
	var doorways := _doors.values().map(func(door): return door.get("prop", ""))
	for prop: Dictionary in _data.get("props", []):
		var front := 0  # z of the nearest piece
		# Each cell of a prop is its own piece, so figures sort in front of or behind it.
		for part: Dictionary in sheet.get(prop.kind, {}).get("parts", []):
			var c := _cell(prop.cell) + _cell(part.cell)
			var piece := Sprite2D.new()
			piece.set_meta("kind", prop.kind)
			piece.texture = PROPS
			piece.region_enabled = true
			piece.region_rect = _rect(part.rect)
			piece.centered = false
			piece.offset = -Vector2(_cell(part.anchor))
			piece.position = Iso.to_px(c)
			piece.z_index = ActorSprite.order(c)
			front = maxi(front, piece.z_index)
			_world.add_child(piece)
		if prop.kind in doorways:
			_add_glow(prop, sheet[prop.kind], front)

# One outline around the whole picture: the pieces' own would show where they are cut.
func _add_glow(prop: Dictionary, art: Dictionary, z: int) -> void:
	var g := Sprite2D.new()
	g.set_meta("glow", prop.kind)
	g.texture = ActorSprite.outline(PROPS, _rect(art.rect))
	g.centered = false
	g.offset = -Vector2(_cell(art.anchor)) - Vector2.ONE
	g.position = Iso.to_px(_cell(prop.cell))
	g.z_index = z
	g.visible = false
	_world.add_child(g)
	_glows.append(g)

func _build_arrows() -> void:
	var rects: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json"))
	for arrow in exit_arrows():
		var s := Sprite2D.new()
		s.texture = UI
		s.region_enabled = true
		s.region_rect = _rect(rects["exit_" + arrow.facing])
		s.position = Iso.to_px(arrow.cell) - Vector2i(0, ARROW_LIFT)
		s.z_index = ActorSprite.order(arrow.cell)
		_world.add_child(s)
		_arrows.append(s)

# Stands a hero who comes in or out by a door: outward before the door, inward before the way out.
func _face_from_way() -> void:
	for door: Dictionary in _data.get("doors", []):
		if door.has("facing") and player.cell == _cell(door.cell) + Iso.ahead(door.facing):
			player.facing = door.facing
	for exit: Dictionary in _data.get("exits", []):
		if exit.has("facing") and player.cell == _cell(exit.cell) - Iso.ahead(exit.facing):
			player.facing = Iso.facing(_cell(exit.cell), player.cell)

func _build_actors() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for entry: Dictionary in _data.get("actors", []):
		if entry.get("role", "") in LEAVING_ROLES and entry.flag in Game.state.flags:
			continue
		# "after": {"flag", "cell", "facing"} is where the figure stands once the flag is set.
		if entry.has("after") and entry.after.flag in Game.state.flags:
			entry = entry.duplicate()  # only the place: "flag" stays the role's own
			entry.cell = entry.after.cell
			entry.facing = entry.after.get("facing", entry.get("facing", "dr"))
		var a := _add_actor(entry, entry.sprite)
		a.visible = not entry.get("hidden", false)  # until a "show"
		if not entry.get("still", true):
			var z: Array = entry.zone
			a.slow = true
			var wander := Wander.new(Rect2i(z[0], z[1], z[2], z[3]), rng)
			_residents[a] = {"wander": wander, "pause": wander.pause_frames()}
	if not _data.has("player"):
		return
	var hero: Dictionary = _data.player
	player = _add_actor(hero, hero.get("sprite", hero.id))
	var saved := Game.state.player_cell
	# A hero seated on a chair, a blocked cell, stays there whatever the save says.
	if grid.walkable(player.cell) and grid.walkable(saved) and _actors.all(
			func(a): return a == player or a in _residents or a.cell != saved):
		player.place(saved)
	Game.state.player_cell = player.cell
	_face_from_way()
	# A resident starting where the hero was saved makes room.
	for a: ActorSprite in _residents:
		if a.cell == player.cell:
			var free := _beside(a.cell)
			if free != Vector2i(-1, -1):
				a.place(free)
	player.stepped.connect(func(): Game.state.player_cell = player.cell)
	player.walked.connect(_on_player_walked)

func _add_actor(entry: Dictionary, sprite: String) -> ActorSprite:
	var a := ActorSprite.new()
	a.id = entry.id
	a.data = entry
	a.setup(sprite, _cell(entry.cell), entry.get("facing", "dr"))
	a.can_enter = _can_enter.bind(a)
	_actors.append(a)
	_world.add_child(a)
	return a

# The cells the other figures hold.
func _occupied(mover: ActorSprite) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for a in _actors:
		if a != mover:
			cells.append(a.cell)
	return cells

# Where residents may not go: doors, exits and where the hero is heading.
func _forbidden() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	cells.assign(_doors.keys())
	if player != null and player.walking():
		cells.append(_goal)
	return cells

func _can_enter(c: Vector2i, a: ActorSprite) -> bool:
	return grid.walkable(c, _occupied(a)) and not (a in _residents and c in _forbidden())

# The figure on a cell, the hero aside.
func other_at(c: Vector2i) -> ActorSprite:
	for a in _actors:
		if a != player and a.cell == c:
			return a
	return null

# The free cell next to c that the hero reaches soonest (its own if already there), or (-1, -1).
func _beside(c: Vector2i) -> Vector2i:
	if player != null and (player.cell - c).length_squared() == 1:
		return player.cell
	var best := Vector2i(-1, -1)
	var best_length := 0
	for d in SceneGrid.DIRS:
		var next := c + d
		if not grid.walkable(next, _occupied(player)):
			continue
		var length := 0 if player == null else grid.path(player.cell, next, _occupied(player)).size()
		if (player == null or length > 0) and (best == Vector2i(-1, -1) or length < best_length):
			best = next
			best_length = length
	return best

func _on_player_walked() -> void:
	if _leaving:
		return
	if _goal == NOWHERE:  # stopped by a menu: no door, no talk
		arrived.emit(player.cell)
		return
	if player.cell != _goal:  # somebody got in the way
		var path := grid.path(player.cell, _goal, _occupied(player))
		if not path.is_empty():
			player.walk(path)
			return
		_goal = player.cell
		_talk_to = null
		arrived.emit(player.cell)
		return
	var who := _talk_to
	_talk_to = null
	if who != null:
		talk(who)
	elif _doors.has(player.cell):
		_enter(_doors[player.cell])
	arrived.emit(player.cell)  # last: a listener sees what the arrival started

func _enter(door: Dictionary) -> void:
	if door.to == Game.WORLD:
		_leave(door.to, Game.goto_world)
	else:
		_leave(door.to, Game.goto_scene.bind(door.to, _cell(door.at) if door.has("at") else null))

# Fades out and changes the scene. The scene stays locked from here on.
func _leave(to: String, change: Callable) -> void:
	_leaving = true
	_stop_all()
	_fx.sound("accept")
	await _fx.fade(Fx.LEVELS.size() - 1, true)
	last_goto = to
	if not no_scene_change:
		change.call()

func _run_command(c: Dictionary) -> void:
	# A figure that moved off or joined on an earlier visit is not there any more.
	if c.cmd in ACTS and actor(c.who) == null:
		push_warning("no figure %s to %s" % [c.who, c.cmd])
		return
	match c.cmd:
		"narrate":
			_mark(null)
			if c.get("over", false):  # over the scene, not on black
				await dialog.tell(c.text)
			else:
				await dialog.narrate(c.get("image", _pinned), c.text)
		"picture":
			_pinned = c.image
			dialog.show_picture(_pinned)
		"unpicture":
			_pinned = ""
			dialog.clear()
		"say":
			await _say(c.who, c.get("to"), c.text, c.get("box", ""), c)
		"walk":
			if c.get("wait", true):
				await _walk(actor(c.who), _cell(c.to))
			else:  # the next command starts while this figure is still on its way
				_walk(actor(c.who), _cell(c.to))
		"look":
			await _show(actor(c.who))
		"show":  # comes into the scene, such as into the tent
			actor(c.who).visible = true
		"hide":  # gone from the scene, such as out of the tent
			actor(c.who).visible = false
		"face":
			var other := actor(c.to)
			if other != null:
				actor(c.who).face_to(other.cell)
			elif ActorSprite.COLUMNS.has(c.to):
				actor(c.who).facing = c.to
			else:
				push_warning("no figure %s to face" % c.to)
		"wait":
			for i in int(c.frames):
				await get_tree().physics_frame
		"open":
			Game.state.open_cities.assign(c.cities)
		"goto":
			_enter({"to": c.scene})
		"battle":
			await _to_battle(c.map, c.win)
		"title":
			_leave("title", Game.goto_title)
		_:
			push_error("unknown script command: %s" % c.cmd)

# Where the army has a way to march, the city map shows it and offers the save there.
func _to_battle(map: String, win: String) -> void:
	if not Game.march_of(map).is_empty():
		await _leave("march " + map, Game.goto_march.bind(map, win))
		return
	_leaving = true  # locked while it asks
	_stop_all()
	await _func.offer_save({"map": map, "win": win, "sortie": true})
	await _leave("battle " + map, Game.goto_battle.bind(map, win))

# A speaker without a figure in the scene, such as a voice, speaks from the bottom, with the "face"
# and "name" `voice` gives, if any. `to` is the listener's id or null; `box` is "top", "bottom" or ""
# to choose by the speakers.
func _say(who: String, to: Variant, text: String, box := "", voice := {}) -> void:
	var speaker := actor(who)
	var face: String = voice.get("face", "")
	var speaker_name: String = voice.get("name", "")
	var speaker_y := -1
	var tail_x := -1
	var goes_on := speaker != null and speaker.speaking  # the line before was theirs too
	var hidden := dialog.has_picture()  # the figures are behind it: no scroll, hop or tail
	_mark(speaker)
	if speaker != null:
		var listener := actor(to) if to is String else null
		if listener != null:
			speaker.face_to(listener.cell)
			listener.face_to(speaker.cell)
		if not hidden:
			await _show(speaker)
			if not (goes_on or dialog.fast):
				await speaker.hop()
			tail_x = _tail_x(speaker)
		face = speaker.data.get("face", who)
		speaker_name = speaker.data.get("name", Game.officer_name(who))
		speaker_y = int(speaker.position.y) - scroll.y
	var slot := _slots.slot_for(who, speaker_y, int(FrameUi.WINDOW.size.y), box, hidden)
	var passed := dialog.say(face, speaker_name, text, slot, tail_x)
	dialog.box(slot).figure = null if hidden else speaker
	await passed

# Only this figure wears the speaking marker; null for none.
func _mark(speaker: ActorSprite) -> void:
	for a in _actors:
		a.speaking = a == speaker

# A window that stays up keeps its tail on its figure, through walks and scrolls.
func _aim_tails() -> void:
	for slot in 2:
		var window := dialog.box(slot)
		if not window.visible or window.figure == null:
			continue
		var x := _tail_x(window.figure)
		if x != window.tail_x:
			window.tail_x = x
			window.queue_redraw()

# A figure's x inside the window, -1 if there is none or it is out of sight.
func _tail_x(a: ActorSprite) -> int:
	if a == null or not a.visible or not Rect2(Vector2(scroll), Vector2(VIEW)).has_point(a.position):
		return -1
	return int(a.position.x) - scroll.x

# Moves the view to a figure that is not wholly in the window.
func _show(a: ActorSprite) -> void:
	if Rect2(Vector2(scroll), Vector2(VIEW)).encloses(a.hit_rect()):
		return
	_following = false
	while true:
		var next := clamp_scroll(follow_step(scroll, Vector2i(a.position), Game.iso_step()), _bounds())
		if next == scroll:
			return
		scroll = next
		_place_world()
		await get_tree().physics_frame

# Walks a figure to a cell and waits; gives up where the way is shut.
func _walk(a: ActorSprite, to: Vector2i) -> void:
	_following = _following or a == player
	while a.cell != to or a.walking():
		var from := a.cell
		var path := grid.path(a.cell, to, _occupied(a))
		if path.is_empty() and a.cell != to:
			return
		await a.walk(path)
		if a.cell == from and a.cell != to:
			return

# Every figure stops at the end of its step and the hero's errand is dropped.
func _stop_all() -> void:
	for a in _actors:
		a.stop_after_step()
	_talk_to = null
	_goal = NOWHERE
	if player != null:
		Game.state.player_cell = player.cell

func _on_button(which: String) -> void:
	if busy():
		return
	_menu_open = true
	_stop_all()
	var result := ""
	match which:
		"장수":
			await _officers.open(Game.state.officers)  # to look at only
		"도구":
			await _items.open(Game.state)
		"저장":
			result = await _func.open_save()
		"시스템":
			result = await _func.open_system()
	if result in ["loaded", "quit"]:
		return  # the scene is changing: stay locked
	_menu_open = false

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not event.pressed:
		if _tap != NOWHERE and _tap_frames <= TAP_FRAMES:
			click_cell(_tap)
		_tap = NOWHERE
		return
	_tap = NOWHERE
	for a in _actors:  # the words wait for the hop: a click brings them at once, from anywhere
		if a.hopping():
			get_viewport().set_input_as_handled()
			a.end_hop()
			return
	if not FrameUi.WINDOW.has_point(event.position):
		return
	get_viewport().set_input_as_handled()
	var way := push_dir(event.position)
	# On an edge the view can go past, a press may be held for speed: it clicks on release, if soon.
	if way != Vector2i.ZERO and clamp_scroll(scroll + way, _bounds()) != scroll \
			and not (player != null and player.walking()):
		_tap = cell_at(event.position)
		_tap_frames = 0
		return
	click_cell(cell_at(event.position))

# The cell a click at a screen position means: a figure's own, else that of a door whose picture
# is clicked, else the floor's.
func cell_at(pos: Vector2) -> Vector2i:
	var at := pos - FrameUi.WINDOW.position + Vector2(scroll)
	var hit: ActorSprite = null
	for a in _actors:
		if a != player and a.hit_rect().has_point(at) and (hit == null or a.z_index > hit.z_index):
			hit = a
	if hit != null:
		return hit.cell
	for arrow in _arrows:
		if arrow.get_rect().has_point(at - arrow.position):
			return Iso.to_cell(Vector2i(arrow.position) + Vector2i(0, ARROW_LIFT))
	var floor_cell := Iso.to_cell(Vector2i(at.floor()))
	if _doors.has(floor_cell):
		return floor_cell
	for c: Vector2i in _doors:
		if _doors[c].has("prop") and _on_prop(_doors[c].prop, at):
			return c
	return floor_cell

# Whether a scene pixel is on an opaque pixel of a prop of this kind.
func _on_prop(kind: String, at: Vector2) -> bool:
	if _props_image == null:
		_props_image = PROPS.get_image()
	for node in _world.get_children():
		var piece := node as Sprite2D
		if piece == null or piece.get_meta("kind", "") != kind:
			continue
		var local := Vector2i((at - piece.position - piece.offset).floor())
		if Rect2i(Vector2i.ZERO, Vector2i(piece.region_rect.size)).has_point(local) \
				and _props_image.get_pixelv(Vector2i(piece.region_rect.position) + local).a > 0:
			return true
	return false

func _physics_process(_delta: float) -> void:
	_held_frames = _held_frames + 1 if held.call() else 0
	_tap_frames += 1
	if grid == null:
		return
	_frame.set_enabled(not dev_busy())
	if not busy():
		_wander()
		_push()
	_blink_arrows()
	_follow()
	_place_world()
	_aim_tails()
	_point()

func _blink_arrows() -> void:
	_arrow_frames += 1
	var shade := Color.WHITE if _arrow_frames / ARROW_FRAMES % 2 == 0 else Color(0.7, 0.7, 0.7)
	for arrow in _arrows:
		arrow.modulate = shade

# The pointer, the blinking and the name tag, for what is under the mouse this frame.
func _point() -> void:
	var pos: Vector2 = mouse.call()
	var on := Hover.at(self, pos)
	for a in _actors:
		a.highlight = a == on.target
	var target := on.target as Sprite2D
	var kind: String = "" if target == null else target.get_meta("glow")
	_lit_frames = _lit_frames + 1 if kind == _lit_prop else 0
	_lit_prop = kind
	for g in _glows:
		g.visible = g.get_meta("glow") == kind and ActorSprite.lit(_lit_frames)
	if on.name == "":
		_tag.visible = false
	else:
		_tag.show_over(on.name, _head(on, pos), FrameUi.WINDOW)
	var listing := shop.counter.is_open() or not (shop.list.lines.is_empty() and _func.list.lines.is_empty() and not _officers.visible and not _items.visible)
	if dialog.waiting() and not listing:
		Cursors.set_kind("next" if dialog.finished_page() else "arrow")
	else:
		Cursors.set_kind("arrow" if on.kind == "" else "hand")

# The middle of the top of a hovered thing, on screen: a figure's picture, a door's, or else the
# cell's mark on the floor.
func _head(on: Dictionary, pos: Vector2) -> Vector2:
	var at: Vector2
	if on.target is ActorSprite:
		at = on.target.position - Vector2(0, ActorSprite.FEET.y)
	elif on.target != null:
		var g: Sprite2D = on.target
		at = g.position + g.offset + Vector2(g.texture.get_width() / 2, 1)
	else:
		at = Vector2(Iso.to_px(cell_at(pos))) - Vector2(0, Iso.TILE_H / 2)
	return at + FrameUi.WINDOW.position - Vector2(scroll)

func _wander() -> void:
	for a: ActorSprite in _residents:
		var state: Dictionary = _residents[a]
		if a.walking() or a == _talk_to:
			continue
		state.pause -= 1
		if state.pause > 0:
			continue
		var occupied := _occupied(a)
		var to: Vector2i = state.wander.next_target(a.cell, grid, occupied, _forbidden())
		state.pause = state.wander.pause_frames()
		if to != a.cell:
			a.walk(grid.path(a.cell, to, occupied))

func _push() -> void:
	_push_wait = maxi(_push_wait - 1, 0)
	if _push_wait > 0 or (player != null and player.walking()):
		return
	var way := push_dir(mouse.call())
	if way != Vector2i.ZERO:
		scroll = clamp_scroll(scroll + way * PUSH, _bounds())
		_following = false
		_push_wait = push_frames(_held_frames > TAP_FRAMES)

func _follow() -> void:
	if _tracked != null:
		scroll = clamp_scroll(follow_step(scroll, Vector2i(_tracked.position), Game.iso_step()), _bounds())
		return
	if not _following or player == null:
		return
	var next := clamp_scroll(follow_step(scroll, Vector2i(player.position), Game.iso_step()), _bounds())
	if next == scroll and not player.walking():
		_following = false
	scroll = next

# The scene's extent in scene pixels.
func _bounds() -> Rect2i:
	var s := grid.size
	return Rect2i(-s.y * Iso.TILE_W / 2, -Iso.TILE_H / 2 - HEADROOM,
			(s.x + s.y) * Iso.TILE_W / 2, (s.x + s.y) * Iso.TILE_H / 2 + HEADROOM)

func _place_world() -> void:
	_world.position = FrameUi.WINDOW.position - Vector2(scroll)

func _draw_floor() -> void:
	if grid == null:
		return
	for y in grid.size.y:
		for x in grid.size.x:
			var c := Vector2i(x, y)
			var kind := _floor_at(_data, c)
			if not _tiles.has(kind):
				continue
			_draw_tile(c, kind)
			if not kind in WALKABLE or not grid.walkable(c):
				continue
			# Where the way ends. Indoors the furniture speaks for itself; its grassy edge would not fit.
			for edge: String in EDGES:
				var next: Vector2i = c + EDGES[edge]
				if not grid.walkable(next) \
						and not (kind in INDOOR and Rect2i(Vector2i.ZERO, grid.size).has_point(next)):
					_draw_tile(c, edge)
func _draw_tile(c: Vector2i, key: String) -> void:
	_world.draw_texture_rect_region(TILES, Rect2(Vector2(Iso.to_px(c)) - TILE / 2, TILE),
			Rect2(Vector2(_tiles[key] * TILE.x, 0), TILE))

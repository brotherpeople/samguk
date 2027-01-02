class_name WorldView
extends Node2D

# The city travel map: the region of the hero's city under the story frame, its cities and the roads
# between them. Before a battle with a march it only shows the army going, then leaves for it.

signal arrived(id: String)  # the hero is in city `id` and the screen has gone dark
signal marched  # the army of march() is where it was going

const CITIES := preload("res://assets/story/cities.png")  # plain castle, ringed castle
const CITIES_DIM := preload("res://assets/story/cities_dim_.png")
const CASTLE := Vector2(16, 16)
const RINGED := Rect2(Vector2(16, 0), CASTLE)  # in CITIES
const CASTLE_AT := Vector2(8, 12)  # the city's position within its picture
const NAME_DROP := 4  # from the city's position down to its name
const NAME_DIM := Color(102 / 255.0, 95 / 255.0, 82 / 255.0)  # w at 0.4
const ROAD := Color("bbaa99")  # h
const NATIONS := {"goguryeo": Hud.RED, "silla": Hud.C, "gaya": Hud.BLUE}
const HERO := "geunchogo"
const HERO_FRAMES := 8  # per walk frame
const SOLDIER := "soldier"  # the men behind him on a march
const SOLDIERS := 2
const RANK := Vector2i(16, 8)  # from one of the file to the next

var map_id: String  # which region, from the hero's city
var map: WorldMap
var mouse := func() -> Vector2: return get_viewport().get_mouse_position()  # tests replace it
var held := func() -> bool: return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)  # likewise
var no_scene_change := false  # tests: only record where the scene would go
var last_goto := ""
var scroll := Vector2i.ZERO  # map pixel at the window's top left
var hero_at: Vector2i  # his feet, in map pixels

var _map := Node2D.new()  # moves with the scroll; children: enemy shade, marks, hero
var _marks := Node2D.new()
var _hero := Node2D.new()
var _ring := Sprite2D.new()  # the outline that blinks over the hovered castle, above the hero
var _tag := Cursors.NameTag.new()
var _art: Texture2D  # the region's picture
var _frame := FrameUi.new()
var _officers := OfficerView.new()
var _items := ItemsView.new()
var _func := FuncMenu.new()
var _fx := Fx.new()
var _path: Array[Vector2i] = []  # one position per frame
var _to := ""  # the city the hero walks to
var _army := false  # he leads an army: march() and not a walk of the player's
var _pending := {}  # Game.march, taken over
var _facing := "dr"
var _walked := 0  # frames, for the two walk frames
var _hover := ""
var _lit_frames := 0  # since the mouse came to _hover
var _menu_open := false
var _fading := false  # in; fading out is _leaving
var _leaving := false
var _push_wait := 0
var _held_frames := 0  # physics frames the left button has been down
var _tap := ""  # the city of a press on an edge, until it is let go
var _tap_frames := 0
var _rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/people.json"))

func _init() -> void:
	_map.z_index = SceneView.BACK
	_map.draw.connect(func(): _map.draw_texture(_art, Vector2.ZERO))
	_marks.draw.connect(_draw_marks)
	_hero.draw.connect(_draw_hero)
	_map.add_child(_marks)
	_map.add_child(_hero)
	_ring.texture = ActorSprite.outline(CITIES, RINGED)
	_ring.centered = false
	_ring.visible = false
	_map.add_child(_ring)
	add_child(_map)
	add_child(_frame)
	add_child(_tag)
	add_child(_officers)
	add_child(_items)
	add_child(_func)
	_func.sound.connect(_fx.sound)
	_func.fx = _fx
	add_child(_fx)
	_fx.setup_screen()
	_frame.button_pressed.connect(_on_button)

func _ready() -> void:
	add_to_group("dev_view")
	_pending = Game.march
	Game.march = {}
	var at: String = _pending.get("from", Game.state.city)
	_load_map(at)
	if not map.cities.has(at):
		at = "hanseong"
		Game.state.city = at
	_leaving = not _pending.is_empty()  # a march takes no orders
	_put_hero(Vector2i(_point(map.cities[at].pos)))
	scroll = _clamp(hero_at - SceneView.VIEW / 2)
	_place_map()
	dev_refresh()
	_start.call_deferred()

# The developer menu's side of this screen.
func dev_where() -> String:
	return "world"

func dev_busy() -> bool:
	return busy()

func dev_lock(on: bool) -> void:
	_menu_open = on
	if on:
		_frame.unlight()

func dev_refresh() -> void:
	_frame.show_info(HERO, Game.officer_name(HERO), Game.state.gold, Game.state.levels.get(HERO, 1),
			Game.state.place, Game.state.chapter, "")

func _exit_tree() -> void:
	Cursors.set_kind("arrow")

# The picture and data of the city's region, with the enemy's land darkened.
func _load_map(city: String) -> void:
	map_id = WorldMap.map_of(city)
	map = WorldMap.load(FileAccess.get_file_as_string("res://data/world/%s.json" % map_id))
	_art = load("res://assets/story/world_%s.png" % map_id)
	var dark: Texture2D = load("res://assets/story/world_%s_dark_.png" % map_id)
	for t: Dictionary in map.territories:
		if t.kind == "enemy":
			var shade := Polygon2D.new()
			shade.polygon = PackedVector2Array(t.polygon.map(_point))
			shade.uv = shade.polygon
			shade.texture = dark
			_map.add_child(shade)
			_map.move_child(shade, _marks.get_index())

# The fade is only as the game's current scene; a test drives the map as soon as it is added.
func _start() -> void:
	if get_tree().current_scene == self:
		_fading = true
		_fx.black_out()
		await _fx.fade(Fx.LEVELS.size() - 1, false)
		_fading = false
	if not _pending.is_empty():
		_march_to_battle()

# Marches the army, offers the save at its goal and leaves for the battle.
func _march_to_battle() -> void:
	await march(_pending.from, _pending.to)
	Game.state.city = _pending.to
	await _func.offer_save({"map": _pending.map, "win": _pending.win, "sortie": true})
	_fx.sound("accept")
	await _fx.fade(Fx.LEVELS.size() - 1, true)
	last_goto = "battle " + _pending.map
	if not no_scene_change:
		Game.goto_battle(_pending.map, _pending.win)

# An army goes along the road from one city of this map to another; await the returned signal.
func march(from: String, to: String) -> Signal:
	_army = true
	_to = to
	_put_hero(Vector2i(_point(map.cities[from].pos)))
	scroll = _clamp(hero_at - SceneView.VIEW / 2)
	_path = map.walk_points(from, to, Game.move_px())
	_marks.queue_redraw()
	if _path.is_empty():  # no road: they are there at once
		_put_hero(Vector2i(_point(map.cities[to].pos)))
		marched.emit.call_deferred()
	return marched

func busy() -> bool:
	return _menu_open or _fading or _leaving or not _path.is_empty()

# Open, and joined to the hero's city by a road; his own city counts.
func reachable(id: String) -> bool:
	return id == Game.state.city or map.can_go(Game.state.city, id, Game.state.open_cities)

func click_city(id: String) -> void:
	if busy():
		return
	if not reachable(id):
		_fx.sound("blocked")
		return
	_fx.sound("accept")
	if id == Game.state.city:
		_enter(id)
		return
	_to = id
	_path = map.walk_points(Game.state.city, id, Game.move_px())
	_marks.queue_redraw()

# The city whose castle, name or figure is at a screen position, or "".
func city_at(pos: Vector2) -> String:
	if not FrameUi.WINDOW.has_point(pos):
		return ""
	var at := pos - FrameUi.WINDOW.position + Vector2(scroll)
	for id: String in map.cities:
		var p := _point(map.cities[id].pos)
		if Rect2(p - CASTLE_AT, CASTLE).has_point(at) or _name_rect(id).has_point(at) \
				or (id == Game.state.city and Rect2(p - ActorSprite.FEET, ActorSprite.SIZE).has_point(at)):
			return id
	return ""

func _enter(id: String) -> void:
	_leaving = true
	Game.state.city = id
	await _fx.fade(Fx.LEVELS.size() - 1, true)
	last_goto = map.cities[id].scene
	if not no_scene_change:
		var city: Dictionary = map.cities[id]  # "at": the cell by its gate, coming from the road
		Game.goto_scene(last_goto, SceneView._cell(city.at) if city.has("at") else null)
	arrived.emit(id)

func _on_button(which: String) -> void:
	if busy():
		return
	_menu_open = true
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
		if _tap != "" and _tap_frames <= SceneView.TAP_FRAMES:
			click_city(_tap)
		_tap = ""
		return
	_tap = ""
	var way := SceneView.push_dir(event.position)
	# On an edge the view can go past, a press may be held for speed: it clicks on release, if soon.
	if way != Vector2i.ZERO and _clamp(scroll + way) != scroll and not busy():
		get_viewport().set_input_as_handled()
		_tap = city_at(event.position)
		_tap_frames = 0
		return
	var id := city_at(event.position)
	if id != "":
		get_viewport().set_input_as_handled()
		click_city(id)

func _physics_process(_delta: float) -> void:
	_held_frames = _held_frames + 1 if held.call() else 0
	_tap_frames += 1
	_frame.set_enabled(not busy())
	if not _path.is_empty():
		_walk_frame()
	elif not busy():
		_push()
	_place_map()
	_mark_hover()

# The pointer, the blinking outline and the name tag, for the city under the mouse this frame.
func _mark_hover() -> void:
	var id := "" if busy() else city_at(mouse.call())
	if id != "" and not reachable(id):
		id = ""
	_lit_frames = _lit_frames + 1 if id == _hover else 0
	if id != _hover:
		_hover = id
		_marks.queue_redraw()
	_ring.visible = id != "" and ActorSprite.lit(_lit_frames)
	Cursors.set_kind("arrow" if id == "" else "hand")
	if id == "":
		_tag.visible = false
		return
	var at := _point(map.cities[id].pos)
	_ring.position = at - CASTLE_AT - Vector2.ONE
	# Over his head in his own city, else over the castle.
	var top := ActorSprite.FEET.y if id == Game.state.city else CASTLE_AT.y
	_tag.show_over(map.cities[id].name,
			FrameUi.WINDOW.position + at - Vector2(scroll) - Vector2(0, top), FrameUi.WINDOW)

func _name_color(id: String) -> Color:
	if not reachable(id):
		return NAME_DIM
	return Hud.Y if id == _hover else Hud.W

func _walk_frame() -> void:
	var next: Vector2i = _path.pop_front()
	var way := next - hero_at
	var side := _facing[1] if way.x == 0 else ("r" if way.x > 0 else "l")
	_facing = ("u" if way.y < 0 else "d") + side
	_walked += 1
	_put_hero(next)
	# Twice his pace, so a view that was pushed away catches up.
	scroll = _clamp(SceneView.follow_step(scroll, hero_at, Vector2i.ONE * Game.move_px() * 2))
	if not _path.is_empty():
		return
	if _army:
		marched.emit()
	else:
		_enter(_to)

func _push() -> void:
	_push_wait = maxi(_push_wait - 1, 0)
	if _push_wait > 0:
		return
	var way := SceneView.push_dir(mouse.call())
	if way != Vector2i.ZERO:
		scroll = _clamp(scroll + way * SceneView.PUSH)
		_push_wait = SceneView.push_frames(_held_frames > SceneView.TAP_FRAMES)

func _clamp(at: Vector2i) -> Vector2i:
	return SceneView.clamp_scroll(at, Rect2i(Vector2i.ZERO, map.size))

func _place_map() -> void:
	_map.position = FrameUi.WINDOW.position - Vector2(scroll)

func _put_hero(at: Vector2i) -> void:
	hero_at = at
	_hero.position = at
	_hero.queue_redraw()

func _name_rect(id: String) -> Rect2:
	var width := Hud.FONT.get_string_size(map.cities[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
	var p := _point(map.cities[id].pos)
	return Rect2(floorf(p.x - width / 2), p.y + NAME_DROP, width, Hud.FONT_SIZE)

func _draw_marks() -> void:
	for road: Dictionary in map.roads:
		# Through the pixels' centres, so the thin line stays on one row.
		_marks.draw_polyline(PackedVector2Array(road.points.map(
				func(p): return _point(p) + Vector2(0.5, 0.5))), ROAD)
	for t: Dictionary in map.territories:
		if t.kind != "own":  # our own land needs no flag
			_draw_flag(_marks, _point(t.flag), NATIONS[t.nation])
	for f: Dictionary in map.flags:
		_draw_flag(_marks, _point(f.pos), NATIONS[f.nation])
	for id: String in map.cities:
		var open := reachable(id)
		var at := _point(map.cities[id].pos) - CASTLE_AT
		if open:
			_marks.draw_texture_rect_region(CITIES, Rect2(at, CASTLE), Rect2(Vector2(CASTLE.x, 0), CASTLE))
		else:
			_marks.draw_texture(CITIES_DIM, at)
		var corner := _name_rect(id).position
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				Hud.text(_marks, corner + Vector2(x, y), map.cities[id].name, Hud.K)
		Hud.text(_marks, corner, map.cities[id].name, _name_color(id))

# A small pennant on a pole whose foot is at `foot`.
func _draw_flag(on: Node2D, foot: Vector2, color: Color) -> void:
	on.draw_rect(Rect2(foot + Vector2(-1, -16), Vector2(3, 17)), Hud.K)
	on.draw_rect(Rect2(foot + Vector2(1, -16), Vector2(10, 9)), Hud.K)
	on.draw_rect(Rect2(foot + Vector2(1, -15), Vector2(9, 7)), color)
	on.draw_rect(Rect2(foot + Vector2(0, -15), Vector2(1, 15)), Hud.S)

# The hero; on a march, with his soldiers in file behind him under a pennant.
func _draw_hero() -> void:
	if not _army:
		_draw_figure(HERO, Vector2i.ZERO)
		return
	var behind := RANK * Vector2i(-1 if _facing[1] == "r" else 1, 1 if _facing[0] == "u" else -1)
	var file: Array = range(SOLDIERS + 1)  # 0 is the hero; the higher on the screen is drawn first
	if behind.y < 0:
		file.reverse()
	for i: int in file:
		_draw_figure(HERO if i == 0 else SOLDIER, behind * i)
	_draw_flag(_hero, Vector2(behind * SOLDIERS) + Vector2(-8, -8), Hud.Y)

func _draw_figure(who: String, at: Vector2i) -> void:
	var column: int = ActorSprite.COLUMNS[_facing] + _walked / HERO_FRAMES % 2
	_hero.draw_texture_rect_region(ActorSprite.SHEET, Rect2(Vector2(at) - ActorSprite.FEET, ActorSprite.SIZE),
			Rect2(Vector2(column, _rows[who]) * ActorSprite.SIZE, ActorSprite.SIZE))

static func _point(xy: Array) -> Vector2:
	return Vector2(xy[0], xy[1])

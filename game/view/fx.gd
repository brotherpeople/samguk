class_name Fx
extends Node

# Plays BattleState.log events on the map, fades the palette, shows the result and plays sounds.
# All timing is in physics frames.

signal played
signal faded

const LEVELS: Array[float] = [1.0, 0.7, 0.4, 0.0]
const FADE_FRAMES := 6  # per level
const STEP_PAUSE := 15
const MESSAGE_FRAMES := 60
const LUNGE_STEP := 4
const LUNGE_FRAMES := 4  # out, then as many back: 16 pixels
const BAR_STEPS := 8
const BAR_FRAMES := 2
const PLAYERS := 4
const SHADER := preload("res://view/palette_fade.gdshader")
const SOUNDS := {
	"cursor": preload("res://assets/sfx/cursor.wav"),
	"accept": preload("res://assets/sfx/accept.wav"),
	"attack": preload("res://assets/sfx/attack.wav"),
	"hit": preload("res://assets/sfx/hit.wav"),
}
# The MIX palette, the only colours the fade may produce (scaled).
const MIX := ["111100", "442211", "aa6633", "ddaa77", "ffeecc", "223322", "556622", "999944",
	"112244", "335588", "88bbcc", "cc3311", "661111", "eebb33", "444433", "bbaa99"]

# Map text in the damage number style: cream with a dark outline, centred on its position.
class Number extends Node2D:
	var line := ""

	func _draw() -> void:
		var half := floorf(Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x / 2)
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				Hud.text(self, Vector2(x - half, y), line, Hud.K)
		Hud.text(self, Vector2(-half, 0), line, Hud.W)

# The result screen, drawn above the fade so it keeps its colours on black.
class Result extends Node2D:
	var result := 0

	func _draw() -> void:
		if result == 0:
			return
		var title := "승리" if result > 0 else "패배"
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))  # twice the font's size
		_centred(title, 80, Hud.Y if result > 0 else Hud.RED, 2)
		draw_set_transform(Vector2.ZERO)
		_centred("결정 키로 다시 시작", 220, Hud.W, 1)

	# Centred on the screen, in the coordinates of the current scale.
	func _centred(line: String, y: int, color: Color, text_scale: int) -> void:
		var width := Hud.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		var middle := 320 / text_scale
		Hud.text(self, Vector2(floorf(middle - width / 2), y), line, color)

var level := 0  # index into LEVELS

var _battle: BattleState
var _map_view: MapView
var _cursor: Cursor
var _hud: Hud
var _sprites: Dictionary  # Unit -> UnitSprite
var _troops := {}  # Unit -> troops on screen; the rules are ahead of it while events play
var _morale := {}  # the same for morale
var _shade := ColorRect.new()
var _result := Result.new()
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0

# Troop values the bar passes on its way, the last one being `to`.
static func bar_steps(from: int, to: int, most: int) -> Array[int]:
	var steps: Array[int] = []
	for i in range(1, BAR_STEPS + 1):
		steps.append(clampi(roundi(lerpf(from, to, float(i) / BAR_STEPS)), 0, most))
	return steps

func setup(battle: BattleState, map_view: MapView, cursor: Cursor, hud: Hud, sprites: Dictionary) -> void:
	_battle = battle
	_map_view = map_view
	_cursor = cursor
	_hud = hud
	_sprites = sprites
	_sync_shown()
	hud.shown_troops = _troops
	hud.shown_morale = _morale

	var material := ShaderMaterial.new()
	material.shader = SHADER
	var colors := PackedVector3Array()
	for hex: String in MIX:
		var c := Color(hex)
		colors.append(Vector3(c.r, c.g, c.b))
	material.set_shader_parameter("mix_colors", colors)
	_shade.material = material
	_shade.size = Vector2(640, 400)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.visible = false
	_add_layer(1, _shade)
	_add_layer(2, _result)

	for i in PLAYERS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)

func sound(key: String) -> void:
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = SOUNDS[key]
	player.play()

# Sprites stop following their unit's facing until play() ends. Call before changing the rules.
func hold() -> void:
	for u: Unit in _sprites:
		_sprites[u].held = true

func wait(frames: int) -> void:
	for i in frames:
		await get_tree().physics_frame

# Turns the striking unit to its target; only a unit countering means its target turns back.
static func face_off(from: UnitSprite, to: UnitSprite, counter: bool) -> void:
	var side := int(signf(to.position.x - from.position.x))
	from.face(side)
	if counter:
		to.face(-side)

# Goes straight to the darkest level, to fade in from.
func black_out() -> void:
	level = LEVELS.size() - 1
	_apply_level()

# Shows the events in order; the returned signal fires when the last one is done.
func play(events: Array) -> Signal:
	_play(events)
	return played

# Moves the palette `steps` levels darker or lighter.
func fade(steps: int, to_dark: bool) -> Signal:
	_fade(steps, to_dark)
	return faded

func show_result(result: int) -> void:
	await fade(LEVELS.size() - 1, true)
	_result.result = result
	_result.queue_redraw()

func _input(event: InputEvent) -> void:
	if _result.result == 0:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if click or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene()

func _add_layer(order: int, child: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = order
	layer.add_child(child)
	add_child(layer)

func _play(events: Array) -> void:
	await wait(1)  # never emit before the caller is waiting
	for i in events.size():
		if i > 0:
			await wait(STEP_PAUSE)
		var event: Dictionary = events[i]
		match event.type:
			"move":
				await _move(event.unit, event.path, event.to)
			"attack", "counter":
				await _strike(event.unit, event.target, event.damage, event.troops, event.type == "counter")
			"down":
				_follow(Vector2i(_sprites[event.unit].position) / MapView.CELL)
				await _sprites[event.unit].blink(4)
				_sprites[event.unit].visible = false
			"flag":
				_hud.show_message("깃발이 꺾였다!")
				# One level darker for the rest of the battle, however many flags fall.
				if level == 0:
					await fade(1, true)
				await wait(MESSAGE_FRAMES)
				_hud.show_message("")
				_sync_shown()
			"ambush":
				var sprite: UnitSprite = _sprites[event.unit]
				sprite.position = event.cell * MapView.CELL
				_cursor.jump(event.cell)
				await sprite.blink(3)
				sprite.visible = true
			"heal":
				_follow(event.unit.cell)
				_troops[event.unit] = event.troops
				_hud.show_unit(event.unit)
				var number := _number(event.unit, "+%d" % event.amount)
				await _rise(number)
				await wait(STEP_PAUSE)
				number.queue_free()
			"buff":
				for target: Unit in event.targets:
					_sprites[target].blink(1)
				if not event.targets.is_empty():
					await _sprites[event.targets[-1]].blinked
	_sync_shown()
	_hud.queue_redraw()
	for u: Unit in _sprites:
		_sprites[u].held = false
	played.emit()

func _move(u: Unit, path: Array[Vector2i], to: Vector2i) -> void:
	var sprite: UnitSprite = _sprites[u]
	sprite.walk(path)
	_follow(Vector2i(sprite.position) / MapView.CELL)
	while true:
		await get_tree().physics_frame
		if not sprite.walking():
			break
		_follow(Vector2i((sprite.position / MapView.CELL).round()))
	_cursor.jump(to)

# Lunge, blink, damage number, then the bar going down in steps.
func _strike(att: Unit, def: Unit, damage: int, troops: int, counter: bool) -> void:
	var from: UnitSprite = _sprites[att]
	var to: UnitSprite = _sprites[def]
	_follow(Vector2i(from.position) / MapView.CELL)
	_follow(Vector2i(to.position) / MapView.CELL)
	var apart := to.position - from.position
	var toward := Vector2(signf(apart.x), 0) if absf(apart.x) >= absf(apart.y) else Vector2(0, signf(apart.y))
	face_off(from, to, counter)
	sound("attack")
	for way in [1, -1]:
		for i in LUNGE_FRAMES:
			await get_tree().physics_frame
			from.position += toward * LUNGE_STEP * way
	_hud.show_unit(def)
	sound("hit")
	await to.blink(3)
	var number := _number(def, str(damage))
	_rise(number)
	for value in bar_steps(_troops[def], troops, def.max_troops):
		await wait(BAR_FRAMES)
		_troops[def] = value
		_hud.queue_redraw()
	number.queue_free()

func _number(u: Unit, line: String) -> Number:
	var number := Number.new()
	number.line = line
	number.position = _sprites[u].position + Vector2(MapView.CELL / 2, 12)
	number.z_index = 1
	_map_view.layer.add_child(number)
	return number

# 16 pixels up, 4 every 2 frames.
func _rise(number: Number) -> void:
	for i in 4:
		await wait(2)
		number.position.y -= 4

func _fade(steps: int, to_dark: bool) -> void:
	await wait(1)
	for i in steps:
		var next := clampi(level + (1 if to_dark else -1), 0, LEVELS.size() - 1)
		if next == level:
			break
		level = next
		_apply_level()
		await wait(FADE_FRAMES)
	faded.emit()

func _apply_level() -> void:
	_shade.material.set_shader_parameter("level", LEVELS[level])
	_shade.visible = level > 0

func _follow(c: Vector2i) -> void:
	_map_view.follow(c)
	_hud.scroll_minimap(_map_view.scroll)

func _sync_shown() -> void:
	for u in _battle.units:
		_troops[u] = u.troops
		_morale[u] = u.morale

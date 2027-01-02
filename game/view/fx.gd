class_name Fx
extends Node

# Plays BattleState.log events on the map, fades the palette, shows the result and plays sounds.
# All timing is in physics frames.

signal played
signal faded
signal result_clicked
signal talk_changed(on: bool)  # a talk started or ended

const LEVELS: Array[float] = [1.0, 0.7, 0.4, 0.0]
const FADE_FRAMES := 6  # per level
const STEP_PAUSE := 15
const MESSAGE_FRAMES := 60  # turn, retreat, ambush, buff and flag title
const MORALE_LOST_FRAMES := 45  # one unit's line after a flag collapse
const LUNGE_STEP := 4
const LUNGE_FRAMES := 4  # out, then as many back: 16 pixels
const BAR_STEPS := 8
const BAR_FRAMES := 2
const PLAYERS := 4
const DEFEAT_LINE := "이로써 근초고왕의 여정은 막이 내렸다"
const DEFEAT_BOX := Rect2(152, 176, 336, 48)  # its end mark stands 8px clear of the words
const SHADER := preload("res://view/palette_fade.gdshader")
const SOUNDS := {
	"cursor": preload("res://assets/sfx/cursor.wav"),
	"accept": preload("res://assets/sfx/accept.wav"),
	"attack": preload("res://assets/sfx/attack.wav"),
	"hit": preload("res://assets/sfx/hit.wav"),
	"coin": preload("res://assets/sfx/coin.wav"),
	"blocked": preload("res://assets/sfx/blocked.wav"),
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

# The window that ends a defeat, drawn above the fade so it keeps its colours on black.
class Result extends Node2D:
	var result := 0
	var _blink := 0

	func _physics_process(_delta: float) -> void:
		if result >= 0:
			return
		_blink += 1
		if _blink % DialogBox.BLINK_FRAMES == 0:
			queue_redraw()

	func _draw() -> void:
		if result >= 0:
			return
		draw_style_box(Hud.box_style(Fx.DEFEAT_BOX.size), Fx.DEFEAT_BOX)
		var width := Hud.FONT.get_string_size(Fx.DEFEAT_LINE, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
		Hud.text(self, Vector2(floorf(Fx.DEFEAT_BOX.get_center().x - width / 2), Fx.DEFEAT_BOX.position.y + 16),
				Fx.DEFEAT_LINE, Hud.W)
		if _blink / DialogBox.BLINK_FRAMES % 2 == 0:
			DialogBox.draw_end_mark(self, Fx.DEFEAT_BOX.end - Hud.MARK_INSET)

var level := 0  # index into LEVELS
var retreat_lines := {}  # unit id -> what a named general says on retreating

var _battle: BattleState
var _map_view: MapView
var _cursor: Cursor
var _hud: Hud
var _sprites: Dictionary  # Unit -> UnitSprite
var _notice: Notice
var _dialog: DialogBox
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

# 이 or 가 after a name, by the final consonant of its last syllable.
static func subject(word: String) -> String:
	var code := word.unicode_at(word.length() - 1) - 0xAC00
	if code < 0 or code > 0xD7A3 - 0xAC00:
		return word + "이(가)"
	return word + ("이" if code % 28 != 0 else "가")

static func turn_line(phase: int, turn: int) -> String:
	return "%s 차례 %d턴" % ["아군" if phase == 0 else "적군", turn]

# The notices one event calls for, in order. Ambushers revealed together share one.
static func notice_lines(event: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	match event.type:
		"move":
			if event.run:
				lines.append("치고 빠지기!")
		"heal":
			var what := "병력과 사기가"
			if event.morale == 0:
				what = "병력이"
			elif event.amount == 0:
				what = "사기가"
			lines.append("%s의 %s 회복됐습니다!" % [event.unit.name, what])
		"down":
			lines.append(subject(event.unit.name) + " 퇴각하였습니다")
		"ambush":
			lines.append("매복이다!")
		"level":
			lines.append(event.unit.name + "의 레벨이 올랐습니다")
		"event":
			if event.changed:
				lines.append("승리 조건이 바뀌었습니다")
		"item":
			if event.stat == "troops":
				lines.append("%s의 병력이 늘었습니다" % event.target.name)
			else:
				lines.append("%s의 사기가 올랐습니다" % event.target.name)
		"buff":
			for u: Unit in event.targets:
				lines.append(u.name + "의 사기가 올라갑니다")
		"flag":
			lines.append("깃발이 꺾였다!")
			for u: Unit in event.units:
				lines.append(u.name + "의 사기가 꺾였다")
		"attack", "counter":
			if event.phalanx > 0.0:
				lines.append("방진! 피해 %d%% 감소" % roundi(event.phalanx * 100))
	return lines

func setup(battle: BattleState, map_view: MapView, cursor: Cursor, hud: Hud, sprites: Dictionary,
		notice_holder: Notice, dialog: DialogBox = null) -> void:
	_battle = battle
	_map_view = map_view
	_cursor = cursor
	_hud = hud
	_sprites = sprites
	_notice = notice_holder
	_dialog = dialog
	_notice.closed.connect(hud.show_message.bind(""))
	_sync_shown()
	hud.shown_troops = _troops
	hud.shown_morale = _morale
	setup_screen()

# The fade and the sound players alone, for screens without a battle.
func setup_screen() -> void:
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
	if not Game.settings.sfx:
		return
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

# A window over the map that keeps the unit `at` uncovered; it closes after `frames`, or sooner on
# accept, cancel or a click.
func notice(line: String, frames: int, at: Unit = null) -> Signal:
	_hud.show_message(line, Rect2() if at == null else _avoid(at), Hud.Y, frames == 0)
	return _notice.wait(frames)

# The cell of a unit on screen, for a message window to leave uncovered.
func _avoid(u: Unit) -> Rect2:
	return Rect2(_map_view.cell_to_screen(_cell_of(_sprites[u])), Vector2.ONE * MapView.CELL)

# A unit's new level on the panel, then the line saying so; frames = 0 waits for the player.
func level_up(u: Unit, frames: int) -> Signal:
	_follow(u.cell)
	_troops[u] = u.troops
	_feature(u)
	return notice(notice_lines({"type": "level", "unit": u})[0], frames, u)

# An officer who did not sortie says nothing.
func _is_present(c: Dictionary) -> bool:
	if c.cmd != "say" or not _battle.rules.officers.has(c.who):
		return true
	return _battle.units.any(func(u): return u.id == c.who)

# The lines of one talk ("say", or "narrate" over the map), one at a time.
func talk(commands: Array) -> void:
	commands = commands.filter(_is_present)
	if commands.is_empty():
		return
	talk_changed.emit(true)
	var slots := TalkSlots.new()
	var speakers := {}  # slot -> the sprite of whoever last spoke in it, null off the map
	_dialog.keeps = true
	for c: Dictionary in commands:
		if c.cmd == "narrate":
			speakers.clear()
			await _dialog.tell(c.text)
		else:
			await _say(c, slots, speakers)
	_dialog.keeps = false
	_dialog.clear()
	talk_changed.emit(false)

# Brings c toward the middle of the window, a cell every 2 frames. The windows left up by `speakers`
# (slot -> sprite) keep their tails on them.
func glide(c: Vector2i, speakers := {}) -> void:
	var to := _map_view.center_on(c)
	while _map_view.scroll != to:
		await wait(2)
		_map_view.scroll_by((to - _map_view.scroll).sign())
		_hud.scroll_minimap(_map_view.scroll)
		_aim_tails(speakers)

func _aim_tails(speakers: Dictionary) -> void:
	for slot: int in speakers:
		_dialog.box(slot).tail_x = _tail_x(speakers[slot])
		_dialog.box(slot).queue_redraw()

# The camera goes to a speaker on the map; a retreated, hidden or unknown one speaks from the bottom.
func _say(c: Dictionary, slots: TalkSlots, speakers: Dictionary) -> void:
	var unit: Unit = null
	for u in _battle.units:
		if u.id == c.who:
			unit = u
	var sprite: UnitSprite = _sprites.get(unit)
	if sprite != null and not sprite.visible:
		sprite = null
	var speaker_y := -1
	if sprite != null:
		await glide(_cell_of(sprite), speakers)
		speaker_y = _map_view.cell_to_screen(_cell_of(sprite)).y - int(_dialog.window.position.y) + MapView.CELL / 2
	var slot := slots.slot_for(c.who, speaker_y, int(_dialog.window.size.y), c.get("box", ""), false)
	speakers[slot] = sprite
	await _dialog.say(c.get("face", _hud.faces.get(c.who, "")), c.get("name", "" if unit == null else unit.name),
			c.text, slot, _tail_x(sprite))

# A sprite's x inside the map window, -1 if there is none or it is out of sight.
func _tail_x(sprite: UnitSprite) -> int:
	if sprite == null or not Rect2i(_map_view.scroll, MapView.VIEW).has_point(_cell_of(sprite)):
		return -1
	return _map_view.cell_to_screen(_cell_of(sprite)).x - int(_dialog.window.position.x) + MapView.CELL / 2

func _cell_of(sprite: UnitSprite) -> Vector2i:
	return Vector2i((sprite.position / MapView.CELL).round())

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
		result_clicked.emit()

func _add_layer(order: int, child: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = order
	layer.add_child(child)
	add_child(layer)

func _play(events: Array) -> void:
	await wait(1)  # never emit before the caller is waiting
	var ambushed := false
	for i in events.size():
		if i > 0:
			await wait(STEP_PAUSE)
		var event: Dictionary = events[i]
		var lines := notice_lines(event)
		match event.type:
			"move":
				for line in lines:  # before the unit leaves
					_follow(_cell_of(_sprites[event.unit]))
					await notice(line, MESSAGE_FRAMES, event.unit)
				await _move(event.unit, event.path, event.to)
			"attack", "counter":
				await _strike(event.unit, event.target, event.damage, event.troops, event.type == "counter",
						event.phalanx > 0.0)
				for line in lines:  # phalanx: the units beside blink while the line is up
					var avoid := _avoid(event.target)
					for u: Unit in event.supporters:
						avoid = avoid.merge(_avoid(u))  # the window must not cover who blinks
					_hud.show_message(line, avoid)
					var blinked: Signal
					for u: Unit in event.supporters:
						blinked = _sprites[u].blink(1)
					await blinked
					await _notice.wait(MESSAGE_FRAMES)
			"down":
				var said: String = retreat_lines.get(event.unit.id, "")
				if said == "":
					_follow(Vector2i(_sprites[event.unit].position) / MapView.CELL)
				else:  # the camera glides to the speaker first
					await talk([{"cmd": "say", "who": event.unit.id, "text": said}])
				await _sprites[event.unit].blink(4)
				_sprites[event.unit].visible = false
				await notice(lines[0], MESSAGE_FRAMES, event.unit)
			"flag":
				await _collapse(event.units, lines)
			"ambush":
				var sprite: UnitSprite = _sprites[event.unit]
				sprite.position = event.cell * MapView.CELL
				if not ambushed:
					_cursor.jump(event.cell)
					_follow(event.cell)
				await sprite.blink(3)
				sprite.visible = true
				_hud.unshown.erase(event.unit)
				# One notice, after the last ambusher of the batch.
				if i + 1 == events.size() or events[i + 1].type != "ambush":
					await notice(lines[0], MESSAGE_FRAMES, event.unit)
				ambushed = true
			"event":
				await talk(event.talk)
				if event.changed:
					await notice(lines[0], MESSAGE_FRAMES)
					var texts: Array[String] = [_battle.victory_text, _battle.defeat_text]
					_hud.show_conditions(texts)
					await _notice.wait(0)
					_hud.show_conditions([] as Array[String])
			"level":
				await level_up(event.unit, MESSAGE_FRAMES)
			"heal":
				_follow(event.unit.cell)
				_troops[event.unit] = event.troops
				_feature(event.unit)
				if event.amount > 0:
					var number := _number(event.unit, "+%d" % event.amount)
					await _rise(number)
					await wait(STEP_PAUSE)
					number.queue_free()
				_morale[event.unit] += event.morale
				_hud.queue_redraw()
				await notice(lines[0], MESSAGE_FRAMES, event.unit)
			"item":  # the line stays up while the bar rises and the number shows
				var target: Unit = event.target
				_follow(target.cell)
				_feature(target)
				_hud.show_message(lines[0], _avoid(target))
				await wait(STEP_PAUSE)
				var number: Number = null
				if event.stat == "troops":
					await _step(_troops, target, event.troops, target.max_troops)
					number = _number(target, "+%d" % event.amount)
					await _rise(number)
				else:
					await _step(_morale, target, _morale[target] + event.morale, _battle.rules.morale.max)
				await _notice.wait(MESSAGE_FRAMES)
				if number != null:
					number.queue_free()
			"buff":
				# One at a time: a sprite still blinking when play() ends would be left hidden.
				for k in event.targets.size():
					var target: Unit = event.targets[k]
					_follow(target.cell)
					_feature(target)
					await _sprites[target].blink(1)
					await _step(_morale, target, event.morale[k], _battle.rules.morale.max)
					await notice(lines[k], MESSAGE_FRAMES, target)
	_sync_shown()
	_hud.effect_unit = null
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

# The title, then each unit of the side in turn, until the battle is over.
func _collapse(units: Array, lines: Array[String]) -> void:
	await notice(lines[0], MESSAGE_FRAMES)
	for k in units.size():
		if _battle.result != 0:
			break
		var u: Unit = units[k]
		_map_view.center(u.cell)
		_hud.scroll_minimap(_map_view.scroll)
		_feature(u)
		await _sprites[u].blink(1)
		await _step(_troops, u, u.troops, u.max_troops)
		await _step(_morale, u, u.morale, _battle.rules.morale.max)
		await notice(lines[k + 1], MORALE_LOST_FRAMES, u)
	_follow(_cursor.cell)  # back from the last unit shown

# A bar (shown is _troops or _morale) from the value on screen to `to`.
func _step(shown: Dictionary, u: Unit, to: int, most: int) -> void:
	for value in bar_steps(shown[u], to, most):
		await wait(BAR_FRAMES)
		shown[u] = value
		_hud.queue_redraw()

# Lunge, blink, damage number, then the bar going down in steps.
func _strike(att: Unit, def: Unit, damage: int, troops: int, counter: bool, phalanx: bool) -> void:
	var from: UnitSprite = _sprites[att]
	var to: UnitSprite = _sprites[def]
	if att.side == 1 and not counter:  # the camera goes to an attacking enemy
		await glide(_cell_of(from))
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
	_feature(def)
	sound("hit")
	await to.blink(3)
	var numbers: Array[Number] = [_number(def, str(damage))]
	if phalanx:
		# Beside the damage: on its right, or on its left in the window's last column.
		numbers.append(_number(def, "방진"))
		var last := int(to.position.x) / MapView.CELL == _map_view.scroll.x + MapView.VIEW.x - 1
		numbers[1].position.x += -MapView.CELL if last else MapView.CELL
	for number in numbers:
		_rise(number)
	for value in bar_steps(_troops[def], troops, def.max_troops):
		await wait(BAR_FRAMES)
		_troops[def] = value
		_hud.queue_redraw()
	for number in numbers:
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
	_shade.material.set_shader_parameter("steps", level)
	_shade.visible = level > 0

# The panel shows u until these effects are over.
func _feature(u: Unit) -> void:
	_hud.effect_unit = u
	_hud.show_unit(u)

func _follow(c: Vector2i) -> void:
	_map_view.follow(c)
	_hud.scroll_minimap(_map_view.scroll)

func _sync_shown() -> void:
	for u in _battle.units:
		_troops[u] = u.troops
		_morale[u] = u.morale

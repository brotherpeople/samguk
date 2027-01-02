extends "res://tests/t.gd"

const AWAY := Vector2(600, 100)  # on the panel

var _mouse := AWAY

func before_each():
	Game.new_game_state_only()
	Game.state.flags = ["hanseong_refugees"] as Array[String]  # the town has had its one-time script

func _view(id := "hanseong_town") -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	v.rng_seed = 1
	v.no_scene_change = true
	v.mouse = func() -> Vector2: return _mouse
	Engine.get_main_loop().root.add_child(v)
	v.load_scene(id)
	v._residents.clear()  # nobody wanders off from under the mouse
	return v

func _frames(n: int) -> void:
	for i in n:
		await Engine.get_main_loop().physics_frame

# Scrolls a scene pixel to the middle of the window and returns where it is on screen.
func _screen(v: SceneView, at: Vector2) -> Vector2:
	v.scroll = Vector2i(at) - SceneView.VIEW / 2
	v._place_world()
	return FrameUi.WINDOW.position + at - Vector2(v.scroll)

# The middle of a figure.
func _on(v: SceneView, id: String) -> Vector2:
	return _screen(v, v.actor(id).position + Vector2(0, -12))

func _floor(v: SceneView, c: Vector2i) -> Vector2:
	return _screen(v, Vector2(Iso.to_px(c)))

# An opaque pixel of the shop front, on the wider piece.
func _shop_art(v: SceneView) -> Vector2:
	var part: Dictionary = SceneView._prop_sheet().shop_front.parts[3]
	var rect := SceneView._rect(part.rect)
	var at := Vector2i(rect.size) / 2
	while SceneView.PROPS.get_image().get_pixelv(Vector2i(rect.position) + at).a == 0:
		at.y += 1
	var top_left := Iso.to_px(Vector2i(17, 14) + SceneView._cell(part.cell)) - SceneView._cell(part.anchor)
	return _screen(v, Vector2(top_left + at))

func _hover(v: SceneView, pos: Vector2) -> Array:
	var h := Hover.at(v, pos)
	return [h.kind, h.name]

# Points the mouse somewhere and lets the scene see it.
func _point(pos: Vector2) -> void:
	_mouse = pos
	await _frames(2)

func test_actor_door_exit_floor():
	var v := _view()
	for case in [
			[_on.bind(v, "old_soldier"), ["actor", "늙은 병사"], "hand"],
			[_shop_art.bind(v), ["door", "도구상"], "hand"],
			[_floor.bind(v, Vector2i(13, 1)), ["exit", "성문"], "hand"],
			[_floor.bind(v, Vector2i(7, 11)), ["", ""], "arrow"],
			[_floor.bind(v, Vector2i(2, 2)), ["", ""], "arrow"]]:
		var pos: Vector2 = case[0].call()
		eq(_hover(v, pos), case[1])
		await _point(pos)
		eq(Cursors.kind, case[2], str(case[1]))
	eq(_hover(v, AWAY), ["", ""], "outside the window")
	v.queue_free()

func test_the_hovered_blinks_and_is_named():
	var v := _view()
	var who := v.actor("old_soldier")
	await _point(_on(v, "old_soldier"))
	ok(who.highlight)
	ok(v._tag.visible)
	eq(v._tag.text, "늙은 병사")
	eq(v._tag.box.end.y, FrameUi.WINDOW.position.y + who.position.y - v.scroll.y - ActorSprite.FEET.y - 4)
	await _point(_shop_art(v))
	ok(not who.highlight)
	eq(v._tag.text, "도구상")
	var seen := {}
	for i in 20:
		await _frames(1)
		seen[v._glows.filter(func(g): return g.visible).size()] = true
	eq(seen.keys().size(), 2, "the shop front's outline comes and goes")
	ok(seen.has(0) and seen.has(1), str(seen))
	await _point(AWAY)
	ok(not v._tag.visible)
	ok(v._glows.all(func(g): return not g.visible))
	v.queue_free()

func test_name_tag_stays_inside_the_window():
	var tag := Cursors.NameTag.new()
	tag.show_over("성문", Vector2(10, 12), FrameUi.WINDOW)
	ok(FrameUi.WINDOW.encloses(tag.box), str(tag.box))
	tag.show_over("성문", Vector2(454, 359), FrameUi.WINDOW)
	ok(FrameUi.WINDOW.encloses(tag.box), str(tag.box))
	tag.free()

func test_outline_rings_the_picture():
	var image := Image.create_empty(3, 3, false, Image.FORMAT_RGBA8)
	image.set_pixel(1, 1, Color.BLACK)
	var ring := ActorSprite.ring(image)
	eq(ring.get_size(), Vector2i(5, 5))
	var lit: Array[Vector2i] = []
	for y in 5:
		for x in 5:
			if ring.get_pixel(x, y).a > 0:
				lit.append(Vector2i(x, y))
	eq(lit, [Vector2i(2, 1), Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 3)] as Array[Vector2i])

func test_moving_resident_keeps_hover():
	Game.settings.speed = 0  # slow, to watch the step
	var v := _view()
	var who := v.actor("farmer")
	var to := who.cell + Vector2i(1, 0)
	who.walk([to] as Array[Vector2i])
	await _frames(2)
	eq(who.cell, to)
	_mouse = _floor(v, to)
	var frames := 0
	while who.walking():
		await _frames(1)
		eq(Hover.at(v, _mouse).target, who)
		ok(who.highlight)
		frames += 1
	ok(frames > 2, "watched it walk")
	v.queue_free()

func test_no_hover_while_busy():
	var v := _view()
	var who := v.actor("old_soldier")
	await _point(_on(v, "old_soldier"))
	v.talk(who)
	await _frames(20)  # it hops, then speaks
	ok(v.dialog.waiting())
	ok(not v.dialog.finished_page(), "still typing")
	eq(_hover(v, _on(v, "old_soldier")), ["", ""], "talking")
	eq(Cursors.kind, "arrow")
	ok(not who.highlight)
	ok(not v._tag.visible)
	v.dialog.next()
	await _frames(2)
	eq(Cursors.kind, "next", "the page is all there")
	while v.dialog.waiting():
		v.dialog.next()
	await _point(_on(v, "old_soldier"))
	ok(who.highlight, "free again")

	v._on_button("시스템")
	await _frames(2)
	eq(_hover(v, _on(v, "old_soldier")), ["", ""], "function menu")
	eq(Cursors.kind, "arrow")
	ok(not who.highlight)
	v._func.list.right_click()

	v.click_cell(Vector2i(13, 1))
	await _frames(3)
	ok(v.player.walking())
	eq(_hover(v, _on(v, "old_soldier")), ["", ""], "walking out")
	ok(not who.highlight)
	v.queue_free()

func test_no_hover_in_the_shop():
	var v := _view("hanseong_shop")
	var merchant := v.actor("merchant")
	eq(_hover(v, _floor(v, Vector2i(5, 7))), ["exit", "나가기"])
	v.talk(merchant)
	v.shop.skip_talk()
	await _point(_on(v, "merchant"))
	ok(v.shop.item_list_open())
	eq(_hover(v, _on(v, "merchant")), ["", ""])
	eq(Cursors.kind, "arrow")
	ok(not merchant.highlight)
	v.shop.pick_item(0)  # the question stays up beside the count box
	v.dialog.next()
	await _frames(2)
	eq(Cursors.kind, "arrow", "the count box is up")
	v.shop.confirm_count()  # and beside the officers
	v.dialog.next()
	await _frames(2)
	eq(Cursors.kind, "arrow", "a list is up")
	v.queue_free()

func test_cursor_follows_scale():
	var window: Window = Engine.get_main_loop().root
	var before := window.size
	for factor in [2, 3, 1]:
		window.size = Vector2i(640, 400) * factor
		for i in 2:  # noticed on a drawn frame
			await Engine.get_main_loop().process_frame
		eq(Cursors.size, Vector2i(32, 32) * factor, "scale %d" % factor)
		Cursors.set_kind("hand")
		eq(Cursors.size, Vector2i(32, 32) * factor)
		Cursors.set_kind("arrow")
	eq(Cursors.factor(Vector2i(1920, 1080)), 2)
	eq(Cursors.factor(Vector2i(100, 100)), 1)
	window.size = before

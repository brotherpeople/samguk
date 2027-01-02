class_name ShopView
extends Node2D

# The shop of a story scene: the merchant's words, then the goods, how many, who is to carry them
# and 예 or 아니오.

signal closed
signal bought  # the gold and a bag changed

const MERCHANT := "상인"
const TOP := 12  # of the lists, which hang at the right of the scene window
const RIGHT := int(FrameUi.WINDOW.end.x) - 4

var dialog: DialogBox
var list := ListMenu.new()
var counter := CountBox.new()
var ask := AskBox.new()

var _fx: Fx
var _face := ""
var _line := ""  # the merchant's words that stay beside the goods
var _choosing_item := false

# A scene passes its own box and sounds; on its own the shop makes them.
func _init(box: DialogBox = null, fx: Fx = null) -> void:
	dialog = box if box != null else DialogBox.new()
	if box == null:
		add_child(dialog)
	add_child(list)  # after the box: these get the mouse first while words stay up beside them
	add_child(counter)
	ask.z_index = 200  # as the list
	add_child(ask)
	_fx = fx if fx != null else Fx.new()
	if fx == null:
		add_child(_fx)
		_fx.setup_screen()
		dialog.advanced.connect(_fx.sound.bind("accept"))

# Await the returned signal: it fires when the list of goods is closed.
func run(shop_id: String, merchant_face: String) -> Signal:
	_face = merchant_face
	var stock: Array = Game.items.shops.get(shop_id, [])
	if stock.is_empty():  # an empty list would never be closed
		push_warning("no goods for shop: %s" % shop_id)
		closed.emit.call_deferred()  # once the caller is waiting
	else:
		_serve(stock)
	return closed

# Passes whatever the merchant is saying.
func skip_talk() -> void:
	while dialog.waiting():
		dialog.next()

func pick_item(i: int) -> void:
	list.click_line(i)

func pick_officer(i: int) -> void:
	list.click_line(i)

func count_up() -> void:
	counter.step(1)

func count_down() -> void:
	counter.step(-1)

func confirm_count() -> void:
	counter.confirm()

# What the right button does to whatever is up.
func close() -> void:
	if counter.is_open():
		counter.cancel()
	elif ask.question != "":
		ask.answer(false)
	else:
		list.right_click()

func item_list_open() -> bool:
	return _choosing_item and not list.lines.is_empty()

func _serve(stock: Array) -> void:
	_line = "저는 상인입니다만…"
	await _say_and_keep(_line)
	while true:
		var goods: Array[String] = []
		for id: String in stock:
			var item: Dictionary = Game.items.consumables[id]
			goods.append("%s %s %dG" % [item.name, item.effect, item.price])
		if not dialog.visible:  # back from the count, whose question went
			_put_up(_line)
		_choosing_item = true
		var i: int = await _pick(goods)
		_choosing_item = false
		dialog.clear()
		if i < 0:
			break
		await _sell(stock[i])
	await _say("감사합니다. 또 오십시오")
	closed.emit()

# How many of the goods picked; back to them when bought or given up.
func _sell(id: String) -> void:
	var item: Dictionary = Game.items.consumables[id]
	var price := int(item.price)
	if Game.state.gold < price:
		await _decline("돈이 모자랍니다", true)
		return
	var most := Shop.max_count(Game.state, Game.items, id, "")
	if most == 0:
		await _decline("더 가질 수 없습니다", true)
		return
	var count := 1
	while true:
		_say("'%s'%s 선택하셨습니다. 몇 개 필요하십니까?"  # not awaited: it stays up beside the count
				% [item.name, ItemsView.object_particle(item.name)])
		dialog.release_right()
		counter.open(price, most, count)
		var picked: int = await counter.chosen
		dialog.clear()
		if picked == 0:
			return
		count = picked
		if await _hand_over(id, count):
			return

# Who is to carry them. False: given up, back to the count.
func _hand_over(id: String, count: int) -> bool:
	while true:
		var officers: Array[String] = []
		for officer in Game.state.officers:
			officers.append("%s 소모품 %d/%d" % [Game.officer_name(officer, officer),
					Game.state.bag[officer].size(), GameState.BAG_SIZE])
		_say("어느 분께 드릴까요?")  # not awaited: it stays up beside the officers
		var who: int = await _pick(officers)
		dialog.clear()
		if who < 0:
			break
		var officer: String = Game.state.officers[who]
		var room := Shop.max_count(Game.state, Game.items, id, officer)
		if room < count:  # the gold covers count, so it is the bag
			await _decline("더 가질 수 없습니다" if room == 0 else "그분은 %d개까지 가지실 수 있습니다" % room)
			continue
		dialog.release_right()
		if await ask.ask("'%s' 님께 드립니다. 맞습니까?" % Game.officer_name(officer, officer)):
			Shop.buy(Game.state, Game.items, id, officer, count)
			_fx.sound("coin")
			bought.emit()
			_line = "감사합니다. 또 필요한 것이 있습니까?"
			await _say_and_keep(_line)
			return true
	return false

func _say(text: String) -> void:
	await dialog.say(_face, MERCHANT, text, TalkSlots.BOTTOM)

# Once passed, the window stays, to stand beside the goods.
func _say_and_keep(text: String) -> void:
	var keeps := dialog.keeps
	dialog.keeps = true
	await _say(text)
	dialog.keeps = keeps

# Words already heard, up again with nothing to pass: a click beside the goods leaves the shop.
func _put_up(text: String) -> void:
	var keeps := dialog.keeps
	dialog.keeps = true
	_say(text)
	while dialog.waiting():
		dialog.next()
	dialog.keeps = keeps

# keep: the goods come next.
func _decline(text: String, keep := false) -> void:
	_fx.sound("blocked")
	if keep:
		await _say_and_keep(text)
	else:
		await _say(text)

func _pick(lines: Array[String]) -> int:
	# The list takes the button's release, which the box would otherwise wait for.
	dialog.release_right()
	list.open(lines, Vector2i(0, TOP))
	list.open(lines, Vector2i(RIGHT - int(list.box().size.x), TOP))  # its width is known once open
	return await list.chosen

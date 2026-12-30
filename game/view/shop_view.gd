class_name ShopView
extends Node2D

# The shop of a story scene: the merchant's words, the goods and who is to carry them.

signal closed
signal bought  # the gold and a bag changed

const MERCHANT := "상인"
const TOP := 12  # of the lists, which hang at the right of the scene window
const RIGHT := int(FrameUi.WINDOW.end.x) - 4

var dialog: DialogBox
var list := ListMenu.new()

var _fx: Fx
var _face := ""
var _choosing_item := false

# A scene passes its own box and sounds; on its own the shop makes them.
func _init(box: DialogBox = null, fx: Fx = null) -> void:
	dialog = box if box != null else DialogBox.new()
	if box == null:
		add_child(dialog)
	add_child(list)  # after the box: it gets the mouse first while words stay up beside it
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

# What the right button does to the list that is up.
func close() -> void:
	list.right_click()

func item_list_open() -> bool:
	return _choosing_item and not list.lines.is_empty()

func _serve(stock: Array) -> void:
	await _say("무엇을 드릴까요?")
	while true:
		var goods: Array[String] = []
		for id: String in stock:
			var item: Dictionary = Game.items.consumables[id]
			goods.append("%s %s %dG" % [item.name, item.effect, item.price])
		_choosing_item = true
		var i: int = await _pick(goods)
		_choosing_item = false
		if i < 0:
			break
		var officers: Array[String] = []
		for officer in Game.state.officers:
			officers.append("%s 소모품 %d/%d" % [Game.items.officer_names.get(officer, officer),
					Game.state.bag[officer].size(), GameState.BAG_SIZE])
		_say("어느 분께 드릴까요?")  # not awaited: it stays up beside the officers
		var who: int = await _pick(officers)
		dialog.clear()
		if who < 0:
			continue
		match Shop.buy(Game.state, Game.items, stock[i], Game.state.officers[who]):
			"ok":
				_fx.sound("coin")
				bought.emit()
			"no_gold":
				await _decline("값이 모자랍니다")
			"full":
				await _decline("그분은 더 지니실 수 없습니다")
	closed.emit()

func _say(text: String) -> void:
	await dialog.say(_face, MERCHANT, text, TalkSlots.BOTTOM)

func _decline(text: String) -> void:
	_fx.sound("blocked")
	await _say(text)

func _pick(lines: Array[String]) -> int:
	# The list takes the button's release, which the box would otherwise wait for.
	dialog.release_right()
	list.open(lines, Vector2i(0, TOP))
	list.open(lines, Vector2i(RIGHT - int(list.box().size.x), TOP))  # its width is known once open
	return await list.chosen

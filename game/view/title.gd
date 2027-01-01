extends Node2D

# The first screen: 새로 시작, 불러오기, 게임 종료.

const MENU_AT := Vector2i(264, 220)
const SLOTS_AT := Vector2i(160, 220)
const SHEET := preload("res://assets/story/story_ui.png")

var list := ListMenu.new()
var fx := Fx.new()

func _ready() -> void:
	add_child(list)
	add_child(fx)
	fx.setup_screen()
	fx.black_out()
	await fx.fade(Fx.LEVELS.size() - 1, false)
	_menu()

func _menu() -> void:
	while true:
		list.open(["새로 시작", "불러오기", "게임 종료"] as Array[String], MENU_AT)
		match await list.chosen:
			0:
				await _go_dark()
				Game.new_game()
				return
			1:
				if await _load():
					return
			2:
				get_tree().quit()
				return

# An empty or broken slot only sounds: the slots stay up.
func _load() -> bool:
	while true:
		list.open(Game.slot_lines(), SLOTS_AT)
		var slot: int = await list.chosen
		if slot < 0:
			return false
		if Game.read_slot(slot):
			await _go_dark()
			Game.goto_saved()
			return true
		fx.sound("blocked")
	return false

func _go_dark() -> Signal:
	return fx.fade(Fx.LEVELS.size() - 1, true)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 400), Hud.DARK_RED)
	var box := Rect2(240, 108, 160, 50)
	draw_style_box(Hud.box_style(box.size), box)
	var r: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/story_ui.json")).title
	var size := Vector2(r[2], r[3])
	draw_texture_rect_region(SHEET, Rect2((box.get_center() - size / 2).floor(), size),
			Rect2(Vector2(r[0], r[1]), size))

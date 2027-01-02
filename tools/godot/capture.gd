extends SceneTree

# 화면 찍기: 제목, 모든 이야기 장면, 도시 지도, 치양 전투를 640×400 PNG로 남긴다.
# 실행(창을 띄운다): <godot> --path game -s <저장소>/tools/godot/capture.gd -- <출력 폴더>
# 세이브와 설정은 user://capture_tmp/ 에만 쓴다.

const SAVE_DIR := "user://capture_tmp/"
const CLICK_AT := Vector2(470, 690)  # 1280×800 창의 대화창 자리
const SCENES := ["prologue", "hanseong_palace", "hanseong_town", "hanseong_shop", "goguryeo_front",
	"goguryeo_camp", "chiyang_camp", "goguryeo_retreat", "chiyang_after", "ending"]
const TALK_PRESSES := 75  # 한 장면에서 대화를 넘기는 횟수

var _out := ""
var _count := 0
var _last := PackedByteArray()  # 같은 화면은 다시 남기지 않는다

func _initialize() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	_run.call_deferred()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _snap(label: String) -> void:
	await _wait(2)
	var image := root.get_texture().get_image()
	if image.get_data() == _last:
		return
	_last = image.get_data()
	_count += 1
	image.save_png("%s/%03d_%s.png" % [_out, _count, label])

# 대화를 넘기는 왼쪽 클릭
func _click() -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = CLICK_AT
		event.global_position = CLICK_AT
		Input.parse_input_event(event)
		await _wait(2)

func _press(action: String) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(2)

func _talk(label: String, presses: int, gap: int) -> void:
	for i in presses:
		await _wait(gap)
		await _snap("%s_%02d" % [label, i])
		await _click()  # 남은 글자를 다 보이고
		await _wait(6)
		await _click()  # 다음으로

func _run() -> void:
	var game := root.get_node("Game")
	game.store = SaveStore.new(SAVE_DIR)
	game.settings_path = SAVE_DIR + "settings.json"
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)  # CLICK_AT is for 1280×800
	change_scene_to_file("res://view/title.tscn")
	await _wait(60)
	await _snap("title")
	game.new_game_state_only()
	for id: String in SCENES:
		game.goto_scene(id)
		await _talk(id, TALK_PRESSES, 24)
	game.goto_world()
	await _wait(60)
	await _snap("world")
	await _battle(game)
	quit()

func _battle(game: Node) -> void:
	game.battle_dict = {}
	game.goto_battle("chiyang", "chiyang_after")
	await _wait(40)
	var view = current_scene
	await _snap("battle_sortie")
	view.begin(view.sortie.picked.duplicate())  # the recommended officers
	view.sortie.visible = false
	await _talk("battle_start", 8, 40)
	for i in 20:  # 남은 시작 대화와 조건 창
		if view.state == view.State.IDLE:
			break
		await _snap("battle_start_more")
		await _click()
		await _wait(30)
	await _wait(60)
	await _snap("battle_idle")
	view._select(view.battle.units[0])
	await _wait(60)  # 부대가 깜박인 뒤에 이동 범위가 뜬다
	await _snap("battle_move_range")
	await _press("ui_cancel")  # 기능 메뉴는 아무것도 고르지 않았을 때만 열린다
	await _wait(20)
	view._on_func_pressed()
	await _wait(20)
	await _snap("battle_func_menu")
	view.func_menu.list.right_click()  # 목록은 마우스로만 닫힌다
	await _wait(20)
	view._ask_end_turn()
	await _wait(20)
	await _snap("battle_end_turn_confirm")
	await _press("ui_cancel")
	await _wait(30)
	for tab: int in [1, 2, 0]:
		view.hud.tab = tab
		view._refresh_hud()
		await _wait(10)
		await _snap("battle_tab_%d" % tab)
	view._end_turn()
	for i in 40:
		await _wait(30)
		await _snap("battle_enemy_phase_%02d" % i)
		if view.state == view.State.IDLE:
			break

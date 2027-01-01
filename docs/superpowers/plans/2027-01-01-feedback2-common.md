# 묶음 D: 공통 화면 작업 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 모든 상자에 뇌문·구름 테두리, 대화 글자 여백, 잘 보이는 말하는 인물 표시, 가장자리 스크롤 가속, 상자 셋으로 나눈 상황판(장수·도구·저장·시스템), 막사 장면 두 곳, 개발자 모드를 넣는다.

**Architecture:** 상자 그리기는 `Hud.box_style(size)` 하나로 모은다. 장수의 고정 자료(이름, 얼굴, 병종, 무·통·지, 기본 병력)는 새 `data/officers.json`에 두고 상황판과 뒤의 출진 화면이 함께 읽는다. 개발자 모드는 편집기 실행에서만 켜지는 자동 로드 노드다.

**Tech Stack:** Godot 4.8 GDScript, 파이썬 그림 생성기(`tools/art`, Pillow), 시험은 `game/tests`(자체 실행기)와 `tools`(pytest).

**Spec:** `docs/superpowers/specs/2027-01-01-prototype2-feedback2-design.md` 3절(묶음 D). 7절 공통 제약도 따른다.

## Global Constraints

- Godot 4.8, 640×400, 정수 배율, Nearest 필터. 16색 MIX 팔레트 × 명도 1.0/0.7/0.4/0.0. HBIOS-SYS 16px 글꼴. 새 그림은 `tools/art`의 파이썬 생성 코드로 만들고 팔레트 검사(`check_palette.py`)를 통과한다.
- 모든 사용자 글은 한국어다. 시스템 창은 합니다체다.
- 마우스만으로 끝까지 할 수 있다. 키보드는 보조다.
- 확정 대사 162줄(`docs/story/chapter3-dialogue.md`)을 바꾸지 않는다. 새 대사는 [제안]으로 표시한다.
- 영걸전의 그림, 화면 캡처, 글자를 저장소에 넣지 않는다.
- 실제 저장 폴더(`%APPDATA%/Godot/app_userdata/samguk`)를 건드리지 않는다. 시험은 `user://test_tmp/`, 화면 찍기 도구는 `user://capture_tmp/`만 쓴다.
- 저장 형식을 바꾸면 전의 저장 파일도 불러와진다.
- 파이썬으로 저장소 파일을 쓸 때 `newline=''`(Windows CRLF 방지). 한국어 출력은 `PYTHONIOENCODING=utf-8`.
- 시험: `"<godot>" --headless --path game -s res://tests/run_tests.gd` (지금 398개 통과, 경고는 「no goods for shop: nowhere」 하나뿐) / `python -m pytest tools -q` (지금 46개). 새 PNG나 class_name 뒤에는 `"<godot>" --headless --path game --import`. `<godot>` = `/c/Users/Hyungmin/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`.
- 브랜치 `feedback2-common`(`battle-prototype`에서). 커밋 끝줄 `Co-Authored-By:`는 실제 작업한 모델 이름으로.

## Review Focus

1. 가장자리 띠(8px) 안에서 마우스를 누르고 떼면, 그 누름이 인물 이동이나 부대 선택으로 처리되지 않는다 → Task 4 `test_edge_press_is_not_a_click`.
2. 도구를 건넬 장수의 주머니가 가득 차 있으면 「더 가질 수 없습니다」만 뜨고 아무것도 옮겨지지 않는다 → Task 6 `test_give_to_full_bag_moves_nothing`.
3. 대화나 장면 연출 중에 상황판 단추나 F1을 눌러도 아무 일이 없다 → Task 5 `test_panel_buttons_wait_while_busy`, Task 9 `test_f1_ignored_while_busy`.
4. 여백을 늘린 뒤에도 게임 안의 모든 대사가 한 장 3줄 안에서 잘리지 않는다 → Task 2 `test_every_line_fits_the_padded_box`.
5. 개발자 모드가 꺼진 실행(내보낸 게임)에서는 F1이 아무것도 열지 않는다 → Task 9 `test_dev_menu_off_when_disabled`.

---

### Task 1: 화면 찍기 도구와 모든 상자의 테두리

**Files:**
- Create: `tools/godot/capture.gd` (화면 찍기 도구)
- Modify: `game/view/hud.gd` (`box_style` 추가), `window_style()`을 쓰는 모든 곳: `action_menu.gd`, `frame_ui.gd`, `fx.gd`, `hud.gd`, `list_menu.gd`, `title.gd`, 그리고 `shop_view.gd`가 그리는 상자
- Modify: `tools/art/export.py`(얇은 판 `frame_thin`을 `assets/ui.png`·`ui.json`에 더함)
- Test: `game/tests/test_frames.gd`(새 파일), `tools/art/test_art.py`

**Interfaces:**
- Produces: `static func Hud.box_style(size: Vector2) -> StyleBoxTexture` — `minf(size.x, size.y) >= 40`이면 `rich_style()`(6px 뇌문·구름), 아니면 같은 무늬의 얇은 판 `thin_style()`. `static func Hud.thin_style() -> StyleBoxTexture`. 뒤의 모든 작업은 상자를 그릴 때 이것만 쓴다.
- Produces: `tools/godot/capture.gd` — 실행: `"<godot>" --path game -s <저장소>/tools/godot/capture.gd -- <출력 폴더>`. 제목, 모든 이야기 장면(대화를 왼쪽 클릭으로 넘기며), 도시 지도, 치양 전투(시작 대화, 조건 창, 이동 범위, 기능 메뉴, 턴 종료 확인, 적군 차례)를 640×400 PNG로 찍는다. 저장은 `user://capture_tmp/`에만. 뒤의 작업은 그림이 바뀌면 이 도구로 찍어 보고서에 붙인다.

- [ ] **Step 1: 실패하는 시험을 쓴다** (`test_frames.gd`)

```gdscript
func test_box_style_by_size():
	var rich := Hud.rich_style(); var thin := Hud.thin_style()
	eq(Hud.box_style(Vector2(120, 80)).region_rect, rich.region_rect)
	eq(Hud.box_style(Vector2(200, 30)).region_rect, thin.region_rect)
	eq(Hud.box_style(Vector2(40, 40)).region_rect, rich.region_rect)
	ok(thin.region_rect != rich.region_rect)

func test_no_view_draws_the_old_window():
	for f in DirAccess.get_files_at("res://view"):
		if f.ends_with(".gd") and f != "hud.gd":
			ok(not FileAccess.get_file_as_string("res://view/" + f).contains("window_style()"), f)
```

- [ ] **Step 2: 시험이 실패하는지 본다** — `box_style`이 없다는 오류.
- [ ] **Step 3: `tools/art/export.py`에 `frame_thin`을 만든다.** 뇌문 한 줄이 든 3~4px 판, 모서리는 `frame_rich`와 같은 색 규칙(K 바깥, 뇌문 Y). `ui.json`에 `frame_thin: {rect, slice}`. `test_art.py`에 팔레트 검사와 `frame_thin`이 `frame_rich`보다 얇다는 검사를 더한다.
- [ ] **Step 4: `Hud.thin_style()`·`Hud.box_style()`을 만들고, 모든 `draw_style_box(_window, r)`를 `draw_style_box(Hud.box_style(r.size), r)`로 바꾼다.** `Hud.window_style()`은 남기되 `hud.gd` 밖에서는 쓰지 않는다. 테두리가 두꺼워져 글자나 그림이 테두리에 닿는 상자는 안쪽 위치를 옮긴다(상자 크기는 필요하면 키운다). 상황판(`FrameUi.PANEL`)과 아래 띠(`BAND` 칸)도 포함한다. 대화창은 이미 뇌문 테두리다.
- [ ] **Step 5: 화면 찍기 도구를 만들고 찍어 본다.** 전과 후 화면을 보고서에 붙이고, 글자와 테두리가 겹치는 곳이 없는지 적는다.
- [ ] **Step 6: 모든 시험을 돌린다** — GDScript 전부 통과, pytest 전부 통과.
- [ ] **Step 7: 커밋** `feat: 모든 상자에 뇌문 테두리, 화면 찍기 도구`

### Task 2: 대화창 글자 여백

**Files:**
- Modify: `game/view/dialog_box.gd` (상수), `game/rules/dialog_layout.gd` (`MAX_WIDTH`, `NARRATION_WIDTH`)
- Test: `game/tests/test_dialog_padding.gd`(새 파일)

**Interfaces:**
- Produces: `const DialogBox.TEXT_INSET := 14` — 상자 바깥선에서 글자까지의 최소 거리(6px 테두리 + 8px 여백). `static func DialogBox.text_rect(has_face: bool) -> Rect2` — 상자 안에서 글자가 놓일 수 있는 칸(상자 좌표).

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_text_rect_keeps_8px_inside_the_border():
	var box := Rect2(Vector2.ZERO, DialogBox.SIZE)
	for face in [true, false]:
		ok(box.grow(-DialogBox.TEXT_INSET).encloses(DialogBox.text_rect(face)), str(face))

func test_every_line_fits_the_padded_box():
	# data/scenes/*.json 의 say·narrate 글과 data/maps/*.json 의 start_talk·events·retreat_line·win·lose talk 글 전부
	for line in _all_lines():
		for page in DialogLayout.pages(line.text, line.has_face):
			ok(page.size() <= DialogLayout.LINES, line.text)
			for row in page:
				ok(Hud.FONT.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, Hud.FONT_SIZE).x
						<= DialogBox.text_rect(line.has_face).size.x, row)
```

  (`DialogLayout`에 지금 한 장을 나누는 함수가 다른 이름이면 그 이름을 쓴다. `_all_lines()`는 이 시험 파일 안의 도우미다.)
- [ ] **Step 2: 시험이 실패하는지 본다** — 지금 본문 셋째 줄 아래가 테두리 안쪽에서 2px이다.
- [ ] **Step 3: 고친다.** `NAME_AT`, `BODY_AT`, `NARRATION_AT`, `MARK_AT`를 `TEXT_INSET` 안으로 옮기고, 세 줄이 들어가지 않으면 `SIZE.y`를 키운다. 키우면 `TOP_Y`, `BOTTOM_Y`를 맞춰 두 창이 `FrameUi.WINDOW`(8,8,448,352) 안에 그대로 들어가게 하고, 꼬리(`TAIL_*`)와 전투 대화 창 위치도 맞춘다. `DialogLayout.MAX_WIDTH`·`NARRATION_WIDTH`를 `text_rect`의 너비와 같게 한다. 얼굴 그림(64×80)은 글자가 아니므로 이 규칙 밖이다.
- [ ] **Step 4: 시험을 돌린다** — 전부 통과. 줄바꿈이 바뀌어 기존 시험의 기대값이 깨지면, 기대값만 새 줄바꿈으로 고치고 보고서에 적는다.
- [ ] **Step 5: 화면을 찍어 보고서에 붙인다** (이야기 장면 위·아래 창, 해설, 전투 대화).
- [ ] **Step 6: 커밋** `feat: 대화창 글자를 테두리에서 8px 띄움`

### Task 3: 말하는 인물 표시

**Files:**
- Modify: `tools/art/story_ui.py` (`MARKER`), `game/view/actor_sprite.gd`
- Test: `tools/art/test_art.py`, `game/tests/test_scene_view.gd`(또는 actor 시험이 있는 파일)

**Interfaces:**
- Produces: `const ActorSprite.MARKER_BOB: Array[int]` — 한 프레임마다의 위로 올림(0, -1, -2). 한 바퀴 60프레임(약 1초). `static func ActorSprite.marker_lift(frame: int) -> int`.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_marker_bobs_two_pixels_once_a_second():
	eq(ActorSprite.MARKER_BOB.size(), 60)
	eq(ActorSprite.MARKER_BOB.min(), -2); eq(ActorSprite.MARKER_BOB.max(), 0)
	eq(ActorSprite.marker_lift(0), ActorSprite.marker_lift(60))
```

  ```python
  def test_marker_has_black_outline():
      # marker 그림의 불투명 픽셀 가운데, 투명 픽셀과 맞닿은 것은 모두 K(검정)
  ```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** `MARKER`를 K 1px 테두리가 둘린 삼각형으로 다시 그린다(안쪽은 지금 노랑). `MARKER_BOB`은 0에서 -2까지 천천히 올라갔다 내려오는 60칸(예: 0을 15프레임, -1을 15, -2를 15, -1을 15). 말하는 동안 표시의 y에 `marker_lift(frame)`을 더한다. 인물의 깡충(hop)과는 따로 움직인다.
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 6: 커밋** `feat: 말하는 인물 표시에 검은 테두리와 오르내림`

### Task 4: 가장자리 스크롤 가속

**Files:**
- Modify: `game/view/scene_view.gd` (`push_dir`, 스크롤, `_unhandled_input`), `game/view/world_view.gd`, `game/view/cursor.gd`, `game/view/battle_view.gd`(눌림 처리)
- Test: `game/tests/test_edge_scroll.gd`(새 파일)

**Interfaces:**
- Produces: `const SceneView.HELD_MULT := 2`. `static func SceneView.push_step(held: bool) -> int` — `PUSH`(지금 값) × (held이면 2). 도시 지도도 이것을 쓴다. 전투 `Cursor`: `const SCROLL_FRAMES := 8`은 두고, 눌린 동안에는 `SCROLL_FRAMES / HELD_MULT`(=4)프레임마다 한 칸.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_held_push_is_twice_as_fast():
	eq(SceneView.push_step(true), SceneView.push_step(false) * 2)

func test_cursor_scrolls_every_4_frames_when_held():
	# Cursor를 마우스가 오른쪽 가장자리에 있는 상태로 두고, 왼쪽 단추 눌림 유무로 16프레임 돌려 스크롤 칸 수를 센다
	eq(cells_held, 4); eq(cells_free, 2)

func test_edge_press_is_not_a_click():
	# 이야기 장면: 창 오른쪽 가장자리 4px 안에서 눌렀다 뗀다 → 주인공의 목표 칸(_goal) 그대로, 걷지 않는다
	# 전투: 지도 가장자리 띠에서 눌렀다 뗀다 → 선택된 부대 없음, state == IDLE
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 가장자리 띠(`push_dir`나 `MapView.edge_direction`이 0이 아닌 곳)에서 시작한 왼쪽 단추 누름은 클릭으로 처리하지 않고 소비한다(`set_input_as_handled`). 눌려 있는 동안만 2배다. 가장자리 띠 밖에서 시작한 누름은 지금과 같다. 마우스가 창 밖으로 나가면 지금처럼 멈춘다.
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 커밋** `feat: 가장자리에서 누르고 있으면 두 배로 스크롤`

### Task 5: 장수 자료와 상황판

**Files:**
- Create: `game/data/officers.json`, `game/view/officer_view.gd`(장수 열람)
- Modify: `game/view/frame_ui.gd`(상자 셋과 2×2 단추), `game/view/scene_view.gd`·`game/view/world_view.gd`(단추 처리), `game/view/func_menu.gd`(「저장」·「시스템」 갈래를 따로 열 수 있게), `tools/art/story_ui.py`(쓰지 않게 된 아이콘 네 개 제거)
- Test: `game/tests/test_frame_panel.gd`(새 파일), `game/tests/test_menus.gd`

**Interfaces:**
- Produces: `game/data/officers.json` — `{"<id>": {"name", "face", "cls", "might", "lead", "int", "troops"}}`. 지금의 장수 넷: 근초고왕 기병 82/92/78 병력 600, 근구수 기병 80/76/60 500, 막고해 보병 74/72/72 500, 고흥 박사 30/54/90 300(무·통과 병력은 `data/maps/chiyang.json`, 지력은 인물 설계서 5.1절. 고흥의 무력은 chiyang.json의 30을 따른다). `items.json`의 `officer_names`는 이 파일의 `name`으로 옮기고, 읽는 곳을 모두 바꾼다. 묶음 C가 여섯 명을 더한다.
- Produces: `const FrameUi.BUTTONS: Array[String] = ["장수", "도구", "저장", "시스템"]`, `static func FrameUi.button_rect(i: int) -> Rect2`, `static func FrameUi.button_at(pos: Vector2) -> String`, `signal FrameUi.button_pressed(which: String)`. `FrameUi.show_info(...)`에 `level: int`를 더한다.
- Produces: `FuncMenu.open_save() -> String`(저장, 불러오기), `FuncMenu.open_system() -> String`(속도, 효과음, 게임 종료). 돌려주는 값은 `open()`과 같다. 전투의 기능 메뉴(`open(true)`)는 지금 그대로다.
- Produces: `OfficerView.open(ids: Array[String]) -> void`(coroutine, 닫히면 끝남) — 장수 목록에서 고르면 그 장수의 얼굴, 이름, 병종, 레벨, 경험치, 무력, 통솔, 지력, 병력(기본 + 레벨 × `troops_per_level`), 장비, 소지품을 보인다. 오른쪽 단추나 「닫기」로 닫는다.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_panel_has_three_boxes_and_four_words():
	eq(FrameUi.BUTTONS, ["장수", "도구", "저장", "시스템"])
	for i in 4:
		ok(FrameUi.PANEL.encloses(FrameUi.button_rect(i)))
		eq(FrameUi.button_at(FrameUi.button_rect(i).get_center()), FrameUi.BUTTONS[i])
	eq(FrameUi.button_at(Vector2(10, 10)), "")

func test_officers_json_has_the_four():
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/officers.json"))
	eq(d.geunchogo.name, "근초고왕"); eq(d.geunchogo.int, 78); eq(d.goheung.cls, "scholar")

func test_each_button_opens_its_screen():
	# 한성 마을에서 button_pressed 를 보내 본다: 장수 → OfficerView 열림, 저장 → 저장·불러오기 목록, 시스템 → 속도·효과음·게임 종료 목록
	# 도구는 Task 6 전까지 아무 일도 하지 않는다

func test_panel_buttons_wait_while_busy():
	# 장면 연출(script) 중에 button_pressed("장수") → 아무 창도 열리지 않음
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 상황판은 위(얼굴), 가운데(금, 「레벨 8」, 「영토 한성」), 아래(2×2 글자 단추) 세 상자를 `Hud.box_style`로 그린다. 이름(근초고왕)은 얼굴 상자 안 아래에 둔다. 단추에 마우스를 올리면 지금 메뉴의 고르기 표시와 같은 방식으로 밝힌다. 도시 지도도 같은 상황판을 쓴다.
- [ ] **Step 4: 모든 시험을 돌린다.** `items.json` 키를 옮겨 깨지는 시험은 새 위치로 고친다.
- [ ] **Step 5: 화면을 찍어 보고서에 붙인다** (상황판, 장수 열람, 저장, 시스템).
- [ ] **Step 6: 커밋** `feat: 상자 셋으로 나눈 상황판, 장수 열람`

### Task 6: 도구 정리

**Files:**
- Create: `game/rules/bag_ops.gd`, `game/view/items_view.gd`
- Modify: `game/view/scene_view.gd`·`game/view/world_view.gd`(「도구」 단추)
- Test: `game/tests/test_bag_ops.gd`(새 파일)

**Interfaces:**
- Consumes: `GameState.bag`, `GameState.BAG_SIZE`(4), `FrameUi.button_pressed`.
- Produces: `static func BagOps.give(state: GameState, from: String, index: int, to: String) -> String` — 성공이면 `""`, 받는 장수의 주머니가 `BAG_SIZE`면 `"full"`(아무것도 옮기지 않음), `from == to`면 `"same"`. `static func BagOps.drop(state: GameState, officer: String, index: int) -> void`.
- Produces: `ItemsView.open(state: GameState) -> void`(coroutine). 흐름: 장수 고르기 → 그 장수의 소모품 목록(없으면 「도구가 없습니다」) → 도구 고르기 → 「건네기 / 버리기」 → 건네기면 받을 장수 고르기(가득 차면 「더 가질 수 없습니다」) / 버리기면 「'약초'를 버립니다. 괜찮습니까?」 예·아니오. 오른쪽 단추는 한 단계 뒤로.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_give_moves_one_item():
	var s := GameState.new_game(Game.items)
	s.bag.geunchogo = ["yakcho", "takju"]; s.bag.geungusu = []
	eq(BagOps.give(s, "geunchogo", 1, "geungusu"), "")
	eq(s.bag.geunchogo, ["yakcho"]); eq(s.bag.geungusu, ["takju"])

func test_give_to_full_bag_moves_nothing():
	var s := GameState.new_game(Game.items)
	s.bag.geunchogo = ["yakcho"]; s.bag.geungusu = ["yakcho", "yakcho", "yakcho", "yakcho"]
	eq(BagOps.give(s, "geunchogo", 0, "geungusu"), "full")
	eq(s.bag.geunchogo.size(), 1); eq(s.bag.geungusu.size(), 4)

func test_drop_removes_one():
	var s := GameState.new_game(Game.items)
	s.bag.goheung = ["yakcho", "tangyak"]
	BagOps.drop(s, "goheung", 0)
	eq(s.bag.goheung, ["tangyak"])

func test_items_view_flow():
	# ItemsView 를 열어 근초고왕 → 약초 → 건네기 → 근구수 를 마우스 클릭으로 고르면 근구수 주머니에 약초
	# 빈 주머니 장수를 고르면 「도구가 없습니다」 창
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 만든다.** 창과 목록은 지금 `ListMenu`와 확인 창 방식을 쓰고, 상자는 `Hud.box_style`로 그린다. 바뀐 주머니는 저장하면 남는다(`GameState.bag` 그대로).
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 6: 커밋** `feat: 상황판 도구 정리(건네기, 버리기)`

### Task 7: 막사 그림

**Files:**
- Modify: `tools/art/iso_art.py`나 `special.py`(막사 안 바닥, 천막 벽, 지도 탁자, 의자), `tools/art/people.py`(근초고왕·고국원왕 앉은 모습), `tools/art/export.py`
- Test: `tools/art/test_art.py`

**Interfaces:**
- Produces: 장면 데이터에서 쓸 수 있는 건물 종류 `tent_inside`(바닥 칸과 벽), 소품 `map_table`(2×2칸 이상, footprint 있음), `chair`(1칸). 인물 그림 `geunchogo_seated`, `gogugwon_seated`(기존 조형과 같은 24×32 틀, 정면 한 방향 `dl`). 정확한 키 이름은 지금 `assets/story/*.json`의 규칙을 따른다.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 새 그림 키가 모두 있고, 팔레트 검사를 통과하고, 앉은 조형이 서 있는 조형과 같은 크기라는 pytest.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 그린다.** 천막은 거친 삼베 느낌의 명도 두 단계 줄무늬, 백제 막사는 노랑·갈색 장식, 고구려 막사는 빨강·짙은 빨강 장식(인물 설계서 4.2절). 지도 탁자 위에는 줄과 점으로 된 지도(글자 없음). 의자는 등받이 있는 나무 의자. 그림이 정해지지 않은 부분은 지금 한성 궁 실내의 그림 규칙(벽 높이, 칸 크기 32×16)을 따른다.
- [ ] **Step 4: 시험을 돌리고, 가져오기(`--import`)를 한다.**
- [ ] **Step 5: 그림 미리보기 PNG를 보고서에 붙인다.**
- [ ] **Step 6: 커밋** `art: 막사 안, 지도 탁자, 의자, 앉은 왕`

### Task 8: 막사 장면 배치

**Files:**
- Modify: `game/data/scenes/chiyang_camp.json`, `game/data/scenes/goguryeo_camp.json`
- Test: `game/tests/test_camps.gd`(새 파일)

**Interfaces:**
- Consumes: Task 7의 `tent_inside`, `map_table`, `chair`, `*_seated`.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_leader_sits_at_the_far_end():
	for scene in [["chiyang_camp", "geunchogo"], ["goguryeo_camp", "gogugwon"]]:
		var d := SceneView.read_scene(scene[0])
		var chair := _prop(d, "chair"); var leader := _actor(d, scene[1])
		eq(leader.cell, chair.cell)
		# 의자는 막사 안쪽(쿼터뷰 오른쪽 위): 의자 칸의 y가 모든 장수 칸의 y보다 작다
		ok(_actors_but(d, scene[1]).all(func(a): return a.cell[1] > chair.cell[1]))

func test_officers_line_both_sides_of_the_table():
	# 우두머리 아닌 장수들이 지도 탁자의 왼쪽 줄과 오른쪽 줄(탁자의 x 범위 바깥)에 나뉘어 서고, 각 줄의 x가 같다

func test_confirmed_lines_unchanged():
	# 두 장면의 say 글이 바꾸기 전과 같다(이 시험 파일에 바꾸기 전 글 목록을 적어 둔다)
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 두 장면을 막사 안으로 바꾼다. 가운데 지도 탁자, 안쪽(오른쪽 위) 의자에 앉은 우두머리, 탁자 양옆 통로를 따라 마주 선 장수, 입구 쪽에 병사. 장면 연출의 `walk`가 새 배치에서 막히면 걷는 길(목표 칸)만 고친다. 대사(`say`, `narrate`)는 한 글자도 바꾸지 않는다. 사관은 치양 막사 입구 곁에 서 있게 한다(말 없음). 출구와 주인공 시작 칸도 새 배치에 맞춘다.
- [ ] **Step 4: 모든 시험을 돌린다.** 장면 사슬 자동 실행 시험(`test_scene_chain.gd`)이 통과해야 한다.
- [ ] **Step 5: 화면을 찍어 보고서에 붙인다** (두 막사, 대화 중 한 장씩).
- [ ] **Step 6: 커밋** `feat: 치양과 고구려 막사를 막사 안 배치로`

### Task 9: 개발자 모드

**Files:**
- Create: `game/autoload/dev_menu.gd`(자동 로드 `Dev`), `project.godot`에 자동 로드 등록, 입력 `dev_menu`(F1)
- Modify: `game/view/battle_view.gd`(개발자 명령을 받는 함수), `game/rules/battle_state.gd`(필요하면)
- Test: `game/tests/test_dev_menu.gd`(새 파일)

**Interfaces:**
- Produces: `Dev.enabled: bool` — 시작 때 `OS.is_debug_build()`. 시험은 값을 바꿔 쓴다.
- Produces: `Dev.entries(where: String) -> Array[String]` — `where`는 `"battle"`·`"scene"`·`"world"`. 전투: `["즉시 승리", "즉시 패배", "적 차례 건너뛰기", "턴 이동", "아군 병력 가득", "금 +1000", "장면 고르기"]`, 나머지: `["금 +1000", "장면 고르기"]`.
- Produces: `BattleView.dev_win()`, `dev_lose()`, `dev_skip_enemy()`, `dev_goto_turn(turn: int)`, `dev_full_troops()`. 즉시 승리·패배는 보통 결과와 같은 흐름을 탄다(결과 대화, 「승리하였습니다!」, 금, 경험치, 다음 장면).
- 장면 고르기: 모든 `data/scenes/*.json`(시험용 `test_*` 제외), 「도시 지도」, 「치양 전투」.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_entries_by_place():
	eq(Dev.entries("battle")[0], "즉시 승리"); eq(Dev.entries("scene"), ["금 +1000", "장면 고르기"])

func test_dev_win_runs_the_victory_flow():
	# 치양 전투를 열고 dev_win() → 결과 대화를 넘기면 Game.state.gold 가 reward_gold(200)만큼 늘고, Game.last_change 가 승리 뒤 장면

func test_goto_turn_sets_the_turn():
	# dev_goto_turn(7) → battle.turn == 7, 아군 차례, 패배 조건(20턴)은 그대로 검사됨

func test_f1_ignored_while_busy():
	# 전투 대화(state == TALK) 중 dev_menu 입력 → 메뉴 열리지 않음

func test_dev_menu_off_when_disabled():
	Dev.enabled = false
	# dev_menu 입력 → 메뉴 열리지 않음
	Dev.enabled = true
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 만든다.** 메뉴는 `ListMenu`를 쓰고 `Hud.box_style` 상자에 「개발자」 제목을 단다. 턴 이동은 위아래 화살표로 수를 고르는 작은 창(1~제한 턴). 금 +1000은 `Game.state.gold`에 더하고 상황판을 다시 그린다. 메뉴가 열려 있는 동안 아래 화면은 입력을 받지 않는다.
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 커밋** `feat: 편집기 실행 전용 개발자 모드(F1)`

### Task 10: 기록

**Files:**
- Modify: `docs/planning-log.md`(50번), 설계서 3절에 만든 결과의 바뀐 값 표시

- [ ] **Step 1: 기획 기록 50번을 쓴다.** 2027-01-01의 사용자 결정: 묶음 넷과 순서, 아군은 장수로만, 적은 병종별 얼굴, 동맹·친한 나라 땅 밝기와 안내 문구, 한 장의 지도를 여러 장에 걸쳐, 가장자리 2배, 상황판 도구, 출진 흐름 두 가지와 치양 고정 장수, 장수 규모표(설계서 부록 A), 새 가상 장수는 물건 없이. 형식은 49번과 같다.
- [ ] **Step 2: 설계서 3절에서 만든 값이 제안과 다르면(예: 대화창 높이, 얇은 판 두께) 그 줄 끝에 `(바뀜: …)`을 단다.**
- [ ] **Step 3: 커밋** `docs: 기획 기록 50, 묶음 D 결과 반영`

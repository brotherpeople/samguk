# 시제품 2: 이야기 장면 틀 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 서술 → 한성 궁 → 한성 마을과 도구상 → 도시 지도 → 치양 진영 → 치양 전투 → 뒷이야기 → 끝 화면을 마우스만으로 이어 할 수 있게 한다. 기능 메뉴(속도, 저장, 불러오기, 게임 종료)도 넣는다.

**Architecture:** 순수 규칙은 `game/rules/`에 둔다. 쿼터뷰 좌표, 걷기 길, 주민 움직임, 대본 진행, 대화 쪽 나누기, 게임 상태와 상점, 저장, 도시 지도가 여기에 들어가고, 모두 헤드리스 테스트로 확인한다. 화면은 `game/view/`에 둔다. 처음 화면, 이야기 장면, 대화창, 상점, 도시 지도, 기능 메뉴를 만들고 전투 화면에 메뉴와 장면 이동을 붙인다. 장면 사이 이동과 전역 상태는 자동 로드 `Game`이 맡는다. 장면과 대사는 `game/data/scenes/*.json`에 둔다. 그림과 소리는 `tools/art`와 `tools/sfx`의 파이썬 스크립트가 만든다.

**Tech Stack:** Godot 4.8 GDScript, Python 3.12 + Pillow

**Spec:** `docs/superpowers/specs/2026-12-29-story-scenes-prototype-design.md`(우선). 화면 규칙은 `docs/superpowers/specs/2026-12-27-battle-prototype-design.md`를 따른다.

## Global Constraints

- 팔레트: 16색 MIX(K 110, B 421, b A63, s DA7, w FEC, G 232, g 562, l 994, N 124, n 358, c 8BC, r C31, R 611, y EB3, H 443, h BA9, 각 자리 ×17)와, 그 색에 밝기(1.0, 0.7, 0.4, 0.0)를 곱한 색만 화면에 쓴다.
  - PNG는 밝은 16색만 쓴다.
  - 이름에 `_dark_`가 든 파일은 0.7 색만, `_dim_`이 든 파일은 0.4 색만 쓴다.
- 반투명, 그라데이션, 이징, 확대·축소, 입자 효과는 쓰지 않는다. 640×400, 정수 배율, Nearest, 픽셀 스냅.
- 글자는 HBIOS-SYS 16px로 쓰고 안티앨리어싱을 끈다. 한글 한 자는 16px, ASCII 한 자는 8px 폭이다.
- 이동 속도는 세 단계(느림, 보통, 빠름)다.
  - 전투와 도시 지도: 프레임당 2, 4, 8px
  - 쿼터뷰: 프레임당 (2,1), (4,2), (8,4)px
  - 처음 값은 보통(인덱스 1)이다.
- 쿼터뷰 바닥 한 칸은 32×16px다. 이웃 칸 중심 사이는 (16, 8)px다.
- 화면 틀
  - 장면 창: Rect2(8, 8, 448, 352)
  - 오른쪽 칸: Rect2(464, 4, 172, 356)
  - 아래 띠: Rect2(4, 364, 632, 32), 세 칸
  - 전투 화면 배치는 바꾸지 않는다.
- 마우스만으로 끝까지 할 수 있어야 한다. 왼쪽 클릭은 고르기와 넘기기, 오른쪽 클릭은 닫기다. 오른쪽 단추를 누르고 있으면 대화를 빠르게 넘긴다. 전투의 기존 키 조작은 그대로 둔다.
- 하지 않는 것
  - 확인 창, 느낌표, 갈 곳 화살표
  - 영걸전과 사극에서 그림, 이름, 문구 가져오기
- 돈 단위는 G다. 처음 돈은 500G다.
- 데이터 파일은 UTF-8, LF로 쓴다. 파이썬으로 쓸 때는 `newline=''` 또는 `newline="\n"`을 준다.
- 테스트 명령. 지금 통과하는 수는 GDScript 104개, 파이썬 15개다.
  - 새 `class_name`, PNG, wav를 더한 뒤에는 테스트 전에 반드시 `<godot> --headless --path game --import`를 먼저 돌린다. 하지 않으면 새 클래스와 그림이 로드되지 않는다.
  - GDScript: `<godot> --headless --path game -s res://tests/run_tests.gd`
  - 파이썬: `python -m pytest tools -q`
  - 장면 실행 확인: `<godot> --headless --path game --quit-after 300`
  - `<godot>`는 `/c/Users/Hyungmin/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`다.

## Review Focus

- 걷는 도중(대화가 시작되거나 문 칸에 들어설 때) 클릭이 새로 들어오면, 주인공이 칸 사이에 멈추거나 두 장면이 겹쳐 열리면 안 된다. Task 12에 테스트가 있다.
- 돌아다니는 주민이 주인공의 다음 칸으로 들어와 길이 막히면, 주인공은 길을 다시 찾거나 그 자리에서 멈춰야 한다. 겹쳐 서면 안 된다. Task 4와 12에 테스트가 있다.
- 저장 파일이 없거나 깨진 칸을 불러오면 아무 일도 일어나지 않아야 한다. 오류로 멈추면 안 된다. Task 6에 테스트가 있다.
- 전투를 불러온 뒤 행동을 마친 부대, 숨은 매복, 깃발 붕괴 여부가 저장 전과 같아야 한다. Task 7에 테스트가 있다.
- 메뉴나 상점 목록이 열린 동안 들어온 클릭이 뒤의 장면(걷기, 말 걸기)으로 새어 들어가면 안 된다. Task 11과 14에 테스트가 있다.

## 파일 구조

| 파일 | 맡는 일 |
|---|---|
| `game/rules/iso.gd` (`Iso`) | 칸 ↔ 화면 픽셀, 그리는 순서, 방향 |
| `game/rules/scene_grid.gd` (`SceneGrid`) | 장면의 걸을 수 있는 칸, 길 찾기 |
| `game/rules/wander.gd` (`Wander`) | 주민의 다음 걸음 고르기 |
| `game/rules/script_runner.gd` (`ScriptRunner`) | 대본 명령을 차례로 내주기 |
| `game/rules/dialog_layout.gd` (`DialogLayout`) | 대사 쪽 나누기, 창 위아래 |
| `game/rules/game_state.gd` (`GameState`) | 돈, 장비, 소모품, 지금 장면, 열린 도시, 저장용 사전 |
| `game/rules/shop.gd` (`Shop`) | 사기 |
| `game/rules/settings.gd` (`Settings`) | 속도와 효과음 설정, 파일 저장 |
| `game/rules/save_store.gd` (`SaveStore`) | 저장 칸 세 개 읽고 쓰기 |
| `game/rules/world_map.gd` (`WorldMap`) | 도시, 길, 영토, 걷기 점 |
| `game/rules/battle_state.gd` | `to_dict()` / `from_dict()` 추가 |
| `game/data/items.json` | 장비와 소모품 정의, 시작 장비 |
| `game/data/world.json` | 도시, 길, 영토 |
| `game/data/scenes/*.json` | 장면 지도, 등장인물, 대본 |
| `game/autoload/game.gd` (자동 로드 `Game`) | 전역 상태, 설정, 장면 바꾸기 |
| `game/view/title.tscn`, `title.gd` | 처음 화면(새로 시작, 불러오기, 게임 종료). 새 주 장면 |
| `game/view/frame_ui.gd` (`FrameUi`) | 이야기 장면의 오른쪽 칸과 아래 띠 |
| `game/view/list_menu.gd` (`ListMenu`) | 세로 목록 하나(상점, 장수 고르기, 기능 메뉴, 저장 칸) |
| `game/view/func_menu.gd` (`FuncMenu`) | 기능 메뉴와 그 아래 목록 |
| `game/view/scene_view.gd`, `scene.tscn` | 쿼터뷰 장면, 걷기, 주민, 대본 실행 |
| `game/view/actor_sprite.gd` (`ActorSprite`) | 사람 조형 4방향 걷기 |
| `game/view/dialog_box.gd` (`DialogBox`) | 대화창과 서술 창 |
| `game/view/shop_view.gd` (`ShopView`) | 상점 흐름 |
| `game/view/world_view.gd`, `world.tscn` | 도시 이동 지도 |
| `game/view/battle_view.gd`, `hud.gd`, `fx.gd`, `unit_sprite.gd` | 메뉴, 조건 창, 얼굴, 속도, 장면 이동 붙이기 |
| `game/view/palette_fade.gdshader` | 어두운 영역도 제 단계를 지키며 어두워지기 |
| `tools/art/iso_art.py` | 바닥 타일과 소품 조각 |
| `tools/art/people.py` | 사람 조형 |
| `tools/art/faces.py` | 얼굴 |
| `tools/art/world_art.py` | 도시 지도와 도시 표시 |
| `tools/art/story_ui.py` | 대화창 무늬, 아이콘, 제목 글씨, 삽화 |

---

### Task 1: 팔레트 검사 확장과 그림 시안

**Files:**
- Modify: `tools/art/check_palette.py`, `tools/art/export.py`, `tools/art/test_art.py`
- Create: `tools/art/iso_art.py`, `tools/art/people.py`, `tools/art/faces.py`, `tools/art/world_art.py`, `tools/art/story_ui.py`
- Output: `tools/art/preview_story.png`. `.gitignore`에 더해 저장소에 넣지 않는다.

**Interfaces:**
- Produces
  - `people.person(who: str, facing: str, frame: int) -> Image` (24×32). `facing`은 `"dr" | "dl" | "ur" | "ul"`.
  - `faces.face(who: str) -> Image` (64×80)
  - `iso_art.tile(kind: str) -> Image` (32×16 마름모)
  - `iso_art.prop(kind: str) -> (Image, footprint: list[tuple[int,int]], anchor: tuple[int,int])`
  - `story_ui.dialog_frame(w, h) -> Image`
  - `world_art.world(dark: bool) -> Image`

- [ ] **Step 1: 실패하는 테스트를 쓴다** (`tools/art/test_art.py`)

```python
def test_dim_colours_only_pass_in_dim_files(tmp_path):
    from palette import MIX, scaled
    c = scaled(MIX["w"], 0.4) + (255,)
    for name, bad in (("x_dim_a.png", 0), ("x.png", 1)):
        Image.new("RGBA", (1, 1), c).save(tmp_path / name)
    assert {p.name for p, *_ in check_palette.check(tmp_path)} == {"x.png"}

def test_person_has_four_redrawn_directions():
    import people
    ims = [people.person("geunchogo", f, 0) for f in ("dr", "dl", "ur", "ul")]
    assert all(im.size == (24, 32) for im in ims)
    assert ims[1].tobytes() != ims[0].transpose(Image.FLIP_LEFT_RIGHT).tobytes()

def test_face_size():
    import faces
    assert faces.face("geunchogo").size == (64, 80)
```

- [ ] **Step 2: 실행해서 실패를 확인한다.** `python -m pytest tools -q`가 위 셋에서 실패해야 한다.
- [ ] **Step 3: 검사를 넓힌다.** `check_palette.check`에서 이름에 `_dim_`이 든 파일은 `scaled(c, 0.4)` 집합으로 검사한다.
- [ ] **Step 4: 시안 그림을 만든다.** 아래 다섯 가지만 그린다. 고증 기준은 설계 6.2절과 6.3절을 따른다.
  1. 근초고왕 조형 4방향 × 걷기 2프레임. 자주색 큰 소매 옷, 금꽃 장식의 검은 관, 파란 망토.
  2. 근초고왕 얼굴
  3. 마을 한 구석: 흙길, 흙마당, 풀 타일과 초가, 반움집, 기와 관청, 토성 한 토막, 목조 성문, 큰 항아리, 우물
  4. 대화창 테두리와 무늬. 연꽃무늬 수막새와 산수무늬 벽돌에서 새로 딴다.
  5. 도시 지도의 한성 둘레 부분, 밝은 것과 `_dark_` 둘 다

  `export.py`에 `story_preview()`를 더해 이 다섯을 4배로 늘린 한 장을 `tools/art/preview_story.png`로 저장한다. 이 단계에서는 `game/assets`에 넣지 않는다.
- [ ] **Step 5: 실행해서 통과를 확인한다.** `python -m pytest tools -q`가 모두 통과하고, `python tools/art/export.py`가 오류 없이 끝나야 한다.
- [ ] **Step 6: 커밋한다.** `git commit -m "art: 이야기 장면 시안(조형, 얼굴, 마을, 대화창, 지도)"`

### Task 2: 사용자 시안 검토 (멈춤 지점)

- [ ] **Step 1:** 실행자는 여기서 멈춘다. `tools/art/preview_story.png`를 사용자에게 보이고, 세 가지를 확인받는다.
  - 타일 32×16과 조형 24×32 크기
  - 한국풍과 고증
  - 대화창 무늬
- [ ] **Step 2:** 바꾸라는 말이 있으면 Task 1의 그림을 고친다. 크기가 바뀌면 이 계획의 Global Constraints와 `Iso` 상수 두 곳만 바꾼다. 확인받기 전에는 Task 9로 가지 않는다. Task 3~8은 그림과 상관없으므로 진행해도 된다.

### Task 3: 쿼터뷰 좌표와 걷기 길

**Files:**
- Create: `game/rules/iso.gd`, `game/rules/scene_grid.gd`, `game/tests/test_iso.gd`

**Interfaces:**
- Produces
  - `Iso.TILE_W := 32`, `Iso.TILE_H := 16`
  - `static func Iso.to_px(c: Vector2i) -> Vector2i`: 칸 중심. `((c.x - c.y) * 16, (c.x + c.y) * 8)`
  - `static func Iso.to_cell(p: Vector2i) -> Vector2i`: 마름모 안의 점이면 그 칸
  - `static func Iso.depth(c: Vector2i) -> int`: 그리는 순서. 클수록 앞이고, 값은 `c.x + c.y`다.
  - `static func Iso.facing(from: Vector2i, to: Vector2i) -> String`
    - (+1,0)은 `"dr"`, (0,+1)은 `"dl"`, (-1,0)은 `"ul"`, (0,-1)은 `"ur"`
    - 이웃이 아니면 가장 가까운 방향을 준다.
  - `static func Iso.step_px(speed: int) -> Vector2i`: 속도 0, 1, 2에서 (2,1), (4,2), (8,4)
  - `SceneGrid.new(size: Vector2i, blocked: Array[Vector2i])`
  - `SceneGrid.walkable(c: Vector2i, occupied: Array[Vector2i] = []) -> bool`
  - `SceneGrid.path(from: Vector2i, to: Vector2i, occupied: Array[Vector2i] = []) -> Array[Vector2i]`
    - 시작 칸은 빼고 도착 칸은 넣는다.
    - 길이 없거나 도착 칸이 막혔으면 `[]`를 준다.
    - 이웃은 격자 4방향(화면에서는 사선 4방향)이다. 가장 짧은 길을 BFS로 찾는다.
    - 같은 길이면 (+1,0), (0,+1), (-1,0), (0,-1) 순으로 먼저 간다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_to_px_and_back():
	eq(Iso.to_px(Vector2i(1, 0)), Vector2i(16, 8))
	eq(Iso.to_px(Vector2i(0, 1)), Vector2i(-16, 8))
	for c in [Vector2i(0, 0), Vector2i(3, 5), Vector2i(7, 2)]:
		eq(Iso.to_cell(Iso.to_px(c)), c)
		eq(Iso.to_cell(Iso.to_px(c) + Vector2i(10, 0)), c, "inside the diamond")

func test_lower_on_screen_draws_in_front():
	ok(Iso.depth(Vector2i(2, 3)) > Iso.depth(Vector2i(3, 1)))

func test_facing_and_speed():
	eq(Iso.facing(Vector2i(2, 2), Vector2i(3, 2)), "dr")
	eq(Iso.facing(Vector2i(2, 2), Vector2i(2, 1)), "ur")
	eq([Iso.step_px(0), Iso.step_px(1), Iso.step_px(2)], [Vector2i(2, 1), Vector2i(4, 2), Vector2i(8, 4)])
	eq(16 / Iso.step_px(1).x, 4, "보통 speed crosses one cell in 4 frames")

func test_path_avoids_blocked_and_occupied():
	var g := SceneGrid.new(Vector2i(5, 3), [Vector2i(1, 0), Vector2i(1, 1)] as Array[Vector2i])
	eq(g.path(Vector2i(0, 0), Vector2i(2, 0)), [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 0)] as Array[Vector2i])
	eq(g.path(Vector2i(0, 0), Vector2i(1, 0)), [] as Array[Vector2i], "goal blocked")
	eq(g.path(Vector2i(0, 0), Vector2i(2, 0), [Vector2i(1, 2)] as Array[Vector2i]), [] as Array[Vector2i], "an actor closes the only way")
	ok(not g.walkable(Vector2i(-1, 0)), "outside")
```

- [ ] **Step 2: 실행해서 실패를 확인한다.** `test_iso.gd`가 「script does not load」로 실패해야 한다.
- [ ] **Step 3: 두 파일을 위 인터페이스대로 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.** 전체 GDScript 테스트가 통과해야 한다.
- [ ] **Step 5: 커밋한다.** `git commit -m "rules: 쿼터뷰 좌표와 걷기 길"`

### Task 4: 주민 움직임

**Files:**
- Create: `game/rules/wander.gd`, `game/tests/test_wander.gd`

**Interfaces:**
- Consumes: `SceneGrid`
- Produces
  - `Wander.new(zone: Rect2i, rng: RandomNumberGenerator)`. 구역에는 끝 칸이 들어간다.
  - `Wander.next_target(at: Vector2i, grid: SceneGrid, occupied: Array[Vector2i], forbidden: Array[Vector2i]) -> Vector2i`
    - 1~3칸 떨어진 구역 안의 걸을 수 있는 칸을 고르고, 거기까지 가는 길이 있어야 한다.
    - `occupied`(다른 인물), `forbidden`(문, 출구) 칸은 고르지 않는다.
    - 고를 칸이 없으면 `at`을 준다.
  - `Wander.pause_frames() -> int`: 30~90 사이

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_targets_stay_in_zone_and_avoid_cells():
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var w := Wander.new(Rect2i(2, 2, 4, 4), rng)
	var g := SceneGrid.new(Vector2i(10, 10), [Vector2i(3, 3)] as Array[Vector2i])
	var occupied: Array[Vector2i] = [Vector2i(4, 4)]
	var forbidden: Array[Vector2i] = [Vector2i(2, 5)]
	for i in 200:
		var t := w.next_target(Vector2i(3, 4), g, occupied, forbidden)
		ok(Rect2i(2, 2, 4, 4).has_point(t), "in zone %s" % t)
		ok(t != Vector2i(3, 3) and not t in occupied and not t in forbidden, "%s" % t)
		var d: int = abs(t.x - 3) + abs(t.y - 4)
		ok(t == Vector2i(3, 4) or (d >= 1 and d <= 3))
		var p := w.pause_frames(); ok(p >= 30 and p <= 90)

func test_no_room_stays_put():
	var w := Wander.new(Rect2i(0, 0, 1, 1), RandomNumberGenerator.new())
	eq(w.next_target(Vector2i(0, 0), SceneGrid.new(Vector2i(3, 3), [] as Array[Vector2i]), [] as Array[Vector2i], [] as Array[Vector2i]), Vector2i(0, 0))
```

- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.** 후보를 모두 모은 뒤 `rng`로 하나를 고른다.
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "rules: 주민 움직임"`

### Task 5: 대본 진행과 대화 쪽 나누기

**Files:**
- Create: `game/rules/script_runner.gd`, `game/rules/dialog_layout.gd`, `game/tests/test_script.gd`

**Interfaces:**
- Produces
  - `ScriptRunner.new(commands: Array)`
  - `ScriptRunner.current() -> Dictionary`: 지금 명령. 끝났으면 `{}`다.
  - `ScriptRunner.done() -> void`: 지금 명령이 끝났음을 알린다. 다음 명령으로 넘어간다.
  - `ScriptRunner.finished() -> bool`
  - 명령 사전의 키 `"cmd"`는 `narrate | say | walk | face | wait | open | free | goto | battle | title` 중 하나다. 장면 JSON의 형식은 Task 17이 정한다.
  - `DialogLayout.MAX_WIDTH := 352`, `DialogLayout.LINES := 3`
  - `static func DialogLayout.text_width(s: String) -> int`: 한 글자마다 ASCII는 8, 그 밖은 16
  - `static func DialogLayout.pages(text: String) -> Array[String]`
    - 줄은 `MAX_WIDTH`를 넘기 전에 공백에서 끊는다. 공백이 없으면 글자에서 끊는다.
    - `\n`은 강제 줄바꿈이다.
    - `LINES`줄씩 한 쪽으로 묶는다. 쪽 안의 줄은 `\n`으로 잇는다.
  - `static func DialogLayout.box_on_top(speaker_y: int, window_h: int) -> bool`
    - `speaker_y`는 장면 창 안의 y다. 장면에 없으면 -1이다.
    - 아래쪽 절반(`speaker_y >= window_h / 2`)이면 true다.
    - 위쪽 절반이거나 -1이면 false다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_runner_waits_for_done():
	var r := ScriptRunner.new([{"cmd": "say", "text": "a"}, {"cmd": "wait", "frames": 3}])
	eq(r.current().cmd, "say")
	eq(r.current().cmd, "say", "asking again does not advance")
	r.done(); eq(r.current().cmd, "wait")
	r.done(); ok(r.finished()); eq(r.current(), {})

func test_pages_wrap_and_split():
	eq(DialogLayout.text_width("가a"), 24)
	var long := "가나다라마바사아자차 ".repeat(9).strip_edges()  # 9 words of 160 px
	var pages := DialogLayout.pages(long)
	eq(pages.size(), 2)
	eq(pages[0].split("\n").size(), 3)
	for line in pages[0].split("\n"):
		ok(DialogLayout.text_width(line) <= DialogLayout.MAX_WIDTH, line)
	eq(DialogLayout.pages("하나\n둘"), ["하나\n둘"] as Array[String])

func test_box_side():
	ok(DialogLayout.box_on_top(300, 352), "speaker low -> box on top")
	ok(not DialogLayout.box_on_top(40, 352))
	ok(not DialogLayout.box_on_top(-1, 352), "no speaker -> bottom")
```

- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 두 파일을 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "rules: 대본 진행과 대화 쪽 나누기"`

### Task 6: 게임 상태, 상점, 설정, 저장 칸

**Files:**
- Create
  - `game/data/items.json`
  - `game/rules/game_state.gd`, `game/rules/shop.gd`, `game/rules/settings.gd`, `game/rules/save_store.gd`
  - `game/tests/test_game_state.gd`

**Interfaces:**
- Produces
  - `items.json`은 이 내용을 그대로 쓴다.

    ```json
    {
      "equipment": {
        "hwandu": {"name": "환두대도", "effect": "공격 5%"},
        "gangcheol": {"name": "강철창", "effect": "공격 5%"},
        "cheolgap": {"name": "철갑", "effect": "방어 5%"},
        "jukgan": {"name": "죽간", "effect": "격려 범위 +1"}
      },
      "consumables": {
        "yakcho": {"name": "약초", "effect": "병력+300", "price": 50},
        "tangyak": {"name": "탕약", "effect": "병력+800", "price": 150},
        "takju": {"name": "탁주", "effect": "사기+20", "price": 80}
      },
      "start": {
        "gold": 500,
        "officers": ["geunchogo", "geungusu", "makgohae", "goheung"],
        "equip": {"geunchogo": "hwandu", "geungusu": "gangcheol", "makgohae": "cheolgap", "goheung": "jukgan"}
      },
      "shops": {"hanseong": ["yakcho", "tangyak", "takju"]}
    }
    ```

  - `GameState`
    - 필드
      - `gold: int`, `officers: Array[String]`
      - `equip: Dictionary`(id → 장비 id), `bag: Dictionary`(id → `Array[String]`)
      - `scene: String`, `player_cell: Vector2i`
      - `city: String`, `open_cities: Array[String]`
      - `chapter: String`, `place: String`
    - `GameState.BAG_SIZE := 4`
    - `static func GameState.new_game(items: Dictionary) -> GameState`: `scene = "prologue"`, `city = "hanseong"`
    - `to_dict() -> Dictionary`, `static func from_dict(d: Dictionary) -> GameState`
      - `Vector2i`는 `[x, y]`로 남긴다.
      - 키가 모자라면 `null`을 준다.
  - `static func Shop.buy(state: GameState, items: Dictionary, item_id: String, officer: String) -> String`
    - 돌려주는 값은 `"ok" | "no_gold" | "full" | "not_sold"`다.
    - 장비 id나 없는 id면 `"not_sold"`다.
  - `Settings`
    - 필드: `speed := 1`, `sfx := true`
    - `save(path)` / `static load_from(path) -> Settings`. 파일이 없거나 깨졌으면 기본값을 준다.
  - `SaveStore.new(dir: String)`(실제로는 `"user://"`)
    - `write(slot: int, data: Dictionary) -> void`: 파일은 `save_<slot>.json`, 칸은 0~2다.
    - `read(slot) -> Dictionary`: 없거나 깨졌으면 `{}`다.
    - `summary(slot) -> String`
      - 있으면 `"제3장 치양 / 한성 마을 / 2026-12-29 14:05"`처럼 `data.meta`의 chapter, place, time을 보인다.
      - 없으면 `"비어 있음"`이다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

var items: Dictionary

func before_each():
	items = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json"))

func test_new_game_starts_with_equipment():
	var s := GameState.new_game(items)
	eq(s.gold, 500)
	eq(s.equip, {"geunchogo": "hwandu", "geungusu": "gangcheol", "makgohae": "cheolgap", "goheung": "jukgan"})
	eq(s.scene, "prologue")

func test_buy():
	var s := GameState.new_game(items)
	eq(Shop.buy(s, items, "tangyak", "makgohae"), "ok")
	eq(s.gold, 350); eq(s.bag["makgohae"], ["tangyak"] as Array[String])
	eq(Shop.buy(s, items, "cheolgap", "makgohae"), "not_sold", "no equipment in shops")
	for i in 3: Shop.buy(s, items, "yakcho", "makgohae")
	eq(Shop.buy(s, items, "yakcho", "makgohae"), "full")
	s.gold = 10
	eq(Shop.buy(s, items, "yakcho", "goheung"), "no_gold"); eq(s.gold, 10)

func test_state_round_trip():
	var s := GameState.new_game(items)
	s.player_cell = Vector2i(4, 9); Shop.buy(s, items, "takju", "geunchogo")
	var back := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(back.to_dict(), s.to_dict())
	eq(GameState.from_dict({"gold": 3}), null, "missing keys")

func test_save_store_missing_and_broken():
	var dir := "user://test_saves/"
	DirAccess.make_dir_recursive_absolute(dir)
	var store := SaveStore.new(dir)
	DirAccess.remove_absolute(dir + "save_1.json")
	eq(store.read(1), {}); eq(store.summary(1), "비어 있음")
	var f := FileAccess.open(dir + "save_2.json", FileAccess.WRITE); f.store_string("{broken"); f.close()
	eq(store.read(2), {})
	store.write(0, {"meta": {"chapter": "제3장 치양", "place": "한성 마을", "time": "2026-12-29 14:05"}})
	eq(store.summary(0), "제3장 치양 / 한성 마을 / 2026-12-29 14:05")

func test_settings_default_when_missing():
	var st := Settings.load_from("user://no_such_settings.json")
	eq(st.speed, 1); ok(st.sfx)
```

- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 네 파일과 `items.json`을 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "rules: 게임 상태, 상점, 설정, 저장 칸"`

### Task 7: 전투 저장

**Files:**
- Modify: `game/rules/battle_state.gd`
- Test: `game/tests/test_battle_save.gd`

**Interfaces:**
- Produces
  - `BattleState.to_dict() -> Dictionary`
    - 상태: turn, phase, result, flag_fallen, rng_state
    - 부대마다 `Unit`의 모든 필드
  - `static func BattleState.from_dict(d: Dictionary, map_txt: String, rules_data: RulesData) -> BattleState`
- 저장은 IDLE 상태에서만 부른다. 그때 `_moves`와 `_runner`는 비어 있으므로 남기지 않는다.
- JSON을 거치면 64비트 정수가 바뀐다. `rng.state`와 `rng.seed`는 문자열로 남기고 `int()`로 되돌린다. JSON의 숫자는 float로 돌아오므로 정수 필드는 `int()`로, `flag_fallen`은 `Array[bool]`로 다시 만든다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_battle_round_trip():
	var R := RulesData.load_default()
	var txt := FileAccess.get_file_as_string("res://data/maps/chiyang.txt")
	var s := BattleState.load_battle(txt, FileAccess.get_file_as_string("res://data/maps/chiyang.json"), R, 3)
	var u := s.units[0]
	s.move(u, s.move_range(u).keys()[1]); s.wait(u)
	s.units[1].troops = 123
	s.flag_fallen[1] = true
	var back := BattleState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), txt, R)
	eq(back.to_dict(), s.to_dict())
	ok(back.units[0].acted); eq(back.units[1].troops, 123)
	eq(back.units.filter(func(x): return x.hidden).size(), s.units.filter(func(x): return x.hidden).size())
	eq(back.rng.randi(), s.rng.randi(), "same dice after loading")
```

- [ ] **Step 2: 실행해서 실패를 확인한다.** `s.wait`가 다른 이름이면 `battle_state.gd`의 대기 함수 이름으로 바꾼다.
- [ ] **Step 3: 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "rules: 전투 저장과 불러오기"`

### Task 8: 도시 지도 규칙

**Files:**
- Create: `game/data/world.json`, `game/rules/world_map.gd`, `game/tests/test_world_map.gd`

**Interfaces:**
- Produces
  - `world.json`
    - 구조

      ```json
      {"size": [W, H],
       "cities": {"hanseong": {"name": "한성", "pos": [x, y], "scene": "hanseong_town"}, ...},
       "roads": [{"a": "hanseong", "b": "chiyang", "points": [[x, y], ...]}],
       "territories": [{"nation": "goguryeo", "kind": "enemy", "polygon": [[x, y], ...], "flag": [x, y]}, ...],
       "flags": [{"nation": "goguryeo", "pos": [x, y]}]}
      ```

    - 지도 크기는 `[576, 768]`이다.
    - `flags`에는 치양 곁의 고구려 깃발 하나를 둔다. 치양은 백제 땅 안에 두고, 고구려군이 들어와 있음을 이 깃발로 보인다(설계 9.1절).
    - 도시 여덟 곳과 위치는 설계 9.2절을 따른다. id는 hanseong(한성), chiyang(치양), sugok(수곡성), pyeongyang(평양), gungnae(국내성), chimmi(침미다례), geumgwan(금관), geumseong(금성)이다. 독산성은 넣지 않는다.
    - 자동 로드 `Game`은 테스트 실행기에서 `/root/Game`으로 접근한다(Task 11).
    - 치양의 `"scene"`은 `"chiyang_camp"`다.
    - 영토
      - 고구려 `enemy`
      - 신라 `neutral`
      - 가야 `ally`
      - 백제는 넣지 않는다(밝게 둠).
    - 길 점의 첫 점과 끝 점은 두 도시의 `pos`다. 선분은 가로, 세로, 45도, 2:1 가운데 하나다.
  - `WorldMap.load(json: String) -> WorldMap`
  - `WorldMap.road_ok(points: Array) -> bool`: 모든 선분이 허용 방향이면 true
  - `WorldMap.can_go(from: String, to: String, open: Array[String]) -> bool`: `to`가 열렸고, 두 도시를 잇는 길이 있어야 한다.
  - `WorldMap.walk_points(from: String, to: String, step: int) -> Array[Vector2i]`
    - 길을 따라 한 프레임에 한 점씩이다. 긴 축으로 `step`px, 짧은 축으로 비율만큼 움직인다.
    - 마지막 점은 도착 도시다.
  - `WorldMap.kind_at(p: Vector2) -> String`: 그 점이 든 영토의 `kind`. 없으면 `"own"`이다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

var w: WorldMap

func before_each():
	w = WorldMap.load(FileAccess.get_file_as_string("res://data/world.json"))

func test_roads_use_allowed_angles():
	ok(w.road_ok([[0, 0], [8, 0], [16, 8], [20, 16]]))
	ok(not w.road_ok([[0, 0], [10, 3]]))
	for r in w.roads:
		ok(w.road_ok(r.points), "%s-%s" % [r.a, r.b])

func test_can_go_only_to_open_connected():
	var open: Array[String] = ["hanseong", "chiyang"]
	ok(w.can_go("hanseong", "chiyang", open))
	ok(not w.can_go("hanseong", "pyeongyang", open))

func test_walk_points_end_at_city_and_keep_speed():
	var pts := w.walk_points("hanseong", "chiyang", 4)
	eq(pts[-1], Vector2i(w.cities.chiyang.pos[0], w.cities.chiyang.pos[1]))
	for i in range(1, pts.size()):
		var d := (pts[i] - pts[i - 1]).abs()
		ok(maxi(d.x, d.y) <= 4, "step %d" % i)

func test_territory_kinds():
	eq(w.kind_at(Vector2(w.cities.gungnae.pos[0], w.cities.gungnae.pos[1])), "enemy")
	eq(w.kind_at(Vector2(w.cities.hanseong.pos[0], w.cities.hanseong.pos[1])), "own")
	eq(w.kind_at(Vector2(w.cities.geumseong.pos[0], w.cities.geumseong.pos[1])), "neutral")
	ok(not w.cities.has("doksan"))
```

- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: `world.json`과 `world_map.gd`를 만든다.** 해안선을 비롯한 지형 좌표는 Task 9의 `world_art.py`가 같은 좌표계(576×768)에서 쓴다. 도시 위치는 이 JSON 한 곳에만 두고, 그림 스크립트는 이 파일을 읽는다.
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "rules: 도시 지도"`

### Task 9: 그림과 소리 전부

Task 2의 확인이 끝난 뒤에 한다.

**Files:**
- Modify: `tools/art/export.py`, `tools/art/iso_art.py`, `tools/art/people.py`, `tools/art/faces.py`, `tools/art/world_art.py`, `tools/art/story_ui.py`, `tools/art/test_art.py`, `tools/sfx/make_sfx.py`, `tools/sfx/test_make_sfx.py`
- Output(`game/assets/story/`)
  - `tiles.png` + `tiles.json`(이름 → 칸 번호)
  - `props.png` + `props.json`(이름 → `{"rect": [x,y,w,h], "anchor": [ax,ay], "footprint": [[dx,dy],...]}`)
  - `people.png` + `people.json`(이름 → 행. 열은 `dr0 dr1 dl0 dl1 ur0 ur1 ul0 ul1`)
  - `faces.png` + `faces.json`(이름 → 칸)
  - `world.png`, `world_dark_.png`
  - `cities.png`(밝은 성, 노란 테두리 성), `cities_dim_.png`(0.4 성)
  - `story_ui.png` + `story_ui.json`(대화창 무늬, 아이콘 네 개, 제목 글씨, 바닥 출구 표식)
  - `art_chiyang.png`(416×224 안)
- 소리: `game/assets/sfx/coin.wav`, `game/assets/sfx/blocked.wav`

**Interfaces:**
- Produces: 위 JSON의 이름을 아래와 같이 쓴다.
  - 조형 `people.json`
    - 이름 있는 인물: geunchogo, geungusu, makgohae, goheung, sagi, sagwan, merchant, old_soldier
    - 공용: man, woman, elder, child, soldier
  - 얼굴 `faces.json`
    - 이름 있는 인물: geunchogo, geungusu, makgohae, goheung, sagi, sagwan, merchant, old_soldier
    - 공용과 적: man, woman, elder, child, gogugwon, goguryeo_soldier
  - 바닥 `tiles.json`: dirt, yard, grass, field, wood, mat
  - 소품 `props.json`
    - 궁 안: pillar, dais, daebed, curtain, screen, lamp, banner
    - 마을: choga, pit_house, office, earth_wall, gate, fence, well, jar, jars_row, tree
    - 상점: shop_front, shelf, chest, cloth, iron_bars, counter
    - 진영: tent, stockade
  - 아이콘 `story_ui.json`: icon_officers, icon_items, icon_map, icon_func

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```python
import json
from pathlib import Path
ASSETS = Path(__file__).resolve().parents[2] / "game" / "assets" / "story"

PEOPLE = "geunchogo geungusu makgohae goheung sagi sagwan merchant old_soldier man woman elder child soldier".split()
FACES = "geunchogo geungusu makgohae goheung sagi sagwan merchant old_soldier man woman elder child gogugwon goguryeo_soldier".split()

def test_story_sheets_list_every_name():
    assert set(json.loads((ASSETS / "people.json").read_text("utf-8"))) == set(PEOPLE)
    assert set(json.loads((ASSETS / "faces.json").read_text("utf-8"))) == set(FACES)
    props = json.loads((ASSETS / "props.json").read_text("utf-8"))
    for name in "choga pit_house office earth_wall gate jar well shop_front tent daebed lamp".split():
        assert props[name]["footprint"], name

def test_no_stone_wall_or_late_folk_props():
    props = json.loads((ASSETS / "props.json").read_text("utf-8"))
    assert not {"stone_wall", "jangdokdae", "sotdae", "candle", "throne"} & set(props)

def test_world_dark_matches_size():
    from PIL import Image
    assert Image.open(ASSETS / "world.png").size == Image.open(ASSETS / "world_dark_.png").size == (576, 768)
```

  `tools/sfx/test_make_sfx.py`의 매개변수 목록에 `"coin"`과 `"blocked"`를 더한다. `test_art.py`에서 PNG 개수나 파일 목록을 고정해 검사하는 테스트가 있으면 새 파일을 넣어 고친다.
- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 그린다.** 세 가지를 따른다.
  - 고증 기준: 설계 6.2절, 6.3절
  - 지도 지형: 9.1절. 압록강, 대동강, 예성강, 임진강, 한강, 금강, 영산강, 낙동강, 큰 산줄기, 해안선
  - 도시 표시: 9.2절. 도시 위치는 `game/data/world.json`을 읽는다.

  효과음은 `coin`(짧은 동전 소리)과 `blocked`(짧고 낮은 「막힘」 소리)이다.
- [ ] **Step 4: 내보내고 검사한다.** `python tools/art/export.py && python tools/sfx/make_sfx.py && python -m pytest tools -q`가 모두 통과해야 한다. `test_all_assets_in_palette`도 포함한다.
- [ ] **Step 5: 커밋한다.** `git commit -m "art: 이야기 장면 그림과 효과음"`

### Task 10: 화면 어둡게 하기 고치기

**Files:**
- Modify: `game/view/palette_fade.gdshader`, `game/view/fx.gd:340-362`

**Interfaces:**
- 셰이더 유니폼
  - `level: float`를 `steps: int`로 바꾼다. 밝게부터 센 어두움 단계로, 0~3이다.
  - 단계 표는 uniform이 아니라 셰이더 안의 상수로 둔다: `const float LEVELS[4] = float[](1.0, 0.7, 0.4, 0.0);`(uniform 배열에는 기본값을 줄 수 없다)
- 각 화소의 처리
  1. 16색 × 밝기 3단계(1.0, 0.7, 0.4), 모두 48색 가운데 가장 가까운 색을 찾는다.
  2. 그 색의 바탕 색 `base`와 단계 `k`를 얻는다.
  3. `base * levels[min(k + steps, 3)]`를 낸다.
- `Fx`는 `steps`를 `level`(인덱스) 값으로 넘긴다.

- [ ] **Step 1: 고친다.** 셰이더는 헤드리스 테스트로 확인할 수 없다. 대신 아래를 확인한다.
  - `test_fx_logic.gd`가 깨지지 않는다. `"level"` 매개변수 이름을 쓰는 테스트가 있으면 `"steps"`로 맞춘다.
  - 장면 실행 확인 명령이 셰이더 오류 없이 끝난다.
- [ ] **Step 2: 전투에서 확인한다.** 이동 범위 밖(0.7)이 있는 화면에서 페이드해도 0.7 영역이 다른 색으로 바뀌지 않아야 한다. Task 16의 사용자 확인 목록에 이 항목을 올린다.
- [ ] **Step 3: 커밋한다.** `git commit -m "view: 어두운 영역도 단계를 지키며 어두워지는 페이드"`

### Task 11: 전역 상태, 처음 화면, 화면 틀, 기능 메뉴

**Files:**
- Create
  - `game/autoload/game.gd`
  - `game/view/title.tscn`, `game/view/title.gd`
  - `game/view/frame_ui.gd`, `game/view/list_menu.gd`, `game/view/func_menu.gd`
  - `game/tests/test_menus.gd`
- Modify
  - `game/project.godot`: 자동 로드 `Game`, 주 장면 `res://view/title.tscn`
  - `game/tests/test_project.gd`: 주 장면을 검사하는 테스트가 있으면 새 값으로 맞춘다.

**Interfaces:**
- Consumes: `GameState`, `Settings`, `SaveStore`, `BattleState.to_dict`
- Produces
  - 자동 로드 `Game`(Node)
    - 필드
      - `state: GameState`, `settings: Settings`, `store: SaveStore`, `items: Dictionary`
      - `battle_dict: Dictionary`: 불러온 전투. 없으면 `{}`다.
    - `new_game()`
    - `new_game_state_only()`: 장면을 바꾸지 않고 `state`만 새로 만든다. 시험과 `new_game()`이 함께 쓴다.
    - `goto_scene(id: String, cell = null)`: `state.scene = id`로 하고, `cell`(Vector2i)이 있으면 `state.player_cell`에 둔다. 그다음 `res://view/scene.tscn`으로 바꾼다. 장면은 `state.player_cell`이 `(-1, -1)`이 아니면 그 칸에, 아니면 장면 JSON의 `player.cell`에 주인공을 세운다. 장면 JSON을 처음 열 때는 `(-1, -1)`로 둔다(문의 `at`, 저장한 자리 복원).
    - `pending_win: String`: `goto_battle`이 둔다. 전투가 읽는다.
    - `goto_world()`, `goto_battle(map: String, win: String)`, `goto_title()`
    - `save(slot, extra: Dictionary)`
      - `{"meta": {chapter, place, time}, "state": state.to_dict(), "battle": extra}`를 쓴다.
      - 이야기 장면은 `extra`로 `{}`, 전투는 `{"map": map, "win": win, "state": battle.to_dict()}`를 넘긴다.
    - `load_slot(slot) -> bool`
      - 비었거나 깨졌으면 false를 주고 아무것도 하지 않는다.
      - `battle`이 비어 있지 않으면 `battle_dict`에 두고 전투로 간다. 아니면 `state.scene`으로 간다.
    - `move_px() -> int`: `[2, 4, 8][settings.speed]`
    - `iso_step() -> Vector2i`: `Iso.step_px(settings.speed)`
    - `set_speed(i)`, `toggle_sfx()`: 바꾼 뒤 `settings.save("user://settings.json")`
  - `ListMenu`(Control)
    - `open(lines: Array[String], at: Vector2i, disabled: Array[int] = []) -> void`
    - `signal chosen(index: int)`: 닫힘은 -1이다.
    - 왼쪽 클릭으로 고른다. 오른쪽 클릭이나 목록 밖 클릭이면 -1이다.
    - 열린 동안 모든 마우스 입력을 먹는다(`accept_event`).
    - 줄 높이 20px, 두꺼운 테두리. 0.4 밝기 줄은 고를 수 없다.
  - `FuncMenu`(Control)
    - `open(in_battle: bool) -> String`(코루틴): `"end_turn" | "conditions" | "saved" | "loaded" | "quit" | ""`
    - 전투일 때 항목: 턴 종료, 승리 조건, 속도, 효과음, 저장, 불러오기, 게임 종료
    - 이야기 장면일 때 항목: 속도, 효과음, 저장, 불러오기, 게임 종료
    - 「속도」는 느림, 보통, 빠름 목록을 연다. 지금 값 앞에 `▶`을 붙인다.
    - 「효과음」은 고르면 「켜기」와 「끄기」가 뒤바뀐다.
    - 「저장」과 「불러오기」는 칸 세 개의 `summary`를 보인다. 덮어쓸 때 확인을 묻지 않는다.
    - 「게임 종료」는 처음 화면으로 간다.
  - `FrameUi`(Node2D)
    - `show_info(face: String, name: String, gold: int, place: String, chapter: String, building: String)`
    - `signal icon_pressed(which: String)`: `"officers" | "items" | "map" | "func"`. items와 map은 0.4로 그리고 누를 수 없다.
    - 오른쪽 칸에는 얼굴, 이름, `"%d G" % gold`, 영토를 둔다.
    - 아래 띠는 세 칸(장 제목, 건물, 제목 글씨)이다. 좌표는 Global Constraints를 따른다.
  - `FuncMenu`의 자리: 전투에서는 맵 창 왼쪽 위 (12, 44), 이야기 장면에서는 장면 창 왼쪽 위 (12, 12)에 세로로 연다(영걸전처럼 맵 왼쪽).
  - `Fx` 나누기: 지금 `Fx.setup(battle, …)` 안에서만 소리 재생기와 페이드 셰이더가 생긴다. 그 부분을 `Fx.setup_screen()`으로 꺼내 `setup()`이 부르게 하고, 이야기 장면, 지도, 처음 화면은 `setup_screen()`만 부른다. 모든 새 장면은 열릴 때 `black_out()` 뒤 `fade(3, false)`로 밝아진다.
  - `title.gd`
    - 항목: 새로 시작, 불러오기, 게임 종료
    - 불러오기는 칸 목록을 연다.
    - 처음 화면의 「게임 종료」는 `get_tree().quit()`이다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_list_menu_swallows_clicks_and_skips_disabled():
	var m := ListMenu.new()
	m.open(["가", "나", "다"] as Array[String], Vector2i(10, 10), [1] as Array[int])
	var got := []
	m.chosen.connect(func(i): got.append(i))
	m.click_line(1); eq(got, [], "disabled line")
	m.click_line(2); eq(got, [2])
	m.open(["가"] as Array[String], Vector2i(10, 10))
	m.right_click(); eq(got, [2, -1])
	m.free()

func test_speed_steps():
	var g = Engine.get_main_loop().root.get_node("Game")
	var keep: int = g.settings.speed
	for i in 3:
		g.settings.speed = i
		eq(g.move_px(), [2, 4, 8][i]); eq(g.iso_step(), Iso.step_px(i))
	g.settings.speed = keep

func test_speed_is_kept():
	var path := "user://test_settings.json"
	var st := Settings.new(); st.speed = 2; st.sfx = false; st.save(path)
	var back := Settings.load_from(path)
	eq(back.speed, 2); ok(not back.sfx)

func test_load_empty_slot_does_nothing():
	var g = Engine.get_main_loop().root.get_node("Game")
	g.store = SaveStore.new("user://test_saves/")
	DirAccess.remove_absolute("user://test_saves/save_1.json")
	ok(not g.load_slot(1))
```

  `ListMenu`에는 마우스 이벤트 없이 부를 수 있는 시험용 진입점 `click_line(i)`와 `right_click()`을 둔다. 실제 입력 처리도 이 둘을 부른다.

  `run_tests.gd`는 `SceneTree`로 돌기 때문에 자동 로드가 없을 수 있다. 그 경우 `run_tests.gd`의 `_initialize` 처음에 `Game`이 없으면 `res://autoload/game.gd`를 만들어 `root`에 `Game` 이름으로 붙인다. 이 수정도 이 Task에서 한다.
- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.** 새 게임에서 `Game.new_game()`은 `state.scene`(`"prologue"`)으로 간다.
- [ ] **Step 4: 실행해서 통과를 확인한다.** GDScript 테스트가 통과하고, 장면 실행 확인 명령이 처음 화면을 오류 없이 띄워야 한다.
- [ ] **Step 5: 커밋한다.** `git commit -m "view: 전역 상태, 처음 화면, 화면 틀, 기능 메뉴"`

### Task 12: 쿼터뷰 장면 보기와 걷기

**Files:**
- Create: `game/view/scene.tscn`, `game/view/scene_view.gd`, `game/view/actor_sprite.gd`, `game/tests/test_scene_view.gd`, `game/data/scenes/test_room.json`(테스트 전용)

**Interfaces:**
- Consumes
  - `Iso`, `SceneGrid`, `Wander`
  - `Game.iso_step()`
  - `props.json`, `tiles.json`, `people.json`
  - `FrameUi`, `FuncMenu`
- Produces
  - 장면 JSON 형식. 이 Task에서 정하고, 대본 키는 Task 13이 쓴다.

    ```json
    {"name": "한성 마을", "chapter": "제3장 치양", "place": "한성", "building": "한성 마을",
     "size": [28, 24], "floor": ["ddyy...", "..."], "floor_keys": {"d": "dirt", "y": "yard"},
     "props": [{"kind": "choga", "cell": [3, 4]}],
     "doors": [{"cell": [x, y], "to": "hanseong_shop", "at": [x, y]}],
     "exits": [{"cell": [x, y], "to": "world"}],
     "player": {"id": "geunchogo", "cell": [x, y], "facing": "dr"},
     "actors": [{"id": "merchant", "sprite": "merchant", "face": "merchant", "name": "상인",
                 "cell": [x, y], "facing": "dl", "still": true, "zone": [x, y, w, h],
                 "lines": ["...", "..."], "shop": "hanseong"}],
     "script": [...]}
    ```

    - `"at"`은 들어간 장면에서 주인공이 설 칸이다.
    - `"to": "world"`는 도시 지도로 간다.
    - 걸을 수 없는 칸은 세 가지다: 소품 발자국, 장면 밖, 다른 인물이 있는 칸.
  - `SceneView`(Node2D)
    - `load_scene(id: String) -> void`
    - `actor(id) -> ActorSprite`
    - `player: ActorSprite`
    - `click_cell(c: Vector2i) -> void`: 시험용 진입점. 마우스 왼쪽 클릭도 이것을 부른다.
    - `busy() -> bool`: 대화, 장면 바꾸기, 메뉴 중이면 true. 이때 `click_cell`은 무시된다.
    - `signal arrived(c: Vector2i)`
  - `ActorSprite`(Node2D)
    - `cell: Vector2i`, `facing: String`
    - `walk(path: Array[Vector2i]) -> Signal`: 칸마다 `Game.iso_step()`씩 움직인다. 걷기 2프레임을 8프레임마다 바꾼다.
    - `stop_after_step()`: 지금 걷는 칸까지만 가고 멈춘다.
    - `face_to(c: Vector2i)`
- 동작
  - 소품과 인물은 한 레이어에서 `Iso.depth`(같으면 x)로 `z_index`를 정한다.
  - 화면 따라가기: 주인공이 장면 창 가운데 224×176 영역을 벗어나면 `Game.iso_step()`씩 감속 없이 따라간다.
  - 가장자리 밀기: 마우스가 창 가장자리 8px 안에 있으면 8프레임마다 16px씩 민다.
  - 장면 밖으로 밀리지 않는다.
  - 클릭한 칸에 따라 셋으로 나뉜다.
    - 바닥 칸: 그 칸까지 걷는다.
    - 인물이 있는 칸: 그 인물 옆의 걸을 수 있는 칸까지 걷고 `talk(actor)`를 부른다. 말하기는 Task 13이 채운다. 누른 순간 그 인물의 움직임을 멈춘다.
    - 문이나 출구 칸: 그 칸까지 걷고 들어간다.
  - 걷는 중에 새로 클릭하면 지금 칸에 도착한 뒤 새 길로 바꾼다.
  - 다음 칸이 그사이 막히면(주민이 들어옴) 길을 다시 찾는다. 길이 없으면 멈춘다.
  - 문이나 출구에 닿으면 `busy`가 되고, `Fx`의 4단계 페이드 뒤에 장면을 바꾼다. 결정음을 낸다.
  - 주민(`still: false`)은 `Wander`로 움직인다. 금지 칸은 문, 출구, 주인공이 가려는 칸이다.
  - 오른쪽 칸 「기능」 아이콘은 `FuncMenu.open(false)`, 「장수」 아이콘은 장수 목록을 연다. 장수 목록에는 이름, 장비 이름, 소모품 이름들을 보이고, 보기만 한다.

- 덧붙임
  - `actors() -> Array[ActorSprite]`: 주인공을 포함한 모든 인물
  - `rng_seed: int`(기본 `randi()`): 주민의 `Wander`가 쓰는 난수 시드. 시험은 고정한다.
  - `no_scene_change := false`, `last_goto: String`: 시험에서 장면을 바꾸지 않고 갈 곳만 남긴다.
  - 걷다가 칸에 도착할 때마다 `Game.state.player_cell`을 고친다(저장용).
  - 주인공이 말을 걸려고 인물을 누르면 그 순간 그 주민이 멈춘다(6.4절). 대화와 상점 중에는 모든 주민이 멈춘다(7.1절).
  - `load_scene` 직후 대본의 첫 명령이 `free`면 `busy()`는 false다.

- [ ] **Step 1: 실패하는 테스트를 쓴다.** 테스트 파일의 `before_each`에서 `Game.new_game_state_only()`를 부르고, `_view()`는 `rng_seed = 1`로 고정한다. 주민 구역은 테스트가 쓰는 칸(5,0), (0,5)와 겹치지 않게 둔다. `test_room.json`은 6×6 칸이다. 가운데에 항아리 하나, 문 하나, 돌아다니는 주민 하나를 두고, `script`는 `[{"cmd": "free"}]`다.

```gdscript
extends "res://tests/t.gd"

func _view() -> SceneView:
	var v: SceneView = load("res://view/scene.tscn").instantiate()
	Engine.get_main_loop().root.add_child(v)
	v.load_scene("test_room")
	return v

func test_walk_reaches_cell_and_never_overlaps():
	var v := _view()
	v.click_cell(Vector2i(5, 0))
	await v.arrived
	eq(v.player.cell, Vector2i(5, 0))
	for a in v.actors():
		ok(a == v.player or a.cell != v.player.cell)
	v.queue_free()

func test_click_while_walking_finishes_step_then_turns():
	var v := _view()
	v.click_cell(Vector2i(5, 0))
	await Engine.get_main_loop().physics_frame
	v.click_cell(Vector2i(0, 5))
	await v.arrived
	eq(v.player.cell, Vector2i(0, 5))
	eq(v.player.position, Vector2(Iso.to_px(Vector2i(0, 5))), "ends on a cell centre")
	v.queue_free()

func test_blocked_cell_and_busy_ignore_clicks():
	var v := _view()
	var start := v.player.cell
	v.click_cell(Vector2i(2, 2))  # the jar
	await Engine.get_main_loop().physics_frame
	eq(v.player.cell, start)
	v.queue_free()
```

- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "view: 쿼터뷰 장면과 걷기, 주민"`

### Task 13: 대화창, 서술, 대본 실행

**Files:**
- Create: `game/view/dialog_box.gd`
- Modify: `game/view/scene_view.gd`
- Create: `game/tests/test_scene_talk.gd`, `game/data/scenes/test_talk.json`(Task 12의 `test_room.json`은 그대로 둔다)

**Interfaces:**
- Consumes: `ScriptRunner`, `DialogLayout`, `faces.json`, `story_ui.json`
- Produces
  - `DialogBox`(Node2D)
    - `say(face: String, name: String, text: String, on_top: bool) -> Signal`: 모든 쪽을 다 넘기면 끝난다.
    - `narrate(image: String, text: String) -> Signal`: 삽화와 얼굴 없는 글 창
    - `next() -> void`: 시험용 진입점. 왼쪽 클릭도 이것을 부른다. 다 찍히지 않았으면 다 보이고, 다 찍혔으면 다음 쪽으로 간다.
    - `fast := false`: 오른쪽 단추를 누르고 있는 동안 true. true면 프레임마다 `next()`를 두 번 부른다.
    - 크기와 위치
      - 창은 장면 창 폭(448)에 높이 96이다.
      - 위에 둘 때 y는 8, 아래에 둘 때 y는 264다.
      - 얼굴은 창 안 왼쪽 (8, 8)에 둔다.
      - 이름은 노랑 y, 본문은 흰색 w다.
    - 글자는 프레임당 2자씩 찍는다.
  - `SceneView`가 실행하는 명령. 키는 이 이름을 그대로 쓴다.
    - `{"cmd": "narrate", "image": "art_chiyang", "text": "..."}`
    - `{"cmd": "say", "who": id, "to": id|null, "text": "..."}`
      - 말하는 사람과 듣는 사람이 서로 `face_to`한다.
      - 말하는 사람이 화면 밖이면 화면을 먼저 옮긴다.
      - `DialogLayout.box_on_top(말하는 사람의 창 안 y, 352)`로 창 위치를 정한다. `who`가 `"sagwan_voice"`면 아래에 둔다.
    - `{"cmd": "walk", "who": id, "to": [x, y]}`: 도착을 기다린다.
    - `{"cmd": "face", "who": id, "to": id | "dr"|"dl"|"ur"|"ul"}`
    - `{"cmd": "wait", "frames": n}`
    - `{"cmd": "open", "cities": [...]}`: `Game.state.open_cities`를 바꾼다.
    - `{"cmd": "free"}`: 자유 이동을 시작한다. 대본은 여기서 멈추고 이 장면에서 다시 돌지 않는다.
    - `{"cmd": "goto", "scene": id}`, `{"cmd": "battle", "map": "chiyang", "win": "chiyang_after"}`, `{"cmd": "title"}`
  - 자유 이동 중 말 걸기 `talk(actor)`
    - `lines`를 차례로 하나씩 말한다. 끝나면 마지막 줄을 되풀이한다. 몇 번째인지는 장면을 떠나면 잊는다.
    - `shop`이 있으면 Task 14의 상점을 연다.

- 말을 넘길 때마다 기존 결정음 `accept`을 낸다(12.2절).

- [ ] **Step 1: 실패하는 테스트를 쓴다.** `test_talk.json`은 `test_room.json`과 같은 지도에 대본 `[say(villager→주인공), open ["hanseong","chiyang"], free]`, 서 있는 인물 `elder`(still: true), villager의 `lines: ["첫 말", "둘째 말"]`을 둔다. `_view()`는 Task 12와 같고 `"test_talk"`를 연다.

```gdscript
func test_script_says_then_frees():
	var v := _view()
	ok(v.busy(), "talking")
	eq(v.actor("villager").facing, Iso.facing(v.actor("villager").cell, v.player.cell), "speaker turns to listener")
	while v.busy():
		v.dialog.next()
		await Engine.get_main_loop().physics_frame
	eq(Game.state.open_cities, ["hanseong", "chiyang"] as Array[String])
	v.click_cell(Vector2i(5, 0)); await v.arrived
	v.queue_free()

func test_talk_repeats_last_line():
	var v := _view()
	while v.busy():
		v.dialog.next(); await Engine.get_main_loop().physics_frame
	var said := []
	for i in 3:
		said.append(v.next_line(v.actor("villager")))
	eq(said, ["첫 말", "둘째 말", "둘째 말"])
	v.queue_free()

func test_still_actor_never_moves():
	var v := _view()
	var at: Vector2i = v.actor("elder").cell
	for i in 300:
		await Engine.get_main_loop().physics_frame
	eq(v.actor("elder").cell, at)
	v.queue_free()
```

  `SceneView.next_line(actor) -> String`은 다음에 할 말을 돌려주고 차례를 넘긴다. `talk`가 이것을 쓴다.
- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "view: 대화창, 서술, 대본 실행"`

### Task 14: 상점

**Files:**
- Create: `game/view/shop_view.gd`, `game/tests/test_shop_view.gd`
- Modify: `game/view/scene_view.gd`, `game/view/fx.gd`(`SOUNDS`에 `coin`과 `blocked`. `sound()`는 `Game.settings.sfx`가 false면 소리를 내지 않는다)

**Interfaces:**
- Consumes: `Shop.buy`, `ListMenu`, `DialogBox`, `Game.items`, `Game.state`
- Produces
  - `ShopView`(Node2D)
    - `run(shop_id: String, merchant_face: String) -> Signal`: 닫으면 끝난다.
    - 시험용 진입점: `pick_item(i)`, `pick_officer(i)`, `close()`
  - 흐름
    1. 상인이 「무엇을 드릴까요?」라고 말한다. 문구는 원작과 다르게 새로 쓴다.
    2. 오른쪽에 품목 목록을 연다. 한 줄은 `"%s %s %dG" % [name, effect, price]`다.
    3. 품목을 고르면 「어느 분께 드릴까요?」라고 말하고 장수 목록을 연다. 한 줄은 `"%s 소모품 %d/4" % [이름, 수]`다.
    4. `Shop.buy`의 결과에 따라 갈린다.
       - `"ok"`: 동전 소리를 내고, 오른쪽 칸의 G를 고친다.
       - `"no_gold"`: 「값이 모자랍니다」
       - `"full"`: 「그분은 더 지니실 수 없습니다」
    5. 품목 목록으로 돌아간다. 오른쪽 클릭으로 닫는다.
  - 장수 이름은 이렇게 보인다: geunchogo 근초고왕, geungusu 근구수, makgohae 막고해, goheung 고흥.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_buy_flow_and_back_to_list():
	var g = Engine.get_main_loop().root.get_node("Game")
	g.new_game_state_only()
	var s := ShopView.new()
	Engine.get_main_loop().root.add_child(s)
	s.run("hanseong", "merchant")
	s.skip_talk()
	s.pick_item(1)   # 탕약
	s.skip_talk()
	s.pick_officer(2)  # 막고해
	eq(g.state.gold, 350)
	eq(g.state.bag["makgohae"], ["tangyak"] as Array[String])
	ok(s.item_list_open(), "back to the item list")
	s.close(); ok(not s.item_list_open())
	s.queue_free()
```

  `Game.new_game_state_only()`는 Task 11에서 만든 것이다. `ShopView.skip_talk()`는 떠 있는 대사를 끝까지 넘기고, `item_list_open() -> bool`은 품목 목록이 열려 있는지 알려 준다.
- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.** 상점이 열린 동안 `SceneView.busy()`는 true다.
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "view: 상점"`

### Task 15: 도시 이동 지도

**Files:**
- Create: `game/view/world.tscn`, `game/view/world_view.gd`, `game/tests/test_world_view.gd`

**Interfaces:**
- Consumes: `WorldMap`, `Game.state.city`, `Game.state.open_cities`, `Game.move_px()`, `FrameUi`, `FuncMenu`, `world.png`, `world_dark_.png`, `cities.png`, `cities_dim_.png`
- Produces
  - `WorldView`(Node2D)
    - `click_city(id: String) -> void`: 시험용 진입점. 마우스 클릭도 이것을 부른다.
    - `signal arrived(id: String)`
  - 그리기
    - 바탕은 `world.png`다.
    - 영토마다 `Polygon2D`를 둔다. 텍스처는 `world_dark_.png`, `uv`는 `polygon`과 같은 값이다.
      - 적 영토만 이렇게 어둡게 그린다.
      - 깃발은 모든 영토에 그린다. 고구려 r, 신라 c, 가야 n이다.
    - 도시: 갈 수 있는 곳은 노란 테두리 성, 그 밖은 `cities_dim_.png` 성이다.
    - 도시마다 성 그림 아래에 이름을 쓴다. 갈 수 있는 도시는 흰색 w, 갈 수 없는 도시는 w×0.4 색이다(적 영토의 0.7과 곱하지 않는다).
    - 마우스를 올리면 갈 수 있는 도시의 이름이 노랑 y로 바뀐다.
    - `world.json`의 `flags`에 있는 깃발을 그린다(치양의 고구려 깃발).
    - 길은 가는 선이다. 색 h, 폭 1이다.
    - 주인공 조형(`people.png`의 geunchogo)이 `state.city`에 선다.
  - 동작
    - 갈 수 있는 도시를 누르면 `walk_points`를 따라 걷는다. 걷기 2프레임을 8프레임마다 바꾼다. 다 걸으면 `state.city`를 바꾸고 `Game.goto_scene(cities[id].scene)`으로 간다.
    - 갈 수 없는 도시를 누르면 `blocked` 소리만 난다.
    - 지금 있는 도시를 누르면 그 도시 장면으로 바로 간다.
    - 화면은 지도 위에서 장면 창 크기만큼 보인다.
      - 처음에는 `state.city`가 가운데 오게 한다.
      - 가장자리 밀기는 Task 12와 같다.
      - 걷는 동안에는 조형을 따라간다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_closed_city_does_nothing_and_open_city_walks():
	var g = Engine.get_main_loop().root.get_node("Game")
	g.new_game_state_only()
	g.state.city = "hanseong"; g.state.open_cities = ["hanseong", "chiyang"] as Array[String]
	var v = load("res://view/world.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.click_city("pyeongyang")
	await Engine.get_main_loop().physics_frame
	eq(g.state.city, "hanseong")
	v.click_city("chiyang")
	await v.arrived
	eq(g.state.city, "chiyang")
	v.queue_free()
```

  `no_scene_change: bool`은 시험에서 장면 바꾸기를 막는 플래그다.
- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.**
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "view: 도시 이동 지도"`

### Task 16: 전투 화면 붙이기

**Files:**
- Modify
  - `game/data/maps/chiyang.json`
  - `game/view/battle_view.gd`, `game/view/hud.gd`, `game/view/unit_sprite.gd`, `game/view/fx.gd`
- Test: `game/tests/test_battle_flow.gd`

**Interfaces:**
- Consumes: `Game.battle_dict`, `Game.save`, `Game.move_px()`, `FuncMenu`, `faces.json`, `BattleState.from_dict`
- Produces
  - `chiyang.json`
    - 이름: `goguryeo_leader`는 `"고국원왕"`, `baekje_scholar`는 `"고흥"`
    - 얼굴 키 `"face"`
      - geunchogo, geungusu, makgohae는 같은 이름
      - `baekje_scholar`는 goheung, `goguryeo_leader`는 gogugwon
      - 그 밖의 고구려 부대는 goguryeo_soldier
    - 조건 문구를 그대로 쓴다.
      - `"victory": "고국원왕을 물리치거나 적을 모두 무찌른다"`
      - `"defeat": "근초고왕이 물러나거나 20턴이 지난다"`
  - `BattleView`
    - `start_conditions() -> Signal`: 가운데 창에 「승리 조건」과 「패배 조건」을 띄우고 클릭을 기다린다. 페이드인 뒤, 첫 차례 알림 전에 연다.
    - `Hud.FUNC_BUTTON := Rect2(9, 9, 52, 20)`: 위쪽 줄 왼쪽 끝 「기능」 단추
      - IDLE일 때만 누를 수 있다.
      - 전투 이름 글씨가 이 단추와 겹치면 오른쪽으로 민다.
      - 누르면 `FuncMenu.open(true)`를 연다.
        - 「턴 종료」는 `_on_end_turn_pressed()`
        - 「승리 조건」은 `start_conditions()`
        - 「저장」은 `Game.save(slot, {"map": "chiyang", "win": win, "state": battle.to_dict()})`
    - 전투 시작
      - `Game.battle_dict`가 비어 있지 않으면 `BattleState.from_dict`로 되살리고 비운다. 이때 조건 창은 건너뛴다.
      - 비어 있으면 지금처럼 맵을 새로 읽는다.
    - 결과
      - 이기면 결과 화면 뒤 클릭으로 `Game.goto_scene(win)`이다.
      - 지면 결과 화면 뒤 클릭으로 같은 전투를 처음부터 다시 연다. 돈과 물건은 그대로다.
      - `win`은 `Game.pending_win`에서 읽는다. 기본값은 `"chiyang_after"`다.
    - 메뉴가 열린 동안은 새 상태 `State.MENU`로 둔다. 이때 턴 종료 키, 커서, 가장자리 밀기, 맵 클릭을 모두 받지 않는다. 닫히면 IDLE로 돌아간다.
    - 결과 화면 문구의 「결정 키로 다시 시작」을 「클릭하면 계속」으로 바꾼다.
    - `UnitSprite.STEP` 상수 대신 `Game.move_px()`를 쓴다.
    - HUD의 얼굴 자리(`PORTRAIT`)에 그 부대의 `face` 그림을 64×80으로 그린다. 없으면 지금처럼 빈 상자다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

func test_battle_restores_from_save_dict():
	var g = Engine.get_main_loop().root.get_node("Game")
	var R := RulesData.load_default()
	var s := BattleState.load_battle(FileAccess.get_file_as_string("res://data/maps/chiyang.txt"),
		FileAccess.get_file_as_string("res://data/maps/chiyang.json"), R, 5)
	s.units[2].troops = 77; s.turn = 4
	g.battle_dict = {"map": "chiyang", "win": "chiyang_after", "state": s.to_dict()}
	var v = load("res://view/battle.tscn").instantiate()
	Engine.get_main_loop().root.add_child(v)
	eq(v.battle.turn, 4); eq(v.battle.units[2].troops, 77)
	eq(g.battle_dict, {}, "used once")
	v.queue_free()

func test_chiyang_names_and_conditions():
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/chiyang.json"))
	var names := {}
	for u in d.units: names[u.id] = u.name
	eq(names.goguryeo_leader, "고국원왕"); eq(names.baekje_scholar, "고흥")
	eq(d.victory, "고국원왕을 물리치거나 적을 모두 무찌른다")
	eq(d.defeat, "근초고왕이 물러나거나 20턴이 지난다")

func test_defeat_restarts_same_battle_and_keeps_items():
	var g = Engine.get_main_loop().root.get_node("Game")
	g.new_game_state_only(); g.state.gold = 123
	var v = load("res://view/battle.tscn").instantiate()
	v.no_scene_change = true
	Engine.get_main_loop().root.add_child(v)
	v.battle.result = -1
	v.after_result()
	eq(v.last_action, "restart"); eq(g.state.gold, 123)
	v.battle.result = 1
	v.after_result()
	eq(v.last_action, "goto chiyang_after")
	v.queue_free()

func test_menu_locks_map_input():
	var v = load("res://view/battle.tscn").instantiate()
	Engine.get_main_loop().root.add_child(v)
	v.state = v.State.MENU
	ok(not v.cursor.active, "cursor locked while the menu is open")
	v.queue_free()
```

  `BattleView`에 `no_scene_change := false`, `last_action: String`, `after_result()`(결과 화면 뒤 클릭이 부르는 함수)를 둔다. `state` 설정자는 MENU일 때 `cursor.active = false`로 한다. 조건 창 다시 열기는 `FuncMenu`가 `"conditions"`를 돌려줄 때 `start_conditions()`를 부르는지로 확인한다(사용자 확인 목록).

- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 만든다.** 기존 전투 테스트 104개가 계속 통과해야 한다. 이름을 「고구려 대장」으로 검사하는 테스트가 있으면 새 이름으로 맞춘다.
- [ ] **Step 4: 실행해서 통과를 확인한다.**
- [ ] **Step 5: 커밋한다.** `git commit -m "view: 전투에 기능 메뉴, 조건 창, 얼굴, 장면 이동"`

### Task 17: 장면 데이터와 대사, 이어 가기 시험

**Files:**
- Create: `game/data/scenes/prologue.json`, `hanseong_palace.json`, `hanseong_town.json`, `hanseong_shop.json`, `chiyang_camp.json`, `chiyang_after.json`, `ending.json`, `game/tests/test_scene_chain.gd`
- Modify: `docs/superpowers/specs/2026-12-28-baekje-characters-design.md`(설계 15절의 두 곳)

**Interfaces:**
- Consumes: Task 12와 13의 장면 형식과 명령
- 장면 사슬
  - `prologue`: narrate 2~3개 → goto `hanseong_palace`
  - `hanseong_palace`: 대화 → open `["hanseong", "chiyang"]` → goto `hanseong_town`
  - `hanseong_town`: free. 문은 `hanseong_shop`, 성문 출구는 `world`다.
  - `hanseong_shop`: free. 상인(`shop: "hanseong"`)이 있고, 출구는 `hanseong_town`의 도구상 문 앞 칸이다.
  - (지도에서 치양) → `chiyang_camp`: 대화 → battle `{"map": "chiyang", "win": "chiyang_after"}`
  - `chiyang_after`: 3~5줄 → goto `ending`
  - `ending`: narrate 세 개 → title
    1. 「시제품 2는 여기까지」
    2. 「산 물건의 효과는 다음 시제품에서」
    3. 크레딧은 이 문구를 그대로 쓴다: `"HBIOS-SYS © 2022-2024 Lee Minseo, SIL Open Font License 1.1\nIBM EGA 8x14 글자 © 2015-2020 VileR (int10h.org), CC BY-SA 4.0, creativecommons.org/licenses/by-sa/4.0"`
- 대사가 지킬 것. 설계 4절과 11절을 따르고, 문장은 새로 쓴다.
  - 「근초고왕」, 「고국원왕」은 죽은 뒤의 시호다. 이름표에는 쓰되(백제편 인물 4.1절), 인물의 말 속에서는 「대왕」, 「고구려 왕」으로 부른다.
  - 궁 장면
    - 첫 대사들에서 서로 호칭(태자, 장군, 박사)을 한 번씩 부른다.
    - 근구수가 선봉을 맡는다.
    - 마지막 대사에 「성문으로 나가 치양으로」, 「떠나기 전에 저자를 둘러보고 채비를」이 인물의 말로 들어간다.
  - 진영 장면
    - 사기는 근구수에게 말한다.
    - 「붉은 깃발을 꺾으면 적이 흔들린다」와 「적의 왕을 물리쳐야 끝난다」를 갈라 말한다.
    - 사기는 물러난다.
  - 마을 주민
    - 서 있는 인물: 늙은 병사, 상인, 사관
    - 돌아다니는 주민: 농부, 아낙, 아이. 농부는 공용 man 조형, 아낙은 woman, 아이는 child를 쓴다.
    - 내용은 11절을 따른다. 상인은 「사신」과 「동진」이라는 말을 쓰지 않는다.
  - 마을 소품: 초가와 반움집이 대부분이고, 기와는 관청 한 채뿐이다. 도구상 앞에는 좌판과 천 깃발을 둔다.

- [ ] **Step 1: 실패하는 테스트를 쓴다**

```gdscript
extends "res://tests/t.gd"

const SCENES := ["prologue", "hanseong_palace", "hanseong_town", "hanseong_shop", "chiyang_camp", "chiyang_after", "ending"]

func _scene(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes/%s.json" % id))

func test_every_reference_exists():
	var faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/faces.json"))
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/people.json"))
	for id in SCENES:
		var d := _scene(id)
		ok(d != null, id)
		var ids := {}
		if d.has("player"): ids[d.player.id] = true
		for a in d.get("actors", []):
			ids[a.id] = true
			ok(people.has(a.sprite), "%s sprite %s" % [id, a.sprite])
			ok(faces.has(a.face), "%s face %s" % [id, a.face])
		for c in d.get("script", []):
			if c.cmd == "say" and c.who != "sagwan_voice":
				ok(ids.has(c.who), "%s speaker %s" % [id, c.who])
			if c.cmd == "goto":
				ok(c.scene in SCENES, "%s goto %s" % [id, c.scene])
		for door in d.get("doors", []) + d.get("exits", []):
			ok(door.to == "world" or door.to in SCENES, "%s door %s" % [id, door.to])

func test_free_scenes_can_reach_every_door():
	for id in ["hanseong_town", "hanseong_shop"]:
		var d := _scene(id)
		var g := SceneView.grid_for(d)
		var start := Vector2i(d.player.cell[0], d.player.cell[1])
		for door in d.get("doors", []) + d.get("exits", []):
			var c := Vector2i(door.cell[0], door.cell[1])
			ok(not g.path(start, c).is_empty(), "%s cannot reach %s" % [id, c])

func test_chain_reaches_battle():
	# prologue -> palace -> town(free) -> world -> chiyang_camp -> battle
	eq(_scene("prologue").script[-1], {"cmd": "goto", "scene": "hanseong_palace"})
	ok(_scene("hanseong_palace").script.any(func(c): return c.cmd == "open" and "chiyang" in c.cities))
	ok(_scene("hanseong_town").exits.any(func(e): return e.to == "world"))
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	eq(w.cities.chiyang.scene, "chiyang_camp")
	eq(_scene("chiyang_camp").script[-1], {"cmd": "battle", "map": "chiyang", "win": "chiyang_after"})
	ok(_scene("ending").script.any(func(c): return c.cmd == "narrate" and "SIL Open Font License 1.1" in c.text))

func test_auto_run_every_scripted_scene():
	# 설계 13.3: 대본을 자동으로 넘겨 끝까지 오류 없이 가는지
	var expect := {"prologue": "hanseong_palace", "hanseong_palace": "hanseong_town",
		"chiyang_camp": "battle chiyang", "chiyang_after": "ending", "ending": "title"}
	for id in expect:
		Game.new_game_state_only()
		var v: SceneView = load("res://view/scene.tscn").instantiate()
		v.no_scene_change = true
		Engine.get_main_loop().root.add_child(v)
		v.load_scene(id)
		var frames := 0
		while v.last_goto == "" and frames < 3000:
			v.dialog.next()
			await Engine.get_main_loop().physics_frame
			frames += 1
		eq(v.last_goto, expect[id], id)
		v.queue_free()

func test_merchant_avoids_anachronism():
	for a in _scene("hanseong_town").actors + _scene("hanseong_shop").actors:
		for line in a.get("lines", []):
			ok(not ("사신" in line or "동진" in line), line)
```

  `last_goto`는 `goto`이면 장면 id, `battle`이면 `"battle <map>"`, `title`이면 `"title"`이다(Task 12의 `no_scene_change`).
  `static func SceneView.grid_for(d: Dictionary) -> SceneGrid`는 Task 12에서 장면 읽기에 쓰는 함수를 정적 함수로 꺼낸 것이다. 소품 발자국까지 넣는다. 이 Task에서 꺼낸다.
- [ ] **Step 2: 실행해서 실패를 확인한다.**
- [ ] **Step 3: 장면 일곱 개와 대사를 쓴다.** 백제편 인물 문서는 설계 15절의 두 곳만 고친다.
  - 3장의 「마을: 없음(진중)」을 「치양 전 한성 마을, 수곡성 추격 전에는 없음」으로 고친다.
  - 대사열(369.11)을 치양 뒤로 옮긴다.
- [ ] **Step 4: 실행해서 통과를 확인한다.** GDScript와 파이썬 테스트가 모두 통과하고, `<godot> --headless --path game --quit-after 300`이 오류 없이 끝나야 한다.
- [ ] **Step 5: 커밋한다.** `git commit -m "data: 3장 치양 앞뒤 장면과 대사"`

### Task 18: 일곱 역할 검토와 사용자 확인

- [ ] **Step 1: 검토를 맡긴다.** `.claude/agents/`의 일곱 역할에 이 브랜치의 결과를 한 번씩 맡긴다(samguk `CLAUDE.md`). 대사와 소품은 역사 고증, 그림은 레트로와 저작권 역할이 중심이다. 결과는 「지금 고칠 것」과 「사용자가 정할 것」으로 나눠 한국어로 보고한다.
- [ ] **Step 2: 지금 고칠 것을 고친다.** 다시 테스트하고 커밋한다.
- [ ] **Step 3: 사용자에게 직접 해 볼 확인 목록을 준다.**
  - 조형과 소품의 한국풍
  - 대화창 위아래 바뀜
  - 주민의 움직임과 서 있는 인물
  - 지도의 보기 쉬움(갈 수 있는 곳, 적 영토)
  - 속도 세 단계
  - 저장과 불러오기(장면, 전투)
  - 0.7 영역이 있는 화면의 페이드

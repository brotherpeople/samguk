# 전투 시제품 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Godot 4로 백제 대 고구려 전투 한 판(치양, 24×16칸)을 처음부터 승패까지 할 수 있는 시제품을 만든다.

**Architecture:** 규칙(이동 범위, 피해, 사기, 깃발, 나라 특성, 승패, AI)은 노드를 쓰지 않는 GDScript 클래스(`game/rules/`)로 만들고, 헤드리스 테스트로 검증한다. 화면(`game/view/`)은 규칙 상태를 읽어 그리고, 입력을 규칙 호출로 바꾸기만 한다. 그림은 Python 생성 스크립트(`tools/art/`)가 PNG로 뽑는다. 맵 배경은 텍스트 맵으로 한 장의 그림을 그려, 숲과 산이 이어지게 한다.

**Tech Stack:** Godot 4 최신 안정판(표준판, GDScript), Python 3 + Pillow, 자체 헤드리스 테스트 실행기(외부 애드온 없음), Galmuri 글꼴

**Spec:** `docs/superpowers/specs/2026-12-27-battle-prototype-design.md`

## Global Constraints

- 내부 해상도 640×400, 늘이기 `viewport`, 확대 `integer`, 기본 창 1280×800, 텍스처 필터 Nearest, 2D 변환과 정점을 픽셀에 맞춤.
- 팔레트 16색 `MIX`. 이름 `K B b s w G g l N n c r R y H h`, 값 `110 421 A63 DA7 FEC 232 562 994 124 358 8BC C31 611 EB3 443 BA9`(각 자리 ×17). 그림 파일에 이 밖의 색 금지.
- 칸 32×32, 부대 2프레임 약 450ms, 왼쪽과 오른쪽을 따로 그림(완성 그림의 좌우 뒤집기 금지).
- 반투명, 이징, 확대·축소, 입자 효과 금지. 움직임은 1프레임 4픽셀, 화면 어둡게 하기는 4단계.
- 모든 규칙 수치는 `game/data/rules.json` 한 파일에서 읽는다. 코드에 수치를 박지 않는다.
- 영걸전의 그림, 음악, 맵, 이름, UI 그림을 쓰지 않는다.
- 설치(Godot, 글꼴 받기)와 git 커밋은 사용자에게 먼저 확인한다.
- 테스트 실행: `godot --headless --path game -s res://tests/run_tests.gd`. 실패가 하나라도 있으면 종료 코드 1.

## Review Focus

1. **창 크기를 마음대로 바꾸거나 전체 화면(1920×1080)으로 할 때:** 2배로 키우고 남는 곳은 검게 둔다. 흐려지면 안 된다. 테스트는 Task 1이 맡는다.
2. **공격자가 반격을 받아 쓰러질 때:** 사기, 깃발 붕괴, 승패 판정이 공격받은 쪽과 똑같이 일어나야 한다. 근초고왕이 반격에 쓰러지면 패배다. 테스트는 Task 5가 맡는다.
3. **깃발 붕괴 때 병력이 1~2인 부대:** 절반으로 줄여도 최소 1이 남는다. 깃발 부대가 반격으로 쓰러져도 붕괴가 일어난다. 테스트는 Task 5가 맡는다.
4. **매복이 나타날 칸에 이미 부대가 있을 때:** 가장 가까운 빈 칸, 그 부대가 설 수 있는 칸에 나타난다. 테스트는 Task 5가 맡는다.
5. **이동 후 취소:** 원래 칸과 원래 방향으로 돌아간다. 공격한 뒤나 치고 빠지기 이동 중에는 취소할 수 없다. 테스트는 Task 5가 맡는다.

---

## 파일 구조

```
tools/art/                     그림 생성 (Python)
  palette.py                   MIX 팔레트, 어둡게 대응표 DIM
  kit.py units.py nations.py special.py   (.superpowers/brainstorm/에서 옮김)
  terrain.py                   mockup-gen13.py의 terrain()을 텍스트 맵 입력으로 바꾼 것
  export.py                    game/assets/ 아래 PNG 생성
  check_palette.py             16색 검사 (종료 코드 1 = 위반)
game/
  project.godot
  data/rules.json              모든 규칙 수치
  data/maps/chiyang.txt        24×16 텍스트 맵
  data/maps/chiyang.json       부대 배치, 매복, 승패 조건
  rules/rules_data.gd          RulesData: rules.json 읽기
  rules/unit.gd                Unit: 부대 상태
  rules/battle_map.gd          BattleMap: 지형, 이동 비용, 이동 범위
  rules/combat.gd              Combat: 피해, 반격
  rules/battle_state.gd        BattleState: 차례, 행동, 사기, 깃발, 매복, 승패
  rules/ai.gd                  EnemyAI
  view/battle.tscn, battle_view.gd    장면 루트, 입력, 흐름
  view/map_view.gd             맵 배경, 칸 단위 스크롤, 이동 범위 칠하기
  view/unit_sprite.gd          부대 그림, 방향, 걸음, 깜빡임
  view/cursor.gd               커서, 키 반복, 마우스
  view/hud.gd                  위 막대, 정보창, 지형칸, 작은 지도, 메뉴, 예상 피해 창
  view/fx.gd                   공격 연출, 피해 숫자, 병력 막대, 화면 어둡게 하기
  view/palette_fade.gdshader   팔레트 4단계 어둡게
  assets/                      export.py 결과물과 글꼴, 효과음
  tests/run_tests.gd           테스트 실행기
  tests/test_*.gd              테스트
```

---

### Task 1: Godot 프로젝트, 화면 설정, 테스트 실행기

**Files:**
- Create: `game/project.godot`, `game/tests/run_tests.gd`, `game/tests/t.gd`, `game/tests/test_project.gd`, `.gitignore`(`game/.godot/` 제외)

**Interfaces:**
- Produces: 테스트 파일은 `extends "res://tests/t.gd"`를 쓰고, `test_`로 시작하는 메서드를 만든다. 검사 도우미는 `eq(actual, expected, msg := "")`, `ok(cond: bool, msg := "")`, `near(a: float, b: float, eps := 0.001, msg := "")`이다. 실행기는 `res://tests/`의 `test_*.gd` 파일을 모두 돌린다. 각 메서드 앞에 `before_each()`가 있으면 먼저 부른다. 실패하면 파일, 메서드, 메시지를 찍고 `quit(1)`, 모두 통과하면 `quit(0)`.

- [ ] **Step 1: Godot 설치 확인.** `godot --version`. 없으면 사용자에게 `winget install GodotEngine.GodotEngine`(표준판) 설치 허락을 받고 설치한다. 버전을 `project.godot`의 `config/features`에 맞춘다.
- [ ] **Step 2: 실패하는 테스트 작성** `game/tests/test_project.gd`

```gdscript
extends "res://tests/t.gd"
func test_display_settings():
    eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 640)
    eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 400)
    eq(ProjectSettings.get_setting("display/window/size/window_width_override"), 1280)
    eq(ProjectSettings.get_setting("display/window/size/window_height_override"), 800)
    eq(ProjectSettings.get_setting("display/window/stretch/mode"), "viewport")
    eq(ProjectSettings.get_setting("display/window/stretch/scale_mode"), "integer")
    eq(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0)  # Nearest
    eq(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"), true)
    eq(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel"), true)
    eq(ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color"), Color(0, 0, 0))
func test_runner_reports_failure_marker():
    ok(true)
```
- [ ] **Step 3: 실행해서 실패 확인.** 실행기만 만들고 설정은 비워 둔 채 `godot --headless --path game -s res://tests/run_tests.gd`를 돌린다. `test_display_settings` 실패, 종료 코드 1이어야 한다.
- [ ] **Step 4: `project.godot`에 위 설정을 넣는다.** 입력 동작도 정의한다. `ui_accept`는 Z와 Enter, `ui_cancel`은 X와 Esc, 방향키, `end_turn`은 E다.
- [ ] **Step 5: 다시 실행해서 통과(종료 코드 0) 확인.** 편집기에서 빈 장면을 실행하고, 창을 1920×1080 전체 화면으로 바꿔 2배 확대와 검은 여백을 눈으로 확인한다(Review Focus 1).
- [ ] **Step 6: 커밋** (사용자 허락 후) `chore: Godot 프로젝트와 헤드리스 테스트 실행기`

---

### Task 2: 규칙 데이터

**Files:**
- Create: `game/data/rules.json`, `game/rules/rules_data.gd`, `game/tests/test_rules_data.gd`

**Interfaces:**
- Produces: `class_name RulesData`, `static func load_default() -> RulesData`, 속성 `classes: Dictionary`, `terrain: Dictionary`, `morale: Dictionary`, `flag: Dictionary`, `nation: Dictionary`, `misc: Dictionary`. 병종 키는 `foot, cavalry, archer, horse_archer, scholar, tiger, flag`이고, 지형 키는 텍스트 맵 글자 `g f m w b v r`(`r` 길은 평지와 같음)이다.
- 병종 항목: `move, range_min, range_max, atk, def, counter(0~1), mounted(bool), move_cost(지형별 덮어쓰기 Dictionary), attack_terrain(지형별 배율)`
- 지형 항목: `name, cost(-1 = 지날 수 없음), def(받는 피해 배율), heal(차례 시작 회복 비율)`

- [ ] **Step 1: 실패하는 테스트 작성** 스펙 4.3~4.7의 값을 그대로 확인한다.

```gdscript
extends "res://tests/t.gd"
var R
func before_each(): R = RulesData.load_default()
func test_classes():
    eq(R.classes.foot.move, 4); eq(R.classes.cavalry.move, 6); eq(R.classes.archer.move, 4)
    eq(R.classes.horse_archer.move, 5); eq(R.classes.scholar.move, 4); eq(R.classes.tiger.move, 5); eq(R.classes.flag.move, 6)
    eq([R.classes.archer.range_min, R.classes.archer.range_max], [2, 2])
    eq([R.classes.foot.atk, R.classes.foot.def], [10, 14]); eq([R.classes.tiger.atk, R.classes.tiger.def], [18, 6])
    near(R.classes.foot.counter, 0.5); near(R.classes.archer.counter, 0.0)
    eq(R.classes.cavalry.move_cost.f, 4); eq(R.classes.cavalry.move_cost.m, 6); eq(R.classes.tiger.move_cost.m, 1)
func test_terrain():
    eq(R.terrain.f.cost, 2); eq(R.terrain.m.cost, 3); eq(R.terrain.w.cost, -1)
    near(R.terrain.f.def, 0.85); near(R.terrain.m.def, 0.75); near(R.terrain.v.def, 0.9); near(R.terrain.v.heal, 0.1)
func test_attack_terrain():
    near(R.classes.cavalry.attack_terrain.g, 1.1); near(R.classes.cavalry.attack_terrain.m, 0.7)
    near(R.classes.archer.attack_terrain.f, 1.1); near(R.classes.tiger.attack_terrain.m, 1.2); near(R.classes.foot.attack_terrain.v, 1.1)
    near(R.classes.flag.attack_terrain.g, 1.1)
func test_morale_flag_nation():
    eq(R.morale.start, 70); eq(R.morale.hit, -5); eq(R.morale.ally_down, -10); eq(R.morale.kill, 10); eq(R.morale.waver_at, 20)
    near(R.nation.phalanx_per, 0.1); near(R.nation.phalanx_max, 0.3); near(R.nation.baekje_foot_counter, 0.75)
    eq(R.nation.silla_archer_range, 3); near(R.misc.rand, 0.1); eq(R.misc.min_damage, 10); eq(R.misc.max_turns, 20)
    near(R.classes.scholar.buff, 0.2)
```
- [ ] **Step 2: 실행해서 실패 확인** ("RulesData" 없음)
- [ ] **Step 3: `rules.json`과 `RulesData.load_default()` 구현.** `JSON.parse_string`으로 읽는다. 키 이름은 위 테스트를 따른다.
- [ ] **Step 4: 실행해서 통과 확인**
- [ ] **Step 5: 커밋** `feat: 규칙 수치 데이터`

---

### Task 3: 부대와 맵, 이동 범위

**Files:**
- Create: `game/rules/unit.gd`, `game/rules/battle_map.gd`, `game/data/maps/chiyang.txt`, `game/tests/test_battle_map.gd`

**Interfaces:**
- Consumes: `RulesData`
- Produces:
  - `class_name Unit extends RefCounted`. 속성:
    - `id: String, name: String, side: int`(0 백제 아군, 1 고구려), `nation: String`("baekje", "goguryeo")
    - `cls: String, might: int, lead: int, level: int`
    - `troops: int, max_troops: int, morale: int, cell: Vector2i`
    - `facing: int`(1 오른쪽, -1 왼쪽), `acted: bool, is_leader: bool, is_flag: bool, hit_and_run: bool`
    - `buff_turn: int`(-1 없음), `hidden: bool`(매복 대기)
    - `func alive() -> bool`
  - `class_name BattleMap extends RefCounted`:
    - `static func from_text(text: String, rules: RulesData) -> BattleMap`, `size: Vector2i`
    - `func terrain_at(c: Vector2i) -> String`, `func in_bounds(c) -> bool`
    - `func move_cost(cls: String, c: Vector2i) -> int`(-1 = 못 감)
    - `func reachable(u: Unit, units: Array, budget: int) -> Dictionary`(칸 → 남은 이동력)

- [ ] **Step 1: 실패하는 테스트 작성**

```gdscript
extends "res://tests/t.gd"
var R; var M
func before_each():
    R = RulesData.load_default()
    M = BattleMap.from_text("gggfm\ngwwbg\nggvgg", R)
func mk(cls, cell, side := 0):
    var u = Unit.new(); u.cls = cls; u.cell = cell; u.side = side; u.troops = 100; return u
func test_parse(): eq(M.size, Vector2i(5, 3)); eq(M.terrain_at(Vector2i(3, 0)), "f"); eq(M.terrain_at(Vector2i(3, 1)), "b")
func test_costs():
    eq(M.move_cost("foot", Vector2i(3, 0)), 2); eq(M.move_cost("cavalry", Vector2i(3, 0)), 4)
    eq(M.move_cost("cavalry", Vector2i(4, 0)), 6); eq(M.move_cost("tiger", Vector2i(4, 0)), 1); eq(M.move_cost("foot", Vector2i(1, 1)), -1)
func test_reach_blocked_by_river_and_enemy():
    var u = mk("foot", Vector2i(0, 2)); var foe = mk("foot", Vector2i(0, 1), 1)
    var r = M.reachable(u, [u, foe], 4)
    ok(not r.has(Vector2i(0, 1)), "적 칸에 못 섬"); ok(not r.has(Vector2i(1, 1)), "강")
    ok(r.has(Vector2i(3, 1)), "다리"); eq(r[Vector2i(2, 2)], 2)
func test_pass_through_ally_but_not_stop():
    var u = mk("foot", Vector2i(0, 0)); var al = mk("foot", Vector2i(1, 0))
    var r = M.reachable(u, [u, al], 4)
    ok(not r.has(Vector2i(1, 0))); ok(r.has(Vector2i(2, 0)))
```
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현.**
  - `reachable`은 상하좌우 다익스트라로 구한다. 시작 칸도 포함하고, 남은 이동력은 `budget`이다.
  - 적 부대 칸은 지나갈 수 없고, 아군 부대 칸은 지나갈 수는 있지만 멈출 수 없다. 숨은(`hidden`) 부대와 쓰러진 부대는 무시한다.
- [ ] **Step 4: `chiyang.txt` 작성.** 24열×16행으로, 스펙 5의 지형(가운데 남북 강, 다리 2개, 북쪽 산줄기, 숲 덩어리, 마을 2곳)을 담는다. 테스트 `test_chiyang`도 더한다. 확인할 것은 크기 24×16, `b` 글자 2개 이상, `v` 글자 2개, 강이 맵을 가로지름이다(다리를 빼면 서쪽 끝에서 동쪽 끝으로 갈 수 없음).
- [ ] **Step 5: 실행해서 통과 확인**
- [ ] **Step 6: 커밋** `feat: 부대, 맵, 이동 범위`

---

### Task 4: 피해 계산과 반격

**Files:**
- Create: `game/rules/combat.gd`, `game/tests/test_combat.gd`

**Interfaces:**
- Consumes: `RulesData, Unit, BattleMap`
- Produces: `class_name Combat extends RefCounted`
  - `func _init(rules: RulesData, map: BattleMap)`
  - `func expected(att: Unit, def: Unit, units: Array, turn: int) -> int`: 난수를 뺀 피해
  - `func roll(exp: int, rng: RandomNumberGenerator) -> int`: `max(min_damage, round(exp × rng.randf_range(1−rand, 1+rand)))`
  - `func can_attack(att: Unit, target_cell: Vector2i, from: Vector2i) -> bool`: 사거리 검사. 맨해튼 거리. 신라 궁병은 range_max를 `silla_archer_range`로 쓴다.
  - `func counter_ratio(def: Unit, att: Unit) -> float`: 거리가 1일 때만. 동요하면 0. 백제 보병은 0.75, 그 밖은 병종의 `counter` 값이다.
  - `func preview(att, def, units, turn) -> Dictionary`: `{damage, counter}`
- 공식(스펙 4.2):
  - 공격력 = might + level×2 + 병종 atk, 방어력 = lead + level×2 + 병종 def
  - 기본 = 공격력×2 − 방어력
  - 기본에 다음을 곱한다:
    - 사기 보정(0.6 + morale/250)
    - 공격 지형 보정(공격자 칸 지형의 attack_terrain, `b`와 `r`은 `g`로 침)
    - 방어 지형 보정(맞는 칸의 terrain.def)
    - 방진(맞는 부대가 백제 보병일 때, 상하좌우의 살아 있는 백제 보병 수 × 0.1, 최대 0.3을 1에서 뺌)
    - 박사 강화(buff_turn ≥ turn이면 공격자의 공격력과 맞는 쪽의 방어력에 각각 ×1.2를 곱한 뒤 기본을 계산)
  - 반올림한 뒤 최소 10이다. 반격 피해는 반격하는 쪽을 공격자로 놓고 계산한 expected × ratio를 반올림한다.

- [ ] **Step 1: 실패하는 테스트 작성**

```gdscript
extends "res://tests/t.gd"
var R; var M; var C
func before_each():
    R = RulesData.load_default(); M = BattleMap.from_text("gggg\ngffg\ngggg", R); C = Combat.new(R, M)
func u(cls, cell, nat, might, lead, lv := 5, side := 0):
    var x = Unit.new(); x.cls = cls; x.cell = cell; x.nation = nat; x.might = might; x.lead = lead; x.level = lv
    x.side = side; x.troops = 500; x.morale = 70; x.buff_turn = -1; return x
func test_base_formula():
    # 공격력 70+10+10=90, 방어력 60+10+10=80, 기본 100, 사기 0.88, 숲 0.85 → 74.8 → 75
    var a = u("foot", Vector2i(0, 1), "baekje", 70, 50); var d = u("cavalry", Vector2i(1, 1), "goguryeo", 50, 60, 5, 1)
    eq(C.expected(a, d, [a, d], 1), 75)
func test_cavalry_plain_bonus():
    # 공격력 50+10+14=74, 방어력 50+10+14=74, 기본 74, ×0.88 ×1.1 = 71.6 → 72
    var a = u("cavalry", Vector2i(0, 0), "goguryeo", 50, 50, 5, 1); var d = u("foot", Vector2i(1, 0), "silla", 50, 50)
    eq(C.expected(a, d, [a, d], 1), 72)
func test_phalanx_two_neighbors():
    var a = u("cavalry", Vector2i(1, 0), "goguryeo", 50, 50, 5, 1); var d = u("foot", Vector2i(2, 0), "baekje", 50, 50)
    var n1 = u("foot", Vector2i(3, 0), "baekje", 1, 1); var n2 = u("foot", Vector2i(2, 1), "baekje", 1, 1)
    eq(C.expected(a, d, [a, d, n1, n2], 1), 57)  # 74 × 0.88 × 1.1 × 0.8 = 57.3 → 57
func test_min_damage_and_roll_range():
    var a = u("scholar", Vector2i(0, 0), "baekje", 1, 1, 1); var d = u("foot", Vector2i(1, 0), "silla", 99, 99, 30, 1)
    eq(C.expected(a, d, [a, d], 1), 10)
    var rng = RandomNumberGenerator.new(); rng.seed = 1
    for i in 200:
        var r = C.roll(100, rng); ok(r >= 90 and r <= 110, str(r))
func test_ranges_and_counter():
    var ar = u("archer", Vector2i(0, 0), "baekje", 50, 50)
    ok(not C.can_attack(ar, Vector2i(1, 0), ar.cell)); ok(C.can_attack(ar, Vector2i(2, 0), ar.cell))
    var sil = u("archer", Vector2i(0, 0), "silla", 50, 50); ok(C.can_attack(sil, Vector2i(3, 0), sil.cell))
    var f = u("foot", Vector2i(1, 0), "baekje", 50, 50); var cav = u("cavalry", Vector2i(2, 0), "goguryeo", 50, 50, 5, 1)
    near(C.counter_ratio(f, cav), 0.75); near(C.counter_ratio(cav, f), 0.5); near(C.counter_ratio(f, ar), 0.0)
    f.morale = 20; near(C.counter_ratio(f, cav), 0.0)
```
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현** (위 공식 그대로)
- [ ] **Step 4: 실행해서 통과 확인**
- [ ] **Step 5: 커밋** `feat: 피해 계산과 반격`

---

### Task 5: 전투 상태와 행동

**Files:**
- Create: `game/rules/battle_state.gd`, `game/data/maps/chiyang.json`, `game/tests/test_battle_state.gd`

**Interfaces:**
- Consumes: `RulesData, Unit, BattleMap, Combat`
- Produces: `class_name BattleState extends RefCounted`
  - 속성: `rules, map, combat, units: Array[Unit], turn: int`(1부터), `phase: int`(0 아군, 1 적), `result: int`(0 진행, 1 승리, -1 패배), `rng: RandomNumberGenerator, flag_fallen: Array[bool]`(진영별), `log: Array`(연출용 이벤트)
  - `static func load_battle(map_txt: String, battle_json: String, rules: RulesData, seed: int) -> BattleState`
  - `func unit_at(c: Vector2i) -> Unit`
  - `func move_range(u: Unit) -> Dictionary`: 동요하면 이동 −1. 치고 빠지기 중이면 남은 이동력.
  - `func move(u: Unit, to: Vector2i) -> void`: 위치와 이동한 비용을 기억하고, 방향을 바꾼다(x가 커지면 1, 작아지면 −1, 같으면 그대로).
  - `func cancel_move(u: Unit) -> bool`: 공격 전에만 true
  - `func attack(att: Unit, def: Unit) -> Dictionary`:
    - 결과는 `{damage, counter, killed: Array[Unit], flag_fell: int(-1 없음)}`이다.
    - 공격자는 상대 쪽을 보고, 반격 시 상대도 공격자 쪽을 본다.
    - 사기는 공격받은 쪽 −5, 쓰러뜨린 쪽 +10, 쓰러진 부대의 상하좌우 아군 −10이다. 반격으로 공격자가 쓰러져도 같다.
  - `func scholar_buff(u: Unit) -> void`: 상하좌우 아군의 `buff_turn = turn + 1`. 행동 끝.
  - `func finish(u: Unit) -> void`: 행동 끝. 치고 빠지기는 `attack` 뒤 `acted`를 미루고, `hit_and_run_pending(u)`이 true인 동안 `move`를 한 번 더 허용한다.
  - `func hit_and_run_pending(u: Unit) -> bool`
  - `func end_phase() -> void`:
    - 진영을 바꾸고, 적 차례가 끝나면 turn+1이다.
    - 새 차례가 시작될 때 그 진영의 마을 회복(최대 병력의 10%)과 `acted` 초기화를 한다.
    - turn이 매복 턴(5)의 적 차례가 되면 숨은 부대를 드러낸다.
    - 승패를 판정한다.
- 깃발 붕괴(스펙 4.6): 진영당 한 번. 남은 부대의 troops와 morale을 `max(1, x/2)`(내림)로 줄인다.
- 승패(스펙 4.8):
  - 패배: 근초고왕(is_leader, side 0)이 쓰러지거나, 20턴 적 차례가 끝남
  - 승리: 적 대장이 쓰러지거나, 숨은 부대를 뺀 적이 전멸
- 매복 자리에 부대가 있으면, 그 매복 부대가 설 수 있는 가장 가까운 빈 칸(맨해튼 거리, 같으면 위→왼쪽 순)에 놓는다.
- `chiyang.json`: 스펙 5의 부대 구성. 가상 능력치를 쓰고, 근초고왕은 is_leader다. 고구려 대장(기병)과 기병, 기마 궁수, 매복 기병은 `hit_and_run: true`이고, 범 부대와 깃발 부대는 false다. 매복 2부대는 `hidden: true`, `appear_turn: 5`, 아군 깃발 부대 근처 칸에 둔다.

- [ ] **Step 1: 실패하는 테스트 작성.** 작은 맵을 테스트 안에서 직접 만든다. 각 테스트의 이름과 확인할 것은 다음과 같다.
  - `test_move_sets_facing_and_cancel_restores`: 오른쪽으로 2칸 이동하면 facing 1이다. 취소하면 원래 칸, 원래 facing으로 돌아간다. 공격한 뒤 `cancel_move`는 false다(Review Focus 5).
  - `test_attack_morale_changes`: 맞은 쪽 70→65, 쓰러뜨린 쪽 +10, 쓰러진 부대 옆 아군 −10이다.
  - `test_counter_kills_attacker_triggers_defeat`: 근초고왕이 공격하다 반격으로 쓰러지면 `result == -1`이다(Review Focus 2).
  - `test_flag_collapse_halves_once_min_one`:
    - 깃발이 쓰러지면 같은 진영 병력 300→150, 사기 70→35, 병력 1→1이다.
    - 같은 전투에서 두 번째 붕괴는 없다.
    - 깃발 부대가 반격으로 쓰러져도 붕괴한다(Review Focus 3).
  - `test_waver_reduces_move_and_counter`: 사기 20인 보병의 이동 범위는 이동력 3 기준이다.
  - `test_hit_and_run`:
    - 고구려 기병(6)이 2칸 이동해 공격하면 `hit_and_run_pending`이 true다.
    - 남은 이동력 4 안에서 `move`할 수 있고, 그 뒤 acted다.
    - 이 동안 `cancel_move`는 false다.
    - 범 부대와 깃발 부대는 공격한 뒤 바로 acted다.
  - `test_scholar_buff_lasts_until_next_player_phase`: 강화된 부대의 피해가 1.2배 공식대로 나온다. 다음 아군 차례 동안 유지되고, 그다음 차례에는 사라진다.
  - `test_village_heal_on_phase_start`: 마을 위 부대가 400/500이면 다음 자기 차례 시작 때 450이다. 최대 병력을 넘지 않는다.
  - `test_ambush_appears_turn5_nearest_free`:
    - 5턴 적 차례에 hidden이 false가 된다.
    - 자리에 아군이 있으면 가장 가까운 빈 칸, 그리고 그 부대가 설 수 있는 칸(강 아님)에 놓인다(Review Focus 4).
  - `test_victory_and_turn_limit`: 적 대장이 쓰러지면 1이다. 20턴 적 차례가 끝나면 −1이다.
  - `test_load_chiyang`:
    - 아군 8, 적 11(숨은 2 포함)이다. 진영마다 깃발 부대 1이다.
    - 근초고왕은 is_leader다.
    - 고구려 hit_and_run 부대는 기병, 대장, 매복, 기마 궁수뿐이다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현.** 연출에 필요한 사건은 `log`에 순서대로 넣는다: `{type: "move"|"attack"|"counter"|"down"|"flag"|"ambush"|"heal"|"buff", ...}`.
- [ ] **Step 4: 실행해서 통과 확인**
- [ ] **Step 5: 커밋** `feat: 전투 상태, 사기, 깃발, 매복, 승패`

---

### Task 6: 적 AI

**Files:**
- Create: `game/rules/ai.gd`, `game/tests/test_ai.gd`

**Interfaces:**
- Consumes: `BattleState`
- Produces: `class_name EnemyAI extends RefCounted`
  - `func plan(s: BattleState, u: Unit) -> Dictionary`: `{move_to: Vector2i, target: Unit or null, retreat_to: Vector2i or null}`. 상태를 바꾸지 않는다.
  - `func run_phase(s: BattleState) -> void`: 테스트와 자동 대전용. 부대 순서는 units 배열 순서이고, plan → move → attack → (치고 빠지기) move → finish다.
- 규칙(스펙 4.9):
  - 닿을 수 있는 칸에서 칠 수 있는 대상 중 expected가 가장 큰 쪽을 친다. 같으면 병력이 적은 쪽, 그다음은 units 순서다.
  - 궁병과 기마 궁수는 반격이 없는 거리(2)를 고른다.
  - 칠 대상이 없으면 가장 가까운 적(이동 비용 기준 거리)에 가장 다가가는 칸으로 간다.
  - 치고 빠지기는 공격한 뒤 남은 범위에서 가장 가까운 백제 보병과의 맨해튼 거리가 가장 먼 칸으로 간다.
  - 깃발 부대와 대장은 아군 부대가 맨해튼 4칸 안에 없으면 움직이지 않는다.

- [ ] **Step 1: 실패하는 테스트 작성**
  - `test_picks_highest_damage_then_lowest_troops`
  - `test_archer_keeps_distance_two`
  - `test_advances_toward_nearest_when_no_target`
  - `test_hit_and_run_retreats_from_baekje_foot`
  - `test_flag_and_leader_hold_until_within_4`
  - `test_full_battle_autoplay`: 치양을 시드 1~20으로 아군도 EnemyAI로 돌린다. 매번 20턴 안에 `result != 0`이 되고 오류가 없어야 한다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현**
- [ ] **Step 4: 실행해서 통과 확인.** 자동 대전의 승률을 출력해 둔다(균형 조정은 나중, 기록만).
- [ ] **Step 5: 커밋** `feat: 적 AI와 자동 대전 테스트`

---

### Task 7: 그림 생성 도구와 팔레트 검사

**Files:**
- Create: `tools/art/palette.py`, `tools/art/terrain.py`, `tools/art/export.py`, `tools/art/check_palette.py`, `tools/art/test_art.py`
- Move: `.superpowers/brainstorm/{kit,units13→units,nations,special}.py` → `tools/art/` (임포트 이름 정리)
- Output: `game/assets/units.png`, `game/assets/units.json`, `game/assets/maps/chiyang_0.png`, `chiyang_1.png`, `game/assets/ui.png`

**Interfaces:**
- Produces:
  - `units.png`는 칸 32×32의 격자다. 행은 `units.json`의 순서이고, 열 4개는 `[오른쪽 f0, 오른쪽 f1, 왼쪽 f0, 왼쪽 f1]`이다.
    - 백제: `baekje_lord`(망토 기병), `baekje_cavalry`, `baekje_foot`, `baekje_archer`, `baekje_scholar`, `baekje_flag`
    - 고구려: `goguryeo_cavalry`, `goguryeo_horse_archer`, `goguryeo_foot`, `goguryeo_tiger`, `goguryeo_flag`
  - `units.json`은 `{"baekje_foot": 2, ...}`(행 번호)이다.
  - 맵 그림은 768×512이고 2프레임(물결)이다.
  - `ui.png`는 커서 32×32 2프레임, 이동 범위 칸 32×32(바둑무늬 c), 창 테두리 9조각(8×8)이다.
- 결정:
  - **왼쪽 그림은 완성 그림을 뒤집지 않는다.** 그리기 단계에서 좌표를 뒤집어(`x → 31−x`) 다시 그린 뒤, 윤곽선과 명암은 원래 빛 방향(왼쪽 위에서 빛)으로 다시 입힌다.
  - `Cv.put`에 `mirror` 인자를 두어 모든 그리기 함수가 공유하게 한다. `units13.draw`와 `nations.draw`의 지역 `put`도 같은 방식으로 바꾼다.
  - 고구려 깃발 부대는 백제 깃발 부대를 고구려 색(`srR`, 말 `sbBK`)으로 그린다.
  - 행동을 마친 부대의 어둡게 대응표 `DIM`은 `palette.py`에 둔다. 각 색을 팔레트 안의 더 어두운 색으로 바꾼다: `w→h, h→H, H→B, y→b, b→B, s→b, r→R, R→K, c→n, n→N, g→G, l→H, B→K`, `K, N, G`는 그대로다. `export.py`는 이 대응표로 행동을 마친 부대 그림을 `units_dim.png`로도 뽑는다.

- [ ] **Step 1: 실패하는 테스트 작성** `tools/art/test_art.py`(pytest)
  - `test_all_assets_in_palette`: `game/assets/**/*.png`의 모든 불투명 픽셀이 MIX 16색 안에 있다.
  - `test_units_sheet_layout`: `units.png` 크기가 128 × (32×행 수)이고, 모든 칸에 불투명 픽셀이 있다.
  - `test_left_is_redrawn_not_flipped`: `baekje_foot`의 왼쪽 f0이 오른쪽 f0을 좌우 뒤집은 것과 다르다(윤곽선 색 위치가 다름). 무기 픽셀(`w`)이 칸 왼쪽 절반에 더 많다.
  - `test_dim_sheet_uses_dim_map`: `units_dim.png`의 각 픽셀이 `units.png`의 같은 픽셀을 `DIM`으로 바꾼 값이다.
  - `test_map_size`: `chiyang_0.png`가 768×512다.
- [ ] **Step 2: 실행해서 실패 확인** `python -m pytest tools/art -q`
- [ ] **Step 3: 구현.**
  - `terrain.py`는 `mockup-gen13.py`의 `terrain()`과 `blocks()`를 옮긴 것이다. 입력은 `game/data/maps/chiyang.txt`이고, 성벽 글자 `W`와 `c`는 쓰지 않는다.
  - `check_palette.py`는 위반 파일과 좌표를 찍고 종료 코드 1을 낸다.
- [ ] **Step 4: 실행해서 통과 확인.** `python tools/art/export.py`를 돌린 뒤 테스트한다. 왼쪽 그림 미리보기 `tools/art/preview_left.png`(4배)를 만들어 **사용자에게 보여 주고** 확인을 받는다.
- [ ] **Step 5: 커밋** `feat: 그림 생성 도구, 좌우 방향, 팔레트 검사`

---

### Task 8: 맵 화면, 부대, 커서, 입력 흐름

**Files:**
- Create: `game/view/battle.tscn`, `game/view/battle_view.gd`, `game/view/map_view.gd`, `game/view/unit_sprite.gd`, `game/view/cursor.gd`, `game/tests/test_view_logic.gd`
- Modify: `game/project.godot` (메인 장면 지정)

**Interfaces:**
- Consumes: `BattleState`, `game/assets/*`
- Produces:
  - `MapView`: `const ORIGIN := Vector2i(8, 40)`, `const VIEW := Vector2i(14, 11)`, `var scroll: Vector2i`(칸 단위), `func cell_to_screen(c: Vector2i) -> Vector2i`, `func follow(c: Vector2i) -> void`, `func show_range(cells: Dictionary) -> void`, `func clear_range() -> void`
    - `follow`는 커서가 보이는 영역 끝에 닿으면 한 칸씩 넘긴다. 맵 밖으로는 넘기지 않는다.
  - `UnitSprite`: `func set_unit(u: Unit)`, `func walk(path: Array[Vector2i]) -> Signal`(1프레임 4픽셀), `func set_dim(on: bool)`, `func blink(times: int) -> Signal`
    - 2프레임 걸음은 450ms 간격이고, 걷는 중에는 칸마다 프레임을 바꾼다.
  - `Cursor`: `var cell: Vector2i`, signals `moved(cell)`, `accepted(cell)`, `cancelled()`
    - 키를 누르고 있으면 반복한다(첫 반복 250ms, 이후 70ms). 마우스를 움직이면 칸 이동, 왼쪽 클릭은 결정, 오른쪽 클릭은 취소다.
  - `BattleView` 상태 기계:
    - 상태: `IDLE → SELECTED(범위 표시) → MOVED(메뉴) → TARGET(대상 고르기) → ANIM → (HIT_AND_RUN) → IDLE`, `ENEMY_PHASE`, `RESULT`
    - 경로는 `BattleMap`의 다익스트라 경로를 쓴다. `battle_map.gd`에 `func path_to(u, units, to) -> Array[Vector2i]`를 더하고, Task 3 테스트에 `test_path_matches_reach_cost`를 더한다.
- [ ] **Step 1: 실패하는 테스트 작성** `test_view_logic.gd`(화면 없이 계산만)
  - `test_scroll_follows_edge_by_one`: 커서를 (14,5)로 옮기면 scroll.x 1이다. (23,15)에서 scroll은 (10,5)이고 그 이상은 넘기지 않는다.
  - `test_cell_to_screen`: scroll (0,0)에서 (1,2)는 (40,104)이다.
  - `test_walk_steps_4px`: 한 칸 걷는 데 8프레임 걸리고, 매 프레임 위치가 4의 배수다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현.**
  - 맵 배경은 `chiyang_0/1.png`를 450ms마다 바꾼다.
  - 격자는 숨기고, 고른 부대의 범위만 `ui.png`의 바둑무늬 칸으로 칠한다.
  - 행동을 마친 부대는 `units_dim.png`로 그린다.
  - 아군은 오른쪽, 적군은 왼쪽을 보고 시작한다.
- [ ] **Step 4: 실행해서 통과 확인.** 편집기에서 실행해 커서로 부대를 골라 이동하고 취소하는 것을 확인한다.
- [ ] **Step 5: 커밋** `feat: 맵 화면, 부대 그림, 커서, 입력 흐름`

---

### Task 9: 정보창과 메뉴 (HUD)

**Files:**
- Create: `game/view/hud.gd`, `game/assets/fonts/`(Galmuri), `game/assets/fonts/LICENSE`, `game/tests/test_hud_logic.gd`

**Interfaces:**
- Consumes: `BattleState, Combat.preview`, `ui.png` 테두리
- Produces: `Hud`
  - `func show_unit(u: Unit or null)`: 장수, 병종, 병력 막대, 사기, 무력, 통솔, 레벨
  - `func show_terrain(t: String, cls: String)`: 지형 이름, 이동 비용, 받는 피해 %, 그 병종의 공격 보정 %
  - `func show_top(battle_name: String, turn: int, max_turns: int, phase: int)`
  - `func open_menu(options: Array[String]) -> String`: 한 단계 메뉴. 박사는 `["격려", "대기", "취소"]`, 그 밖은 공격할 수 있을 때 `["공격", "대기", "취소"]`, 없으면 `["대기", "취소"]`다.
  - `func show_preview(p: Dictionary)`: 예상 피해와 반격
  - `func draw_minimap(s: BattleState, scroll: Vector2i)`: 칸당 2픽셀, 보이는 영역 테두리 표시
- [ ] **Step 1: 글꼴 확인.** Galmuri의 사용 조건(SIL OFL 1.1인지)을 배포처에서 확인하고, **사용자에게 받을지 묻는다.** 허락을 받으면 `game/assets/fonts/`에 넣고 LICENSE를 함께 둔다. 12픽셀 크기로, 안티에일리어싱을 끈다.
- [ ] **Step 2: 실패하는 테스트 작성** `test_hud_logic.gd`
  - `test_menu_options_by_class`
  - `test_terrain_box_values`: 숲이고 기병이면 "이동 4, 받는 피해 85%, 공격 80%"다.
  - `test_minimap_scale`: 24×16 맵이면 48×32픽셀이다.
- [ ] **Step 3: 실행해서 실패 확인**
- [ ] **Step 4: 구현.** 배치는 `docs/images/battle-v13.png`를 따른다. 위 막대, 오른쪽 정보창(부대 → 지형 → 작은 지도)이고, 창은 9조각 테두리다. 커서를 올리기만 해도 `show_unit`과 `show_terrain`이 바뀐다.
- [ ] **Step 5: 실행해서 통과 확인.** 화면을 13차 시안과 나란히 놓고 배치를 눈으로 비교한다.
- [ ] **Step 6: 커밋** `feat: 정보창, 지형칸, 작은 지도, 한 단계 메뉴`

---

### Task 10: 공격 연출, 적 차례, 화면 어둡게 하기, 효과음, 결과 화면

**Files:**
- Create: `game/view/fx.gd`, `game/view/palette_fade.gdshader`, `game/assets/sfx/`(cursor, accept, attack, hit `.wav`), `game/tests/test_fx_logic.gd`
- Modify: `game/view/battle_view.gd`

**Interfaces:**
- Consumes: `BattleState.log`, `EnemyAI.plan`, `UnitSprite`, `Hud`
- Produces:
  - `Fx.play(events: Array) -> Signal`: log 사건을 차례로 연출한다.
    - 공격: 상대 쪽으로 16픽셀 튀어 나갔다 돌아옴 → 맞은 부대 3번 깜빡임 → 피해 숫자 → 병력 막대가 계단식으로 줄어듦(한 칸에 2프레임, 8단계)
    - 반격: 같은 순서
    - 쓰러짐: 4번 깜빡인 뒤 사라짐
    - 깃발 붕괴: "깃발이 꺾였다!" 메시지와 화면 어둡게 하기 1단계
  - `Fx.fade(steps: int, to_dark: bool) -> Signal`: 셰이더로 팔레트를 4단계(100%, 70%, 40%, 0%)로 바꾼다. 한 단계에 6프레임이다.
  - `Fx.bar_steps(from: int, to: int, max: int) -> Array[int]`: 8단계 계단 값
- [ ] **Step 1: 실패하는 테스트 작성** `test_fx_logic.gd`
  - `test_bar_steps`: (500→300, 최대 500)이면 8개 값이고, 단조 감소하며, 마지막은 300이다.
  - `test_fade_levels`: 단계 배율이 [1.0, 0.7, 0.4, 0.0]이다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현.**
  - **적 차례:** 부대마다 커서가 그 부대로 칸 단위로 옮겨 간 뒤, `EnemyAI.plan` 결과대로 걷고, 공격하고, 빠진다. 각 단계 사이에는 짧은 쉼(15프레임)을 둔다.
  - **결과 화면:** 승리나 패배를 띄운다. 어둡게 하기 4단계 → 글자 → 결정 키로 다시 시작한다.
  - **효과음:** 짧은 사각파와 FM 느낌 대체음이다. 대체음은 `tools/art/`가 아닌 `tools/sfx/make_sfx.py`(파이썬 wave)로 만든다.
- [ ] **Step 4: 실행해서 통과 확인.** 그다음 처음부터 끝까지 한 판을 직접 플레이한다. 확인할 것:
  - 매복 출현
  - 깃발 붕괴
  - 치고 빠지기
  - 방진
  - 박사 격려
  - 마을 회복
  - 승리와 패배 화면
- [ ] **Step 5: 커밋** `feat: 공격 연출, 적 차례, 어둡게 하기, 효과음, 결과 화면`

---

## 자체 점검 결과

- **스펙과 대응:**

| 스펙 | 맡은 작업 |
|---|---|
| 2 제약 | Task 1, 7 |
| 4.1 차례와 행동 | Task 5, 8 |
| 4.2~4.4 피해, 병종, 지형 | Task 2, 4 |
| 4.5~4.8 사기, 깃발, 나라 특성, 승패 | Task 5 |
| 4.9 적 AI | Task 6 |
| 5 맵과 부대 | Task 3, 5 |
| 6.1 화면 | Task 1 |
| 6.2 움직임 | Task 8, 10 |
| 6.3 공격 연출 | Task 10 |
| 6.4 UI | Task 8, 9 |
| 6.5 글자와 소리 | Task 9, 10 |
| 7 그림 | Task 7 |
| 8 설치 | Task 1, 9 |

  신라 궁병 사거리 3은 Task 2와 4에서 데이터와 테스트로만 다룬다.
- **이름 일관성:** 다음 이름을 모든 작업에서 같게 썼다.
  - 병종 키: `foot, cavalry, archer, horse_archer, scholar, tiger, flag`
  - 지형 글자: `g f m w b v r`
  - 메서드: `expected`, `roll`, `preview`, `reachable`, `path_to`, `hit_and_run_pending`

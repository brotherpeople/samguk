# 묶음 C: 전투 작업 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 치양 전투를 영걸전처럼 「이동 → 저장 안내 → 출진 장수 고르기 → 전투」로 잇고, 장수 열 명과 전투 중 도구, 두 목록의 오른쪽 정보창, 다듬은 지도와 다시 맞춘 난이도를 넣는다.

**Architecture:** 장수의 능력은 `officers.json`, 장비·소모품은 `items.json`, 전투의 시작 칸·고정 장수·최대 출진은 `maps/chiyang.json`이 가진다. 우리 편 부대는 전투 데이터에 적지 않고, 출진 화면이 고른 장수로 `BattleState`가 만든다. 출진 화면(`SortieView`)은 전투 장면 안의 첫 단계이고, 저장은 「출진 화면 앞」이라는 자리(`battle.sortie`)를 남긴다.

**Tech Stack:** Godot 4.8 GDScript, 파이썬 그림 생성(`tools/art`), 시험은 `game/tests`(GDScript)와 `tools`(pytest).

**Spec:** `docs/superpowers/specs/2027-01-01-prototype2-feedback2-design.md` 4절(묶음 C), 7절, 9절, 부록 A. 인물은 `docs/superpowers/specs/2026-12-28-baekje-characters-design.md` 4.2절(나라 색), 5.2절(아지·목라근자·거칠).

## Global Constraints

- Godot 4.8, 640×400, 정수 배율, Nearest 필터. 16색 MIX 팔레트 × 명도 1.0/0.7/0.4/0.0. HBIOS-SYS 16px 글꼴. 새 그림은 `tools/art`의 파이썬 생성 코드로 만들고 `check_palette.py`를 통과한다.
- 모든 사용자 글은 한국어. 장수의 말은 확정 대사의 말투, 시스템 창은 합니다체(예: 「도구가 없습니다!」, 「더 출진할 수 없습니다」, 「여기서 저장하시겠습니까?」).
- 마우스만으로 끝까지 할 수 있다. 오른쪽 단추는 한 단계 뒤로.
- 저장 형식을 바꾸면 전의 저장 파일도 불러와진다. 장수 넷뿐인 저장은 빠진 장수를 기본값으로 채운다. 치양 전투 도중의 옛 저장(이름 없는 백제 부대가 든 것)은 출진 화면부터 다시 한다.
- 시험은 실제 저장 폴더(`%APPDATA%/Godot/app_userdata/samguk`의 save_*.json, settings.json)를 건드리지 않는다(`user://test_tmp/`).
- 확정 대사 162줄(`docs/story/chapter3-dialogue.md`)과 장면·전투의 확정 대사 글자는 바꾸지 않는다. 새 대사는 [제안]으로 따로 적는다.
- 결과를 대신 정해 주는 안내는 넣지 않는다(기획 기록 47). 할 수 있는 일을 알아보게 하는 표시는 된다.
- 영걸전의 그림·캡처·글자를 베끼지 않는다. 그림은 모두 새로 그린다.
- 상자는 `Hud.box_style(rect.size)`로 그리고, `Hud.window_style()`은 hud.gd 밖에서 부르지 않는다. 예/아니오 단추는 `Hud.draw_box(self, rect, Hud.B)`(옛 테두리).
- 파이썬으로 저장소 파일을 쓸 때 `newline=''`.
- 시험 명령: `"<godot>" --headless --path game -s res://tests/run_tests.gd`(지금 457개 통과, 경고는 「no goods for shop: nowhere」뿐), `python -m pytest tools -q`(52개). 새 PNG나 class_name 뒤에는 `--import`. <godot> = `/c/Users/Hyungmin/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`
- 화면 찍기: `"<godot>" --path game -s <repo>/tools/godot/capture.gd -- <outdir>`(창 모드, 저장소 밖 폴더에).

## Review Focus

1. 출진 화면에서 고정 장수를 누르면 빠지지 않고 「꼭 출진해야 합니다」가 뜬다. 최대 수에서 더 고르면 「더 출진할 수 없습니다」가 뜨고 수가 그대로다. → Task 6 시험
2. 도구: 최대 병력을 넘지 않고, 늘어난 수만큼만 보이며, 곁이 아닌 아군에게는 쓸 수 없고, 쓴 뒤 그 장수는 행동을 마치고 도구는 주머니에서 사라진다. → Task 8 시험
3. 장수 넷뿐인 옛 저장을 불러오면 오류 없이 여섯이 채워지고, 출진 전 저장을 불러오면 출진 화면부터, 옛 전투 도중 저장은 출진 화면부터 시작한다. → Task 1, 7 시험
4. 장수 열 명이 모든 목록(출진 화면, 상황판 장수·도구, 상점의 받을 장수, 오른쪽 정보창의 아군 목록)에 화면 밖으로 넘치지 않고 들어간다. → Task 6, 9, 12 시험
5. 출진에서 빠진 장수의 전투 시작 대사는 건너뛰고, 빠진 장수를 가리키는 조건·이벤트가 있어도 전투가 멈추지 않는다. → Task 5 시험

---

### Task 1: 장수 열 명의 자료

**Files:**
- Modify: `game/data/officers.json`, `game/data/items.json`, `game/rules/game_state.gd`
- Test: `game/tests/test_officers_ten.gd`(새 파일), `game/tests/test_final_fixes.gd`(장수 자료 빠짐 시험이 새 장수도 본다)

**Interfaces:**
- Produces: 장수 id `aji`, `mongnageunja`, `geochil`, `haeru`, `sao`, `gukji`. `officers.json`의 각 항목에 지금 키(`name, face, cls, might, lead, int, troops`)와 새 키 `nation`(`baekje`/`mahan`/`gaya`)을 둔다. 장비 id `gajuksin`(가죽신, 「이동 +1」), `soetugu`(쇠투구, 「방어 5%」), `yongbineul`(용의비늘, 「방어 8%」).
- Produces: `GameState.fill_officers(items: Dictionary) -> void` — `items.start.officers` 가운데 없는 장수를 officers, bag(빈 배열), equip(시작 장비가 있으면), levels, exp에 더한다. `from_dict`가 부른다.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_ten_officers_at_the_start():
	var s := GameState.new_game(Game.items)
	eq(s.officers.size(), 10)
	for id in ["aji", "mongnageunja", "geochil", "haeru", "sao", "gukji"]:
		ok(id in s.officers); ok(Game.officers.has(id)); ok(s.levels.has(id))
	eq(s.equip.aji, "gajuksin"); eq(s.equip.mongnageunja, "soetugu"); eq(s.equip.geochil, "yongbineul")
	ok(not s.equip.has("haeru")); ok(not s.equip.has("sao")); ok(not s.equip.has("gukji"))

func test_new_officers_values():
	# 설계서 4.3절의 표 그대로
	var want := {"aji": ["archer", 66, 58, 64, 5], "mongnageunja": ["foot", 78, 70, 58, 6],
		"geochil": ["foot", 74, 68, 70, 6], "haeru": ["cavalry", 72, 70, 52, 6],
		"sao": ["archer", 64, 60, 58, 5], "gukji": ["scholar", 24, 50, 80, 5]}
	for id in want:
		var o: Dictionary = Game.officers[id]
		eq([o.cls, int(o.might), int(o.lead), int(o.int), int(Game.items.start.levels[id])], want[id])

func test_old_save_with_four_officers_gets_the_rest():
	var d := GameState.new_game(Game.items).to_dict()
	d.officers = ["geunchogo", "geungusu", "makgohae", "goheung"]
	for id in ["aji", "mongnageunja", "geochil", "haeru", "sao", "gukji"]:
		d.bag.erase(id); d.equip.erase(id); d.levels.erase(id); d.exp.erase(id)
	var s := GameState.from_dict(d)
	ok(s != null); eq(s.officers.size(), 10); eq(s.bag.aji, []); eq(s.equip.geochil, "yongbineul")
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 병력은 레벨에 맞춰 정한다: 병종별로 지금 장수의 병력 규칙(기병 500~600, 보병 500, 궁병 400, 박사 300 안팎)을 따르고 보고서에 적는다. 얼굴 키(`face`)는 Task 3이 그릴 이름(장수 id와 같게)을 미리 쓴다. 장비의 `effect` 글은 표시용으로 두고, 효과 값은 Task 2가 더한다.
- [ ] **Step 4: 모든 시험을 돌린다.** 상점·상황판·도구 시험이 장수 넷을 가정했으면 열 명에 맞게 고친다(시험의 뜻은 바꾸지 않는다).
- [ ] **Step 5: 커밋** `feat: 치양의 장수 열 명과 새 장비 셋`

### Task 2: 장비 효과를 전투에 넣기

**Files:**
- Modify: `game/data/items.json`, `game/rules/unit.gd`, `game/rules/combat.gd`, `game/rules/battle_state.gd`
- Test: `game/tests/test_equipment.gd`(새 파일)

**Interfaces:**
- Produces: `items.json` 장비마다 효과 값 `"atk"`(공격 배율 더하기, 0.05), `"def"`(받는 피해 줄이기, 0.05/0.08), `"move"`(이동력 더하기, 1), `"buff_range"`(격려 범위 더하기, 1) 가운데 하나. `Unit.equip: String`(장비 id, 없으면 ""). `BattleState.load_battle(..., officers: Dictionary)`의 officers 항목에 `equip` 키를 더한다.
- Produces: `Combat.expected`가 공격자의 atk, 방어자의 def를 곱한다. `BattleState._move_budget`가 move를 더한다. `BattleState.scholar_buff`의 범위가 buff_range만큼 넓어진다.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 환두대도를 든 근초고왕의 예상 피해가 장비 없을 때의 1.05배(반올림 차이 1 이내), 쇠투구를 쓴 목라근자가 받는 피해가 0.95배, 가죽신을 신은 아지의 이동 범위가 한 칸 더 넓음, 죽간을 든 고흥의 격려가 두 칸 떨어진 아군에게도 닿음, 장비 없는 해루는 그대로.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 전투 저장(`to_dict`/`from_dict`)에 `equip`을 넣고, 없는 옛 저장은 ""로 채운다(`_OPTIONAL`에 TYPE_STRING).
- [ ] **Step 4: 모든 시험을 돌린다.** 피해 값을 못박은 시험이 깨지면 그 시험의 장수에서 장비를 빼서 뜻을 지킨다.
- [ ] **Step 5: 커밋** `feat: 장비 효과를 전투에 넣음`

### Task 3: 얼굴 열하나

**Files:**
- Modify: `tools/art/faces.py`, `tools/art/export.py`
- Test: `tools/art/test_art.py`

**Interfaces:**
- Produces: `assets/story/faces.json`에 `aji`, `mongnageunja`, `geochil`, `haeru`, `sao`, `gukji`와 고구려 병종 얼굴 `goguryeo_cavalry`, `goguryeo_horse_archer`, `goguryeo_foot`, `goguryeo_tiger`, `goguryeo_flag`. 기존 키의 번호는 바꾸지 않고 뒤에 붙인다.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 새 키 열하나가 있고, 얼굴끼리 픽셀이 같은 것이 없고(서로 구별됨), 팔레트 검사를 통과하고, 기존 키의 번호가 그대로인 pytest.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 그린다.** `FACE_LOOKS`에 얼굴 정의를 더한다. 아지는 마한 초록 옷, 거칠은 가야 남색 옷, 나머지는 백제 색(인물 설계서 4.2절). 성격을 얼굴에 담는다: 목라근자는 굳센 중년 무장, 거칠은 젊은 왕족, 아지는 날랜 젊은 왕자, 해루는 말수 적은 호위 장수, 사오는 갯벌 마을의 고을 장수, 국지는 젊은 관리(고흥의 제자). 고구려 병종 얼굴 다섯은 붉은 옷에 병종이 보이는 투구·두건(기병은 깃 달린 투구, 기마 궁수는 가죽 두건, 보병은 둥근 투구, 범 부대는 짐승 가죽, 깃발 부대는 깃대 머리띠)으로 서로 다르게 한다.
- [ ] **Step 4: 시험을 돌리고, `--import`를 한다.** 얼굴 열하나를 한 장에 모은 ×3 미리보기 PNG를 보고서에 붙이고, 직접 보고 어색한 것을 고친다.
- [ ] **Step 5: 커밋** `art: 새 장수 여섯과 고구려 병종 얼굴 다섯`

### Task 4: 조형과 전장 부대 그림

**Files:**
- Modify: `tools/art/people.py`, `tools/art/nations.py`, `tools/art/export.py`
- Test: `tools/art/test_art.py`

**Interfaces:**
- Produces: `assets/story/people.json`에 장수 id 여섯(걷기·서기, 지금 인물과 같은 24×32 틀과 방향 키). `assets/units.json`에 `mahan_archer`, `gaya_foot`. 백제 장수 넷(목라근자·해루·사오·국지)은 지금의 `baekje_foot`/`baekje_cavalry`/`baekje_archer`/`baekje_scholar`를 쓴다.
- Produces: `UnitSprite.row_key(u)`가 `u.nation + "_" + u.cls`를 찾고(지금 규칙), 마한·가야 부대가 그 키로 그려진다.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 새 조형 여섯과 부대 둘이 있고 팔레트를 통과하는 pytest, 그리고 `nation: "mahan", cls: "archer"` 부대와 `gaya`/`foot` 부대가 `units.json`의 행을 찾는 GDScript 시험.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 그린다.** 아지는 마한 초록, 거칠은 가야 남색 병사에 깃발과 허리띠만 백제 노랑(인물 설계서 4.2절). 조형은 얼굴(Task 3)과 옷 색을 맞춘다.
- [ ] **Step 4: 시험을 돌리고, `--import`, 미리보기 PNG를 보고서에 붙인다.**
- [ ] **Step 5: 커밋** `art: 새 장수 조형과 마한·가야 부대`

### Task 5: 치양 전투 데이터를 장수로만

**Files:**
- Modify: `game/data/maps/chiyang.json`, `game/rules/battle_state.gd`, `game/view/battle_view.gd`, `game/view/fx.gd`(시작 대사 건너뛰기), `game/autoload/game.gd`
- Create: `docs/story/chapter3-battle-lines-new.md`([제안] 대사)
- Test: `game/tests/test_sortie_battle.gd`(새 파일), 기존 전투 시험

**Interfaces:**
- Produces: `chiyang.json`의 새 키 `"sortie": {"max": 8, "forced": ["geunchogo", "geungusu"], "slots": [[x,y] × 8], "recommended": [장수 id 8]}`. `units`에는 적만 남고, 우리 장수의 전투 줄(`retreat_line`, `thought`)은 `"officer_lines": {id: {retreat_line, thought}}`로 옮긴다.
- Produces: `BattleState.load_battle(map_txt, battle_json, rules_data, seed, officers: Dictionary, roster: Array[String])` — roster의 장수를 slots 순서대로 세운다. 장수 부대의 능력은 `Game.officers`(might, lead, cls, nation, troops)와 officers 기록(level, exp, equip)에서 온다. 근초고왕은 `is_leader`. 부대 id는 장수 id와 같다(`baekje_scholar` 대신 `goheung`).
- Produces: `BattleView.begin(roster: Array[String]) -> void` — 출진 화면이 부른다. 데이터의 `start_talk`·이벤트 대사에서 `who`가 출진하지 않은 장수면 그 줄을 건너뛴다.
- Produces: 적 부대의 `face`를 병종 얼굴(`goguryeo_cavalry` 등, Task 3)로. 고국원왕은 `gogugwon`.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_player_units_are_only_officers():
	var b := _battle(["geunchogo", "geungusu", "makgohae", "goheung"])
	ok(b.units.filter(func(u): return u.side == 0).all(func(u): return u.officer != ""))
	eq(b.units.filter(func(u): return u.side == 0).size(), 4)

func test_roster_stands_on_the_slots_in_order():
	var info := _info()
	var b := _battle(info.sortie.recommended)
	for i in info.sortie.recommended.size():
		eq(_unit(b, info.sortie.recommended[i]).cell, Vector2i(info.sortie.slots[i][0], info.sortie.slots[i][1]))

func test_enemy_faces_are_one_per_class():
	for entry in _info().units:
		if entry.side == 1 and entry.id != "goguryeo_leader":
			eq(entry.face, "goguryeo_" + entry.cls)

func test_talk_of_an_absent_officer_is_skipped():
	# 고흥이 빠지면 고흥의 시작 대사가 나오지 않고, 남은 대사의 순서는 그대로다
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 백제 이름 없는 부대 넷을 뺀다. 새 장수 여섯의 퇴각 대사와 생각 말풍선을 한 줄씩 [제안]으로 쓴다(말투는 인물 설계서의 성격). 새 대사 파일에 모아 적는다. 고흥의 시작 대사 `who`를 `goheung`으로 바꾼다(글자는 그대로). 전투 조건·이벤트가 가리키는 부대 id도 맞춘다.
- [ ] **Step 4: 모든 시험을 돌린다.** 전투 흐름·저장 시험의 부대 id를 새 규칙에 맞춘다.
- [ ] **Step 5: 커밋** `feat: 치양의 우리 편은 출진한 장수로만`

### Task 6: 출진 장수 고르기 화면

**Files:**
- Create: `game/view/sortie_view.gd`
- Modify: `game/view/battle_view.gd`
- Test: `game/tests/test_sortie_view.gd`(새 파일)

**Interfaces:**
- Consumes: Task 5의 `sortie`, `BattleView.begin(roster)`.
- Produces: `SortieView.open(info: Dictionary, state: GameState) -> Array[String]`(await) — 고른 장수를 officers 순서대로 돌려준다. `SortieView.picked: Array[String]`, `SortieView.toggle(id: String) -> String`(""이면 바뀜, 아니면 띄운 알림 글).
- 문구: 고정 장수 「꼭 출진해야 합니다」, 최대 초과 「더 출진할 수 없습니다」, 아래 수 `"출진 %d/%d"`, 단추 「출진 시작」.

- [ ] **Step 1: 실패하는 시험을 쓴다**

```gdscript
func test_starts_with_the_recommended_lineup():
	var v := _open(); eq(v.picked, _info().sortie.recommended)

func test_forced_officer_stays():
	var v := _open(); eq(v.toggle("geunchogo"), "꼭 출진해야 합니다"); ok("geunchogo" in v.picked)

func test_cannot_pick_past_the_max():
	var v := _open()  # 추천 여덟이 골라진 채
	eq(v.toggle("sao"), "더 출진할 수 없습니다"); eq(v.picked.size(), 8)
	eq(v.toggle("haeru"), ""); eq(v.toggle("sao"), ""); ok("sao" in v.picked)

func test_all_ten_rows_fit_on_screen():
	var v := _open()
	for i in 10: ok(Rect2(0, 0, 640, 400).encloses(v.row_rect(i)))

func test_hover_shows_the_officer():
	# 줄 위에 마우스를 올리면 오른쪽에 그 장수의 얼굴, 병종, 레벨, 경험, 무력, 통솔, 지력, 병력, 장비, 소지품
```
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 만든다.** 설계서 4.2절의 그림대로 왼쪽 목록·오른쪽 정보. 고정 장수 줄은 흐린 글씨(비활성)로. 마우스로 줄을 눌러 넣고 빼며, 「출진 시작」을 누르면 전투가 시작된다(`begin`). 오른쪽 단추는 아무것도 하지 않는다(출진 화면이 첫 단계라 되돌아갈 곳이 없다). 정보 칸의 병력은 장수 열람과 같은 식(`OfficerView`의 병력).
- [ ] **Step 4: 모든 시험을 돌린다. 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 5: 커밋** `feat: 출진 장수 고르기 화면`

### Task 7: 출진 전 흐름(저장 안내, 두 가지 이동)

**Files:**
- Modify: `game/view/scene_view.gd`(`battle` 명령), `game/autoload/game.gd`, `game/view/battle_view.gd`, `game/view/world_view.gd`, `game/view/func_menu.gd`
- Test: `game/tests/test_sortie_flow.gd`(새 파일), `game/tests/test_scene_chain.gd`

**Interfaces:**
- Produces: 장면의 `{"cmd": "battle", ...}`는 「여기서 저장하시겠습니까?」 예/아니오 → (예) 저장 칸 고르기(`FuncMenu.open_save` 흐름) → 전투 장면(출진 화면부터). 이때의 저장은 `battle: {"map", "win", "sortie": true}`이고, 불러오면 출진 화면부터 시작한다.
- Produces: `Game.read_slot`이 `battle.sortie`를 받아들이고, 옛 형식의 전투 도중 저장(`known_units`가 거짓, 곧 백제 이름 없는 부대가 든 것)은 `{"map", "win", "sortie": true}`로 바꿔 받는다(버리지 않음).
- Produces: 전투 데이터의 `"march": {"from": 도시 id, "to": 도시 id}`가 있으면 저장 안내 전에 도시 지도 위로 군대가 자동으로 움직이는 장면을 보여 준다(`WorldView.march(from, to) -> Signal`). 치양에는 `march`가 없다(플레이어가 직접 갔다).

- [ ] **Step 1: 실패하는 시험을 쓴다** — 저장 안내에서 「아니오」면 저장 없이 출진 화면, 「예」면 저장 칸 창이 뜨고 쓴 칸을 불러오면 출진 화면부터, 옛 전투 도중 저장을 불러오면 출진 화면부터, `march`가 있는 시험 전투 데이터에서 군대가 from에서 to로 움직인 뒤 저장 안내가 뜬다, 장면 사슬 자동 실행이 출진 화면을 지나 전투까지 간다.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 저장 안내 창과 예/아니오는 지금의 턴 종료 확인 창과 같은 모양.
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 커밋** `feat: 출진 전 저장 안내와 자동 행군`

### Task 8: 전투 중 도구

**Files:**
- Modify: `game/view/hud.gd`(`menu_options`), `game/view/battle_view.gd`, `game/rules/battle_state.gd`, `game/view/fx.gd`
- Test: `game/tests/test_battle_items.gd`(새 파일)

**Interfaces:**
- Produces: `Hud.menu_options(cls, can_attack)`이 「도구」를 「취소」 앞에 넣는다(예: 「공격 / 대기 / 도구 / 취소」). 공격은 지금처럼 메뉴나 적을 눌러서 한다.
- Produces: `BattleState.use_item(user: Unit, target: Unit, item: String) -> Dictionary` — `{"troops": 실제로 는 수, "morale": 실제로 오른 값}`. 곁(상하좌우 한 칸)이나 자기 자신만, 최대 병력·사기 최대를 넘지 않는다. 쓴 장수는 행동을 마친다. 로그에 `{"type": "item", ...}`를 남긴다.
- Produces: 주머니는 `Game.state.bag[장수 id]`에서 바로 뺀다(전투가 끝나도 돌아오지 않음).
- 문구: 「도구가 없습니다!」(효과음과 함께), 「%s의 병력이 늘었습니다」, 「%s의 사기가 올랐습니다」. 연출: 병력 막대가 차오름 → 「+300」처럼 실제로 는 수.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 빈 주머니면 알림만 뜨고 행동이 남음, 약초가 병력 450/500 장수에게 +50만 주고 표시도 +50, 두 칸 떨어진 아군은 대상에 없음, 쓴 뒤 그 장수가 acted이고 주머니에서 약초가 하나 줄어듦, 탁주가 사기를 20 올리되 최대를 넘지 않음.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 대상 고르기는 공격 대상 고르기와 같은 방식(칸 표시, 누르기, 오른쪽 단추로 뒤로).
- [ ] **Step 4: 모든 시험을 돌린다. 연출 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 5: 커밋** `feat: 전투 중 도구`

### Task 9: 오른쪽 정보창과 병력 막대

**Files:**
- Modify: `game/view/hud.gd`, `game/view/battle_view.gd`
- Test: `game/tests/test_hud_lists.gd`(새 파일), 탭을 쓰던 기존 시험

**Interfaces:**
- Produces: 탭(`TABS`, `TAB_RECTS`, `tab`)을 없앤다. 평소에는 아군 목록과 적군 목록이 한눈에 보이고, 마우스를 유닛 위에 올렸을 때만 그 부대의 정보(초상화, 병력, 사기, 생각 또는 공격 예상)가 목록 자리에 뜬다. 미니맵은 그대로.
- Produces: `Hud.bar_color(troops: int, most: int) -> Color` — 60% 초과 초록, 30% 초과 60% 이하 노랑, 30% 이하 빨강. 목록 한 칸은 이름과 그 아래 가로로 긴 병력 막대.
- Produces: 목록을 누르면 그 부대로 카메라가 간다(지금 규칙). 매복 중인 부대는 나오지 않는다.

- [ ] **Step 1: 실패하는 시험을 쓴다** — `bar_color(301,500)` 초록, `(300,500)` 노랑, `(151,500)` 노랑, `(150,500)` 빨강, 아군 여덟과 적 열두 안팎이 모두 화면(패널) 안에 들어감, 마우스가 빈 칸이면 목록, 유닛 위면 그 정보, 공격 대상을 고를 때 예상 피해가 정보 안에 보임.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 아군·적군을 위아래로 나눠 먼저 해 보고, 줄이 넘치면 한 줄 높이를 줄이거나 막대를 이름 옆에 둔다. 고른 배치와 이유를 보고서에 적는다.
- [ ] **Step 4: 모든 시험을 돌린다. 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 5: 커밋** `feat: 오른쪽 정보창을 두 목록과 병력 막대로`

### Task 10: 치양 지도 다듬기와 난이도

**Files:**
- Modify: `game/data/maps/chiyang.txt`, `game/data/maps/chiyang.json`
- Create: `game/tests/test_balance.gd`(자동 백제군 시뮬레이션), `docs/superpowers/reports/2027-01-02-chiyang-terrain.md`(고증 근거)
- Test: 기존 지도·전투 시험

**Interfaces:**
- Consumes: Task 5의 `sortie.slots`, `recommended`.
- Produces: `test_balance.gd`의 자동 백제군: 왕과 깃발, 거의 꺾인 적을 먼저 노리고 8턴부터 왕도 나아간다(기획 기록 49의 시뮬레이션). `Balance.run(roster, seeds) -> {"wins", "hits_to_rout"}`.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 기준 편성(recommended)이 40판 가운데 35판 이상 이김, 다른 편성 둘(사오·국지를 넣고 해루·아지를 뺀 것, 최소 편성 근초고왕·근구수)이 25판 이상 이김, 적이 평균 2~3번 맞고 퇴각. 시간이 길면 seed 수는 그대로 두고 시험을 `run_tests.gd`의 느린 묶음으로 둔다.
- [ ] **Step 2: 시험이 실패하는지 본다(지금 데이터로 먼저 돌려 숫자를 적는다).**
- [ ] **Step 3: 고친다.** 치양을 황해남도 배천 일대(예성강 하류의 서쪽, 낮은 구릉과 논밭, 강을 낀 평야, 학설이 갈림)로 보고 강·구릉·숲·마을·길을 다듬는다. 크기를 바꾸면 시작 칸, 매복 칸, 카메라 한계, 미니맵을 함께 맞춘다. 적은 12부대 안팎. 근거는 보고서에 적는다.
- [ ] **Step 4: 모든 시험을 돌린다. 지도 전체 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 5: 커밋** `feat: 치양 지도 다듬기와 난이도 다시 맞춤`

### Task 11: 전체 화면 옵션

**Files:**
- Modify: `game/rules/settings.gd`, `game/autoload/game.gd`, `game/view/func_menu.gd`
- Test: `game/tests/test_menus.gd`

**Interfaces:**
- Produces: `Settings.fullscreen := false`(저장·읽기, 없는 옛 파일은 false). `Game.toggle_fullscreen() -> bool`(설정 저장, `DisplayServer.window_set_mode` 적용). 시작할 때 설정대로 적용.
- Produces: 시스템 창(상황판 「시스템」과 전투의 기능 메뉴)에 「전체 화면」/「창 모드」 줄(지금 상태의 반대를 보여 줌, 효과음 줄과 같은 방식).

- [ ] **Step 1: 실패하는 시험을 쓴다** — 설정 파일에 fullscreen이 저장되고 읽힘, 없는 옛 파일은 false, 시스템 창의 줄 글이 상태에 따라 바뀜. 시험은 `DisplayServer`를 헤드리스에서 바꾸지 않도록 적용 함수를 갈아 끼울 수 있게 한다.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 전체 화면도 정수 배율이다(지금 프로젝트 설정). 
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 커밋** `feat: 시스템 창에 전체 화면 옵션`

### Task 12: 장수 열 명을 위한 목록 손질

**Files:**
- Modify: `game/view/items_view.gd`, `game/view/shop_view.gd`, `game/view/list_menu.gd`(필요하면), `game/view/hud.gd`(조건 창 끝 표시)
- Test: `game/tests/test_lists_ten.gd`(새 파일)

**Interfaces:**
- 묶음 D에서 미룬 것: 상점의 받을 장수 목록과 아래 대화창이 겹치지 않음(11명쯤부터 겹친다고 계산됨), 도구 정리의 장수 목록이 열 명에서 화면 안, 도구 정리의 하위 목록 맨 위에 「누구의 주머니」·「무슨 도구」를 한 줄로 보여 줌, 승리·패배 조건 창의 끝 표시가 가장 긴 줄과 8px 넘게 떨어짐.

- [ ] **Step 1: 실패하는 시험을 쓴다** — 위 넷을 장수 열 명으로 시험한다.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.**
- [ ] **Step 4: 모든 시험을 돌린다. 화면을 찍어 보고서에 붙인다.**
- [ ] **Step 5: 커밋** `fix: 장수 열 명에 맞춘 목록`

### Task 13: 기록

**Files:**
- Modify: `docs/planning-log.md`(51번), 설계서 4절의 바뀐 값 표시, 설계서 1.2절(전체 화면: 사용자가 정함)

- [ ] **Step 1: 기획 기록 51번을 쓴다.** 2027-01-02의 사용자 결정: 전체 화면은 시스템 설정에 옵션으로. 묶음 C에서 정한 것 가운데 사용자가 정한 것만 [확정]으로, 만드는 사람이 정한 것은 [제안]으로. 형식은 50번과 같다.
- [ ] **Step 2: 설계서 4절에서 만든 값이 제안과 다르면 그 줄 끝에 `(바뀜: …)`을 단다.** 1.2절의 「전체 화면 전환」 줄에 `(바뀜: 2027-01-02 사용자가 시스템 설정의 옵션으로 정함, 묶음 C에서 만듦)`.
- [ ] **Step 3: 커밋** `docs: 기획 기록 51, 묶음 C 결과 반영`

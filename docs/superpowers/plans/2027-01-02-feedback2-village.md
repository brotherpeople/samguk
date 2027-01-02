# 묶음 E: 마을 작업 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 한성 마을의 상인 대화를 영걸전처럼 「물건 → 개수 → 받을 장수 → 확인」으로 잇고, 가만히 선 인물마다 여섯 역할 가운데 하나를 주며, 마을 나무를 한국 소나무로 바꾼다.

**Architecture:** 상인 대화는 `ShopView`가 그대로 맡고, 개수 창은 새 작은 보기(`CountBox`)로 둔다. 사는 규칙은 `Shop.buy(state, items, item_id, officer, count)`가 갖는다. 인물 역할은 장면 데이터의 `"role"`과 그 값으로 적고, `SceneView`가 말을 걸 때 역할에 따라 움직인다. 한 번만 일어나는 역할은 `Game.state.flags`에 흔적을 남겨 저장된다.

**Tech Stack:** Godot 4.8 GDScript, 파이썬 그림 생성(`tools/art`), 시험은 `game/tests`(GDScript)와 `tools`(pytest).

**Spec:** `docs/superpowers/specs/2027-01-01-prototype2-feedback2-design.md` 5절(묶음 E), 7절, 9절 4번.

## Global Constraints

- Godot 4.8, 640×400, 정수 배율, Nearest 필터. 16색 MIX 팔레트 × 명도 1.0/0.7/0.4/0.0. HBIOS-SYS 16px 글꼴. 새 그림은 `tools/art`의 파이썬 생성 코드로 만들고 `check_palette.py`를 통과한다.
- 모든 사용자 글은 한국어. 상인과 마을 사람의 말은 확정 대사의 말투, 시스템 창은 합니다체.
- 마우스만으로 끝까지 할 수 있다. 오른쪽 단추는 한 단계 뒤로.
- 저장 형식을 바꾸면 전의 저장 파일도 불러와진다.
- 시험은 실제 저장 폴더(`%APPDATA%/Godot/app_userdata/samguk`의 save_*.json, settings.json)를 건드리지 않는다(`user://test_tmp/`). 고디 시험을 두 개 동시에 돌리지 않는다.
- 확정 대사(`docs/story/chapter3-dialogue.md`의 확정 줄, 장면 데이터의 확정 대사 글자)는 바꾸지 않는다. 새 대사는 [제안]으로 `docs/story/chapter3-village-lines-new.md`에 적는다. 피난민의 말은 확정 대사의 사연(치양에서 곡식을 빼앗김)과 맞춘다.
- 결과를 대신 정해 주는 안내는 넣지 않는다(기획 기록 47).
- 영걸전의 그림·캡처·글자를 베끼지 않는다.
- 상자는 `Hud.box_style(rect.size)`, 예/아니오 단추는 `Hud.draw_box(self, rect, Hud.B)`. `Hud.window_style()`은 hud.gd 밖에서 부르지 않는다. 확인 창은 `AskBox`를 쓴다.
- 파이썬으로 저장소 파일을 쓸 때 `newline=''`.
- 시험 명령: `"<godot>" --headless --path game -s res://tests/run_tests.gd`(지금 542개 통과, 경고는 「no goods for shop: nowhere」와 종료 누수뿐), `python -m pytest tools -q`(58개). 새 PNG나 class_name 뒤에는 `--import`. <godot> = `/c/Users/Hyungmin/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`
- 화면 찍기: `"<godot>" --path game -s <repo>/tools/godot/capture.gd -- <outdir>`(창 모드, 저장소 밖 폴더에).

## Review Focus

1. 근초고왕 주머니가 가득 찬 채 피난민 노인에게 말을 걸면 물건을 받지 않고 「도구가 모두 찼습니다. 정리한 뒤 다시 오십시오」가 뜬다. 정리한 뒤 다시 걸면 한 번만 받고, 저장·불러오기 뒤에도 다시 주지 않는다. → Task 2·3 시험
2. 개수 창: 1보다 작게, 돈이나 받을 장수의 빈칸보다 크게 고를 수 없고, 합계가 개수와 함께 바뀐다. 돈이 모자라거나 주머니가 차면 그 단계에 머문다. → Task 1 시험
3. 「아니오」는 장수 고르기로 돌아가고 돈과 주머니가 그대로다. 오른쪽 단추는 어느 단계에서든 한 단계 뒤로 가고, 물건 목록에서 누르면 「감사합니다. 또 오십시오」로 끝난다. → Task 1 시험
4. 한 번 성문으로 나간 사관은 장면을 다시 들어와도, 저장을 불러와도 한성에 없다. → Task 3 시험
5. 소나무가 길, 성문·가게 입구, 말을 걸 인물의 칸과 그 앞 칸을 가리지 않는다(막는 칸이 아니어도 그림이 인물을 덮지 않는다). → Task 4 시험

---

### Task 1: 상인 대화

**Files:**
- Modify: `game/view/shop_view.gd`, `game/rules/shop.gd`
- Create: `game/view/count_box.gd`
- Test: `game/tests/test_shop_talk.gd`(새), 기존 상점 시험(`test_shop*.gd`, `test_lists_ten.gd`)

**Interfaces:**
- Produces: `Shop.buy(state, items, item_id, officer, count := 1) -> String`("ok", "no_gold", "full"). 전부 사거나 하나도 사지 않는다.
- Produces: `Shop.max_count(state, items, item_id, officer) -> int` = min(돈 ÷ 값, 주머니 빈칸). 0이면 고를 수 없다.
- Produces: `CountBox`(위아래 화살표 단추, 「n개 합계 nG」, 「예」 단추). `ShopView`가 시험에서 쓸 수 있게 `count_up()`, `count_down()`, `confirm_count()`를 둔다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - 처음 말: 「저는 상인입니다만…」 뒤 물건 목록.
  - 물건을 고르면 「'약초'를 선택하셨습니다. 몇 개 필요하십니까?」와 개수 창(처음 1개, 합계 50G).
  - 개수는 1 아래로, `max_count` 위로 가지 않는다. 합계가 바뀐다.
  - 개수를 정하면 「어느 분께 드릴까요?」 장수 목록(열 명).
  - 장수를 고르면 「'근구수' 님께 드립니다. 맞습니까?」와 예/아니오.
  - 「예」: 돈이 개수×값만큼 줄고 그 장수 주머니에 개수만큼 들어간다. 「감사합니다. 또 필요한 것이 있습니까?」 뒤 물건 목록.
  - 「아니오」: 장수 목록으로 돌아가고 돈·주머니 그대로.
  - 고른 장수의 빈칸이 개수보다 적으면 「더 가질 수 없습니다」를 띄우고 장수 목록에 머문다. 돈이 한 개 값보다 적으면 물건을 고를 때 「돈이 모자랍니다」를 띄우고 물건 목록에 머문다.
  - 물건 목록에서 오른쪽 단추: 「감사합니다. 또 오십시오」 뒤 닫힘. 개수 창·장수 목록·확인 창에서 오른쪽 단추는 한 단계 뒤로.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 받을 장수 목록의 최대 개수는 고른 장수마다 다르므로, 개수는 장수를 고르기 전에 정하고 장수를 고를 때 빈칸을 견준다(설계서 5.1의 순서). 개수 창의 최대는 돈과 「가장 빈칸이 많은 장수의 빈칸」 가운데 작은 쪽이다. 그래서 `max_count`의 officer 인자는 ""이면 모든 장수 가운데 가장 큰 빈칸을 쓴다. 기존 「값이 모자랍니다」「그분은 더 지니실 수 없습니다」는 설계서 문구로 바꾼다.
- [ ] **Step 4: 모든 시험을 돌리고, 네 단계 화면을 찍어 본다.**
- [ ] **Step 5: 커밋** `feat: 영걸전식 상인 대화`

### Task 2: 가만히 선 인물의 여섯 역할

**Files:**
- Modify: `game/view/scene_view.gd`(말 걸기), 필요하면 `game/rules/game_state.gd`
- Create: `game/data/scenes/test_roles.json`(시험용 장면)
- Test: `game/tests/test_roles.gd`(새)

**Interfaces:**
- Produces: 장면 데이터의 인물 항목 `"role"`과 값:
  - `{"role": "give", "item": id, "line": 글, "flag": f}`: 말한 뒤 근초고왕 주머니에 바로 넣는다. 가득 차 있으면 「도구가 모두 찼습니다. 정리한 뒤 다시 오십시오」를 띄우고 주지 않는다. 준 뒤에는 `flag`를 세우고 `lines`만 말한다.
  - `{"role": "move", "line": 글, "to": [x, y], "flag": f}`: 말한 뒤 `to`까지 걸어가 사라지고 `flag`를 세운다. `flag`가 선 장면에서는 처음부터 없다.
  - `{"role": "talk", "talk": [{"who", "text"}, …], "flag": f}`: 근초고왕과 주고받는다. 한 번 한 뒤에는 `lines`만 말한다.
  - `{"role": "join", "officer": id, "line": 글, "flag": f}`: 말한 뒤 그 장수를 `Game.state.officers`에 더하고(`fill_officers`의 기본값) 장면에서 사라진다.
  - `{"role": "guard"}`: 지금처럼 `lines`로 조언만 한다.
  - `{"role": "event", "script": [명령…], "flag": f}`: 말을 걸면 그 명령들을 장면 대본처럼 돌린다. 한 번만.
  - `"shop"`이 있는 인물은 가게다(역할 검사에서 가게로 센다).
- Produces: 시험 도우미 `SceneView.roles_ok(scene: Dictionary) -> Array[String]`: `still`인 인물 가운데 역할도 가게도 없는 인물의 id 목록.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_roles.json`에 여섯 역할 인물을 하나씩 두고 각각 돈다. give는 주머니 가득 → 안 줌 → 하나 버림 → 다시 걸기 → 받음 → 또 걸기 → 안 줌 → 저장·불러오기 → 안 줌. move는 사라진 뒤 장면을 다시 열어도, 저장을 불러와도 없다. join은 장수 수가 하나 늘고 출진 화면·장수 열람에 나온다. 모든 장면 데이터에 대해 `roles_ok`가 빈 목록(한성·치양 막사 등 실제 장면 포함; 시험용 장면은 빼도 된다).
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 걸어 나가는 길은 기존 `walk`와 길찾기를 쓴다. 역할 없는 `still` 인물이 있는 실제 장면에는 `"role": "guard"`를 단다(대사는 그대로).
- [ ] **Step 4: 모든 시험을 돌린다.**
- [ ] **Step 5: 커밋** `feat: 가만히 선 인물의 여섯 역할`

### Task 3: 한성의 배치

**Files:**
- Modify: `game/data/scenes/hanseong_town.json`
- Create: `docs/story/chapter3-village-lines-new.md`([제안] 대사)
- Test: `game/tests/test_hanseong_roles.gd`(새)

**Interfaces:**
- Consumes: Task 2의 역할.

- [ ] **Step 1: 실패하는 시험을 쓴다.** 설계서 5.2의 표대로:
  - 늙은 병사: guard(지금 대사).
  - 피난민 노인: give, 약초 하나, 「보잘것없지만 받아 주십시오」. 근초고왕이 받는다. 피난민 장면(`hanseong_refugees`)이 지난 뒤의 자리에서 준다.
  - 사관: move, 「저는 치양으로 먼저 가 보겠습니다」 뒤 성문으로 걸어 나가 사라진다.
  - 피난민 아낙: talk, 근초고왕과 두세 마디([제안], 남편이 마을에 남았다는 지금 대사의 사연과 맞춘다).
  - 상인: 가게(지금 가게 안 상인과 같은 가게로 들어가는 안내 대사는 그대로).
  - 한성의 `still` 인물이 모두 역할이나 가게를 가진다.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 새 대사는 데이터와 `chapter3-village-lines-new.md`에 같이 적고 [제안]으로 표시한다.
- [ ] **Step 4: 모든 시험을 돌리고 세 장면(받기, 사관이 나감, 아낙과 대화)을 찍어 본다.**
- [ ] **Step 5: 커밋** `feat: 한성 사람들의 역할`

### Task 4: 한국 소나무

**Files:**
- Modify: `tools/art/iso_art.py`(새 `p_pine`), `tools/art/export.py`, `tools/art/test_art.py`, `game/data/scenes/hanseong_town.json`
- Test: `tools/art/test_art.py`, `game/tests/test_hanseong_roles.gd`(가림 시험) 또는 새 시험

**Interfaces:**
- Produces: 소품 `"pine"`(1칸). 붉은 갈색 줄기(살짝 굽음), 층층이 옆으로 퍼진 짙은 초록 가지 덩이 셋 이상, 솔잎 결.

- [ ] **Step 1: 실패하는 시험을 쓴다.** 그림: 소품 목록에 `pine`, 줄기에 붉은 갈색, 가지에 짙은 초록이 있고 팔레트를 지킨다. 장면: 한성의 `tree`가 모두 `pine`이고 수가 지금(8)보다 많다. 어떤 소나무도 길(`d`) 칸, 성문·가게 입구 칸과 그 앞 칸, `still` 인물의 칸과 그 앞(대각 아래 둘) 칸에 없다.
- [ ] **Step 2: 시험이 실패하는지 본다.**
- [ ] **Step 3: 고친다.** 전투 지도의 숲 그림과 치양 막사의 나무는 바꾸지 않는다(설계서 5.3). `tree` 소품은 다른 곳에서 쓰므로 지우지 않는다.
- [ ] **Step 4: 모든 시험과 `check_palette.py`를 돌리고, ×3 미리보기와 한성 전체 화면을 찍어 본다.**
- [ ] **Step 5: 커밋** `feat: 한성 마을 나무를 소나무로`

### Task 5: 기록

**Files:**
- Modify: `docs/planning-log.md`(52번), 설계서 5절의 바뀐 값 표시

- [ ] **Step 1: 기획 기록 52번을 쓴다.** 51번과 같은 형식. 묶음 E에서 사용자가 정한 것(설계서의 [사용자] 줄)과 만드는 사람이 정한 것([제안])을 나누어 적는다.
- [ ] **Step 2: 설계서 5절에서 만든 값이 다르면 그 줄 끝에 `(바뀜: …)`을 단다.**
- [ ] **Step 3: 커밋** `docs: 기획 기록 52, 묶음 E 결과 반영`

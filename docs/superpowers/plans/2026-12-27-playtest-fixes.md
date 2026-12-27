# 첫 플레이 의견 반영 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 전투 시제품에 첫 플레이 의견(설계 10장)을 반영한다.

**Architecture:** 규칙 변경(반격, 방진 기록)은 `game/rules/`에서 테스트하고, 화면 변경은 `game/view/`에서 한다. 새 그림(어두운 맵, X 무늬, 화살표 커서)은 `tools/art/export.py`가 만든다.

**Tech Stack:** Godot 4.8 GDScript, Python 3.12 + Pillow

**Spec:** `docs/superpowers/specs/2026-12-27-battle-prototype-design.md` 10장(우선), 나머지 장

## Global Constraints

- 팔레트 16색 MIX(K 110, B 421, b A63, s DA7, w FEC, G 232, g 562, l 994, N 124, n 358, c 8BC, r C31, R 611, y EB3, H 443, h BA9, 각 자리 ×17)와, 그 색에 명도 배율(1.0, 0.7, 0.4, 0.0)을 곱한 색만 화면에 쓴다.
- 반투명, 그라데이션, 이징, 확대·축소, 입자 효과 금지. 움직임은 1프레임 4픽셀. 640×400, 정수 배율.
- 글자는 HBIOS-SYS 16px(또는 32px). 안티앨리어싱 끔.
- 모든 규칙 수치는 `game/data/rules.json` 한 곳에서 읽는다.
- 테스트: `<godot> --headless --path game -s res://tests/run_tests.gd`(지금 78개 통과), `python -m pytest tools -q`(지금 11개 통과), 장면 확인 `<godot> --headless --path game --quit-after 300`.

## Review Focus

- 범위 표시 중 다른 부대 클릭, 적 클릭, 빈 칸 클릭이 섞일 때 상태가 꼬이지 않아야 한다. 각 경우 다음 입력이 정상으로 먹어야 한다.
- 알림 창이 떠 있는 동안 들어온 입력이 뒤에 있는 맵에 새어 들어가면 안 된다.
- 맵 가장자리 부대를 가운데로 옮길 때 화면이 맵 밖으로 나가면 안 된다(스크롤은 맵 범위 안으로 제한).
- 16px 글자로 바뀐 뒤에도 모든 창 안의 글자가 창 테두리 안에 들어와야 한다.
- 깃발 붕괴 연출 도중 남은 부대가 0이 되거나 전투가 끝나도 연출이 멈추지 않고 결과 화면으로 가야 한다.

---

### Task 11: 반격 병종 제한과 방진 기록

**Files:**
- Modify: `game/data/rules.json`, `game/rules/combat.gd`, `game/rules/battle_state.gd`, `game/rules/rules_data.gd`(필요하면)
- Test: `game/tests/test_combat.gd`, `game/tests/test_battle_state.gd`

**Interfaces:**
- Produces:
  - `Combat.counter_ratio(def, att)`는 `classes[def.cls].counter`(0이면 반격 없음)와 기존 조건(맞붙음, 동요 아님)만 쓴다.
  - `Combat.phalanx_cut(def, units) -> float`: 방진이 줄인 비율(0.0~phalanx_max)이다.
  - log의 `attack`과 `counter` 사건에 `"phalanx": float` 키를 더한다(0.0이면 방진 없음).

- [ ] **Step 1: 실패하는 테스트**
  - `test_only_tiger_counters`: 보병, 기병, 깃발 부대는 맞붙은 상대에게 `counter_ratio`가 0이고, 범 부대는 0.5다.
  - `test_baekje_foot_no_counter`: 백제 보병도 0이다.
  - `test_phalanx_logged`: 방진이 걸린 백제 보병을 치면 log의 `attack` 사건 `phalanx`가 0.1 이상이다. 방진이 없으면 0.0이다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현**
  - rules.json `counter` 값: foot 0.0, cavalry 0.0, flag 0.0, tiger 0.5. 나머지는 지금 값 그대로(0.0)다.
  - `nation.baekje_foot_counter` 키와 코드, 관련 테스트를 지운다.
  - 기존 반격 테스트(R8~R11)가 맞붙은 보병을 쓰면 반격하는 쪽을 범 부대로 바꾼다. 계산식은 바꾸지 않는다.
- [ ] **Step 4: 전체 테스트 통과 확인.** 자동 대전 집계가 바뀌는 것은 괜찮다.
- [ ] **Step 5: 커밋** `feat: 반격은 범 부대만, 방진 발동 기록`

### Task 12: 글꼴, 커서 소리, 화살표 마우스 커서

**Files:**
- Modify: `game/view/hud.gd`, `game/view/fx.gd`, `game/view/action_menu.gd`, `game/view/cursor.gd`, `tools/art/export.py`(또는 ui 그림 생성 파일), `game/assets/ui.png`, `game/assets/ui.json`
- Create: `game/assets/fonts/HBIOS-SYS.ttf.import` 설정(안티앨리어싱 끔, 힌팅 없음, 서브픽셀 끔)
- Delete: `game/assets/fonts/Galmuri11.ttf`, `Galmuri11-Bold.ttf`, Galmuri `LICENSE.txt`와 그 `.import`
- Test: `game/tests/test_hud.gd`(있으면) 또는 `game/tests/test_final_fixes.gd`

**Interfaces:**
- Produces: `Hud.FONT`는 HBIOS-SYS, `Hud.FONT_SIZE := 16`. Fx와 ActionMenu는 Hud의 글꼴 상수를 쓴다.
- Produces: `ui.json`에 `arrow` 키(`left`, `right`, `up`, `down`마다 [x,y,w,h], 16×16)를 더한다.

- [ ] **Step 1: 실패하는 테스트**
  - `test_font_is_hbios`: `Hud.FONT.resource_path`가 HBIOS-SYS.ttf이고 `Hud.FONT_SIZE`는 16이다.
  - `test_names_fit_16px`: chiyang.json의 모든 부대 이름과 병종 이름이 16px에서 `Hud.NAME_WIDTH` 안에 들어간다.
  - `test_ui_arrows`: `ui.json`에 화살표 네 방향이 있고, 그 칸의 픽셀이 MIX 색이거나 투명이다.
  - pytest `test_arrows_in_ui`: export가 만든 ui.png 화살표 칸이 팔레트 검사를 통과한다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현**
  - 모든 창의 글자를 HBIOS-SYS 16px로 바꾼다. 줄 간격과 창 크기를 16px 글자에 맞춰 다시 잡는다. 결과 화면의 큰 글자는 32px로 쓴다.
  - 커서 소리는 방향키 입력(`_step`)일 때만 낸다. 마우스로 움직일 때(`_hover`)는 내지 않는다.
  - 화살표 4개를 팔레트 색으로 그려 ui.png에 더한다. 마우스가 맵 창 가장자리 칸에 있으면 `Input.set_custom_mouse_cursor`로 그 방향 화살표를 보이고, 벗어나면 기본 커서로 되돌린다.
  - Galmuri 파일을 지우고 `planning-log.md` 36번 아래에 「Galmuri 대신 HBIOS-SYS를 쓴다」를 한 줄로 적는다.
- [ ] **Step 4: 테스트 통과, headless 장면 실행에 오류 없음.** 임시 창 실행으로 스크린샷을 찍어 글자가 창 안에 들어오는지 본다.
- [ ] **Step 5: 커밋** `feat: HBIOS-SYS 글꼴, 키보드에만 커서 소리, 가장자리 화살표 커서`

### Task 13: 부대 고르기, 범위 어둡게, 행동 메뉴와 지형 창 위치

**Files:**
- Modify: `game/view/battle_view.gd`, `game/view/map_view.gd`, `game/view/hud.gd`, `game/view/unit_sprite.gd`, `tools/art/export.py`, `tools/art/test_art.py`
- Create: `game/assets/maps/chiyang_dark_0.png`, `chiyang_dark_1.png`(export가 만든다)
- Test: `game/tests/test_view_logic.gd`

**Interfaces:**
- Produces:
  - `MapView.show_range(cells: Dictionary, blocked: Array[Vector2i])`: 범위 밖 칸은 어두운 맵 그림으로 그리고, 범위 안 칸은 밝은 그림으로 그린다. `blocked` 칸에는 X 무늬(ui.png의 `blocked` 칸, 32×32)를 그린다.
  - `MapView.center_on(c: Vector2i) -> Vector2i`: c를 맵 창 가운데에 두는 스크롤 값을 돌려준다. 맵 범위 밖으로는 나가지 않는다.
  - `BattleView.blocked_cells(u) -> Array[Vector2i]`: 이동력으로는 닿지만 다른 부대가 있어 멈출 수 없는 칸이다.
  - `Hud.menu_position(unit_screen: Vector2i, size: Vector2i) -> Vector2i`: 부대 오른쪽에 두고, 맵 창을 넘으면 왼쪽에 둔다.
  - `Hud.show_terrain_popup(cell_screen: Vector2i, t: String, cls: String)`와 `Hud.close_popup()`. 오른쪽 지형칸(`TERRAIN_BOX`)은 지우고, 그 자리만큼 작은 지도를 키운다.

- [ ] **Step 1: 실패하는 테스트**
  - `test_center_on_clamps`: 맵 가운데 칸이면 그 칸이 맵 창 가운데에 온다. (0,0)과 (23,15)는 스크롤 값이 0..(맵-창) 안이다.
  - `test_blocked_cells`: 이동 범위 안에 아군 한 명이 서 있으면 그 칸이 결과에 들어 있고, `reachable`의 멈출 수 있는 칸에는 없다.
  - `test_menu_position_flips`: 맵 창 오른쪽 끝 부대면 메뉴가 왼쪽에 오고, 메뉴가 맵 창을 벗어나지 않는다.
  - pytest `test_dark_map`: 어두운 맵의 모든 픽셀이 MIX×0.7 색 중 하나이고, 밝은 맵과 크기가 같다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현**
  - **아군 부대를 골랐을 때:** 커서와 입력을 잠근다. 부대를 두 번 깜빡이고, 화면을 `center_on`까지 칸 단위로 옮긴다(한 칸에 2프레임). 그다음 이동 범위와 blocked를 보인다.
  - **범위가 보이는 중:** 다른 아군을 누르면 지금 선택을 취소하고(규칙 상태는 바꾸지 않음) 새 부대로 위 순서를 다시 한다.
  - **적 부대를 눌렀을 때:** 깜빡이기와 가운데로 옮기기를 한 뒤 그 부대의 이동 범위를 보인다. 가운데에 「이동 가능한 유닛이 아닙니다」 창을 180프레임 띄운다(결정, 취소, 클릭으로 일찍 닫힘). 닫히면 범위를 지우고 IDLE로 돌아간다.
  - **공격 대상을 고를 때:** 공격할 수 있는 칸만 밝게 두고 나머지는 어둡게 한다.
  - **이동 뒤 행동 메뉴:** `menu_position`에 연다.
  - **빈 칸을 눌렀을 때(IDLE):** 그 칸 옆에 지형 창(이름, 이동, 받는 피해, 공격 보정은 기존 형식)을 띄운다. 결정, 취소, 다른 곳 클릭으로 닫는다. 마우스를 올리는 것만으로는 지형을 보이지 않는다.
  - export.py가 밝기 0.7을 곱한 어두운 맵 두 장과 ui.png `blocked` 칸을 만든다.
- [ ] **Step 4: 테스트 통과, headless 장면 실행.** 임시 창 실행으로 다음을 스크린샷으로 확인한다: 아군 고르기, 다른 아군으로 바꾸기, 적 클릭 메시지, 공격 범위, 지형 창, 행동 메뉴.
- [ ] **Step 5: 커밋** `feat: 고른 부대 가운데로, 범위 밖 어둡게, 막힌 칸 표시, 부대 옆 메뉴와 지형 창`

### Task 14: 알림 창과 연출, 격려 버그

**Files:**
- Modify: `game/view/fx.gd`, `game/view/battle_view.gd`, `game/view/hud.gd`
- Test: `game/tests/test_fx_logic.gd`

**Interfaces:**
- Produces:
  - `Fx.notice(line: String, frames: int) -> Signal`: 맵 창 가운데에 9조각 창을 띄우고, frames가 지나거나 결정·클릭이 들어오면 닫는다. 떠 있는 동안 들어온 입력은 소비한다.
  - `Fx.notice_lines(event: Dictionary) -> Array[String]`: 사건 하나에 띄울 문장들을 돌려준다(순수 함수, 테스트용).

- [ ] **Step 1: 실패하는 테스트** (`notice_lines`)
  - `down`이면 `["(이름)이(가) 퇴각하였습니다"]`이다. 받침이 있으면 "이", 없으면 "가"를 쓴다. 예: 「백제 보병이」, 「고구려 기마 궁수가」.
  - `ambush`이면 `["매복이다!"]`이다(같은 턴에 나온 매복은 한 번만 띄운다).
  - `buff`이면 대상마다 `"(이름)의 사기가 올라갑니다"`이다.
  - `flag`이면 첫 줄이 `"깃발이 꺾였다!"`이고, 이어서 그 편 살아 있는 부대마다 `"(이름)의 사기가 꺾였다"`이다.
  - `attack`의 `phalanx`가 0보다 크면 `"방진! 피해 (n)% 감소"`가 들어 있다.
- [ ] **Step 2: 실행해서 실패 확인**
- [ ] **Step 3: 구현**
  - **차례 시작:** 플레이어 차례와 적 차례가 시작될 때 「아군 차례 (n)턴」, 「적군 차례 (n)턴」을 60프레임 띄운다. 전투 첫 차례도 띄운다.
  - **퇴각:** 쓰러짐 깜빡임 뒤에 `notice`를 띄운다.
  - **매복:** 나타난 부대들 쪽으로 화면을 옮기고, 깜빡여 나타나게 한 뒤 `notice`를 띄운다.
  - **격려:** 대상마다 화면을 옮겨 깜빡이고, 사기 막대가 오르는 것을 보인 뒤 `notice`를 띄운다.
  - **방진:** 피해 숫자 옆에 「방진」 글자를 함께 올리고, 공격 결과 줄에 비율을 띄운다.
  - **깃발 붕괴:** 어둡게 하기를 없앤다. 「깃발이 꺾였다!」를 띄운 뒤 그 편 부대마다 화면을 옮겨 깜빡이고, 사기 막대가 줄어드는 것을 보인 뒤 문장을 띄운다. 도중에 전투가 끝나도 결과 화면으로 간다.
  - **격려 때 궁병이 사라지는 버그:** 먼저 원인을 찾는다(superpowers:systematic-debugging). 깜빡임이 끝난 뒤 보이기 상태가 되돌아오지 않는지, `_sync`나 `refresh`와 겹치는지 확인한다. 그 상황을 재현하는 테스트를 쓴 뒤 고친다.
- [ ] **Step 4: 테스트 통과, headless 장면 실행.** 임시 창 실행으로 차례 시작, 퇴각, 매복, 격려, 방진, 깃발 붕괴 문장을 스크린샷으로 확인한다.
- [ ] **Step 5: 커밋** `feat: 차례·퇴각·매복·격려·방진·깃발 알림, 격려 깜빡임 버그 수정`

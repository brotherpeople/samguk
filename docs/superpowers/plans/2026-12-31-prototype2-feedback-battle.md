# 시제품 2 고치기 B: 전투 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 치양 전투에 데이터로 쓰는 승리·패배 조건과 사건, 전투 대화, 경험치·레벨·금, 승패 연출, 붉은 깃발 갈림, 사용자 의견 18가지의 화면 고침을 넣는다.

**Architecture:**
- **규칙(`game/rules/`):** 조건 나무 평가 `Conditions`(순수 함수), 사건·경험치·레벨은 `BattleState` 안이다. 화면 없이 시험한다. 화면은 `BattleState.log` 사건을 읽어 보이기만 한다.
- **화면(`game/view/`):** `Fx`가 log 사건과 전투 대화를 재생한다. 대화창은 묶음 A의 `DialogBox`에 기준 창을 주어 맵 창 위에 띄운다. `battle_view`는 시작 순서, 턴 종료 확인, 목록 클릭, 승패 연출을 맡는다.
- **데이터:** 조건, 사건, 대사, 생각, 장수 id는 `game/data/maps/chiyang.json`에 둔다. 장수 레벨과 깃발 기록은 `GameState`에 남는다.
- **그림(`tools/art/export.py`):** 화려한 테두리 `frame_rich`를 `ui.png`에 그리고, 쓰지 않게 된 커서·막힌 칸 그림을 지운다.

**Tech Stack:** Godot 4.8 GDScript, Python 3.12 + Pillow

**Spec:** `docs/superpowers/specs/2026-12-31-prototype2-feedback-battle-design.md`. 대화창 틀은 `docs/superpowers/specs/2026-12-30-prototype2-feedback-story-design.md` 6절이다.

## Global Constraints

- **팔레트:** 16색 MIX(`tools/art/palette.py`의 `MIX`)와, 그 색에 밝기(1.0, 0.7, 0.4, 0.0)를 곱한 색만 화면에 쓴다. 코드의 색은 `Hud`의 상수 이름으로 적는다(K, B, BROWN=b, S=s, W=w, N, BLUE=n, C=c, RED=r, DARK_RED=R, Y=y, GREY=H, LIGHT_GREEN=l). h(bbaa99)는 `Hud`에 상수가 없으니 쓸 때 `const H_LIGHT := Color("bbaa99")`로 더한다.
- **화면:** 640×400, 정수 배율, Nearest, 픽셀 스냅. 반투명, 그라데이션, 이징, 확대·축소, 입자 효과를 쓰지 않는다. 깜빡임은 색이나 보이기를 번갈아 바꾸는 방식으로만 한다.
- **글자:** HBIOS-SYS 16px, 안티앨리어싱 끔. 한글 한 자 16px, ASCII 한 자 8px 폭.
- **좌표:** 맵 창은 `MapView.ORIGIN` (8, 40)에서 448×352(14×11칸, 칸 32px)다. 오른쪽 칸은 `Hud.PANEL` (464, 4, 172, 392)다. 전투 대화의 기준 창은 `Rect2(8, 40, 448, 352)`다.
- **조작:** 마우스만으로 끝까지 할 수 있어야 한다. 왼쪽 클릭은 고르기와 넘기기, 오른쪽 클릭은 닫기다.
- **화면 글은 설계 문서의 글자 그대로 쓴다:** 「턴을 종료합니다. 괜찮습니까?」, 「예」, 「아니오」, 「승리하였습니다!」, 「금 200G를 얻었습니다」, 「(이름)의 레벨이 올랐습니다」, 「(이름)이(가) 퇴각하였습니다」, 「승리 조건이 바뀌었습니다」, 「이로써 근초고왕의 여정은 막이 내렸다」, 「치고 빠지기!」, 「(이름)의 병력과 사기가 회복됐습니다!」(한쪽만이면 「…의 병력이 회복됐습니다!」, 「…의 사기가 회복됐습니다!」), 탭 「부대」「아군」「적군」, 「퇴각」, 「경험」.
- **확정 대사:** `docs/story/chapter3-dialogue.md`의 확정 줄(162줄)은 한 글자도 바꾸지 않는다. 깃발 갈림은 원래 줄 옆에 `9-1b` 같은 대체 줄을 [제안]으로 더한다. 전투 안 대사는 새 절 「8. 전투 안 대사 [제안]」에 `전-N`으로 적는다.
- **결과를 대신 정하는 장치 금지(기획 기록 47):** 확인 창, 병력 1 보호, 「이 부대를 치면 이깁니다」 같은 안내를 만들지 않는다. 생각·팁은 그 부대가 아는 것이나 마음만 말한다.
- **베끼지 않기:** 영걸전의 그림, 대사, UI 그림, 덩굴무늬를 본뜨지 않는다. 테두리는 한국 전통 문양(뇌문, 구름무늬)으로 새로 그린다.
- **옛 저장:** 이번 일 전의 `GameState` 저장과 전투 저장이 그대로 불러져야 한다. 새 키는 모두 선택 키다. 부대 id는 바꾸지 않는다.
- **테스트:** 진짜 `user://save_*.json`, `settings.json`과 `%APPDATA%/Godot/app_userdata/samguk`의 어떤 파일도 건드리지 않는다(`run_tests.gd`가 `user://test_tmp/`로 돌린다). Windows에서 파이썬으로 저장소 파일을 쓸 때는 `newline=''`로 쓴다. 한글을 출력할 때는 `PYTHONIOENCODING=utf-8`을 둔다.
- **명령**
  - GDScript 테스트: `<godot> --headless --path game -s res://tests/run_tests.gd`(지금 306개 통과). 새 클래스나 PNG를 넣은 뒤에는 먼저 `<godot> --headless --path game --import`를 돌린다. `<godot>` = `/c/Users/Hyungmin/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`
  - 그림: `python tools/art/export.py` 다음 `python -m pytest tools -q`(지금 46개 통과)
- **커밋:** 작업마다 커밋한다. 메시지 끝에 `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` 줄을 단다. `.superpowers/`는 커밋하지 않는다.

## Review Focus

1. **공격 뒤 반격으로 퇴각한 장수의 레벨업:** 경험치는 받아 레벨이 오르지만 병력 +20으로 되살아나지 않는다(병력 0, `alive()` 거짓). → Task 5 `test_dead_unit_levels_without_troops`
2. **이동으로 도착 조건을 채운 순간:** 행동 메뉴가 열리지 않고 바로 승리 연출로 간다. → Task 9 `test_reach_win_skips_the_menu`
3. **턴 종료 확인 창이 떠 있는 동안 다시 누르기:** 「턴 종료」 단추나 키를 또 눌러도 창은 하나이고, 「예」 뒤 적군 차례는 한 번만 돈다. → Task 11 `test_end_turn_twice_opens_one_window`
4. **전투 중 저장을 불러올 때의 장수 레벨:** 전투 저장의 레벨·병력을 그대로 쓰고, GameState의 레벨을 한 번 더 얹지 않는다. → Task 6 `test_restored_battle_ignores_officer_levels`
5. **승리 연출 중 빠른 연타:** 알림을 아무리 빨리 넘겨도 금은 한 번만 늘고 장면 이동도 한 번이다. → Task 9 `test_gold_given_once`

---

### Task 1: 먼저 할 것(설계 0절): 기다림 도우미, 칸 지정 버그, 걷는 동안의 말

**Files:**
- Modify: `game/tests/t.gd`, `game/rules/talk_slots.gd:18-23`
- Modify tests: `game/tests/test_talk_slots.gd`, `test_scene_talk.gd`, `test_shop_view.gd`, `test_hover.gd`, `test_scene_view.gd`

**Interfaces:**
- Produces: `t.gd`의 `func until(cond: Callable, frames := 600, msg := "") -> bool`(코루틴. 한 물리 프레임씩 기다리며 `cond`가 참이면 참. `frames`를 넘기면 `failures`에 `"waited %d frames: %s"`를 남기고 거짓). 프레임은 `Engine.get_main_loop().physics_frame`으로 기다린다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_talk_slots.gd`
```gdscript
func test_override_is_for_that_line_only():
	var s := TalkSlots.new()
	eq(s.slot_for("a", HIGH, H, "top", false), TalkSlots.TOP)
	eq(s.slot_for("a", HIGH, H, "", false), TalkSlots.BOTTOM, "a's next line follows the position rule")
	eq(s.slot_for("b", HIGH, H, "", false), TalkSlots.TOP, "b is not pulled by a's one-line override")
```
- [ ] **Step 2: 실패하는지 본다.** 전체 GDScript 시험 → `test_override_is_for_that_line_only` 실패(둘째 줄이 TOP)
- [ ] **Step 3: 고친다.** `slot_for`에서 `override != ""`이면 기억하지 않고 바로 그 칸을 돌려준다. `picture`, 목소리(-1) 규칙은 그대로다.
- [ ] **Step 4: `until`을 넣고 프레임 기다림을 바꾼다.** 네 시험 파일에서 몸이 `await ...physics_frame`뿐인 `while` 기다림(약 15곳)을 `await until(func(): return <조건>, 600, "<무엇을 기다림>")`으로 바꾼다. 몸에 다른 일(`dialog.next()`, 픽셀 찾기의 `at` 늘리기 등)이 있는 반복은 그대로 둔다.
- [ ] **Step 5: 임시로 확인한다(커밋하지 않음).** 바꾼 한 곳의 조건을 `false`로 두고 돌린다 → 그 시험만 `waited 600 frames` 실패를 내고, 실행이 다음 시험으로 넘어가 끝 줄(`N tests, 1 failed`)이 나온다. 되돌린다.
- [ ] **Step 6: 걷는 동안의 말 시험을 더한다.** `test_scene_talk.gd`
  - `test_say_while_another_walks`: `test_talk` 장면에서 `v.run_script([{"cmd": "walk", "who": "elder", "to": [4, 4], "wait": false}, {"cmd": "say", "who": "villager", "text": "걷는 동안 말한다."}])`
    - `await until(func(): return v.dialog.waiting())` 뒤 `ok(v.actor("elder").walking(), "말이 먼저 시작된다")`
    - 말하는 칸의 `tail_x == v._tail_x(v.actor("villager"))`, `v.actor("villager").speaking`, `not v.actor("elder").speaking`
    - `await until(func(): return not v.actor("elder").walking())` 뒤 `eq(v.actor("elder").cell, Vector2i(4, 4))`
- [ ] **Step 7: 전체 GDScript 시험을 돌린다.** 307개 이상, 실패 0
- [ ] **Step 8: 커밋한다.** `test: 시험 기다림 도우미, 한 줄 칸 지정이 기억되던 버그`

### Task 2: 승리·패배 조건(설계 4.1, 4.2)

**Files:**
- Create: `game/rules/conditions.gd`, `game/tests/test_conditions.gd`, `game/tests/test_battle_data.gd`
- Modify: `game/rules/battle_state.gd`, `game/rules/rules_data.gd`(`INT_KEYS`에서 `max_turns`를 뺌), `game/data/rules.json`(`misc.max_turns`를 뺌), `game/data/maps/chiyang.json`, `game/view/hud.gd`(`show_top`, `_draw_top_bar`), `game/view/battle_view.gd`(`_show_top`)
- Modify tests: `test_battle_state.gd`, `test_rules_data.gd`(`max_turns` 단언을 뺌), `test_ai.gd:137,143`, `test_hud_logic.gd`

**Interfaces:**
- Produces:
  - `class_name Conditions`(RefCounted, 정적 함수만)
    - `const LEAVES: Array[String] = ["defeat", "defeat_all", "reach", "survive", "turn_over", "turn", "count"]`
    - `static func met(cond: Dictionary, s: BattleState) -> bool`: `{}`는 늘 거짓
    - `static func deciding(cond: Dictionary, s: BattleState) -> Array[Dictionary]`: 참인 잎들
    - `static func leaves(cond: Dictionary) -> Array[Dictionary]`: 나무의 모든 잎
    - `static func turn_limit(cond: Dictionary) -> int`: `turn_over`·`survive`의 가장 작은 `turn`, 없으면 0
  - `BattleState`: `var win: Dictionary`, `var lose: Dictionary`, `var victory_text: String`, `var defeat_text: String`, `var fired: Array[String]`, `var events: Array`, `var ended_turn := 0`(적군 차례가 끝난 마지막 턴)
    - `const DEFAULT_WIN := {"type": "defeat_all"}`, `const DEFAULT_LOSE := {}`: 지도 JSON에 `win`·`lose`가 없을 때(시험의 작은 지도)다. 지금 `_check_result`가 대장 없는 작은 지도에서 하는 것과 같다(적이 다 사라지면 승리, 패배 없음). **[계획의 판단]** 설계에 없는 기본값이다.
  - `Hud.turn_text(turn: int, max_turns: int) -> String`(정적): `"제 %d / %d 턴"`, `max_turns == 0`이면 `"제 %d 턴"`
- 잎의 뜻은 설계 4.1 표 그대로다. 정해 둘 것:
  - `defeat_all`·`count`의 「맵 위 살아 있는 부대」는 `alive() and not hidden`이다. `defeat_all`의 `side` 기본은 1이다.
  - `reach`: `units`의 모든 부대가 살아 있고 `cells` 중 한 칸에 있다.
  - `survive`·`turn_over`: `s.ended_turn >= turn`.
  - `turn`: `(s.turn, s.phase) >= (turn, phase)`(사건은 한 번만 일어나므로 「시작됐다」를 이후로 읽는다). `phase` 기본 0.
  - `count`: `at_least`가 있으면 `>=`, `at_most`가 있으면 `<=`.
- `end_phase`: phase 1을 끝낼 때 `ended_turn = turn`으로 두고 `_check_result()`를 본 뒤, 결과가 나지 않았을 때만 `turn += 1`이다. `misc.max_turns` 비교는 없앤다. `from_dict`는 `ended_turn = turn - 1`로 둔다.
- `_check_result`: (사건 자리는 Task 3) → `met(lose)`면 -1 → `met(win)`이면 1. `is_leader`는 읽지 않는다. `move`의 끝에서도 `_check_result()`를 부른다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_conditions.gd`. 작은 지도 `"gggggg\ngggggg\ngggggg"`에 `'{"units": []}'`로 연다. `mk(id, side, cell, troops := 100)` 도우미를 둔다.
  - `test_defeat_one_and_many`: `{"type": "defeat", "units": ["a"]}`는 a가 살아 있으면 거짓, `a.troops = 0`이면 참. `["a", "b"]`는 a만 쓰러지면 거짓, 둘 다면 참.
  - `test_defeat_all_skips_hidden`: 적 e1만 보이고 살아 있으면 거짓. e1이 쓰러지고 e2가 `hidden`이면 참. `{"type": "defeat_all", "side": 0}`은 아군이 살아 있으면 거짓.
  - `test_reach_needs_everyone_alive`: `{"type": "reach", "units": ["a", "b"], "cells": [[3, 1], [4, 1]]}`. a (3,1), b (0,0)이면 거짓. b가 (4,1)이면 참. 그 뒤 `b.troops = 0`이면 거짓.
  - `test_survive_and_turn_over_at_the_end_of_the_enemy_phase`: `s.turn = 3`. `{"type": "survive", "turn": 3}`은 phase 0과 phase 1 동안 거짓이다. `s.win`에 그것을 두고 `end_phase()` 두 번이면 `result == 1`, `turn == 3`이다. 같은 순간 `lose`의 `turn_over` 3이면 `result == -1`, `turn == 3`이다.
  - `test_turn_and_count`: `{"type": "turn", "turn": 2, "phase": 1}`은 (1,0), (2,0)에서 거짓, (2,1), (3,0)에서 참. 보이는 적 둘이면 `{"type": "count", "side": 1, "at_least": 2}` 참, 하나가 `hidden`이면 거짓. `at_most: 1`은 그때 참.
  - `test_any_all_nested`: `{"all": [{"any": [거짓 잎, 참 잎]}, 참 잎]}` 참. 마지막을 거짓 잎으로 바꾸면 거짓. `met({}, s)` 거짓.
  - `test_turn_limit`: 치양 `lose` → 20. `{"all": [{"type": "survive", "turn": 5}, {"any": [{"type": "turn_over", "turn": 8}]}]}` → 5. `defeat`만 → 0.
  - `test_deciding_lists_true_leaves`: `{"any": [{"type": "defeat", "units": ["a"]}, {"type": "turn_over", "turn": 2, "talk": [...]}]}`에서 2턴 적군 차례가 끝나면 `deciding`이 `turn_over` 잎 하나(`talk` 포함)를 돌려준다.
  - `test_defeat_beats_victory`: `win`, `lose` 둘 다 `{"type": "turn", "turn": 1}`이면 `end_phase()` 뒤 `result == -1`이다.
- [ ] **Step 2: 실패하는지 본다.** `Conditions`가 없다는 오류로 실패한다.
- [ ] **Step 3: `Conditions`와 `BattleState`를 구현한다.** `load_battle`이 `win`, `lose`, `victory`, `defeat`, `events`(없으면 `[]`)를 읽는다. `chiyang.json`에 설계 4.1의 `win`·`lose`를 넣는다(`talk`와 `reward_gold`는 Task 9).
- [ ] **Step 4: 지금 시험을 새 조건에 맞춘다.**
  - `test_battle_state.gd`에 `func use_chiyang(king: Unit, boss: Unit) -> void`를 둔다. 두 부대의 id를 `geunchogo`, `goguryeo_leader`로 하고(null이면 건너뜀), `s.win`·`s.lose`를 `chiyang.json`에서 가져온다.
  - `test_victory_and_turn_limit`, `test_counter_kills_attacker_triggers_defeat`는 `use_chiyang`을 부르고 단언은 그대로 둔다. `test_victory_when_visible_enemies_gone`은 `DEFAULT_WIN`으로 그대로 통과해야 한다.
  - `test_reach_checked_on_move`를 더한다. `s.win = {"type": "reach", "units": [a.id], "cells": [[5, 0]]}`이면 `s.move(a, Vector2i(5, 0))` 뒤 `result == 1`이다.
  - `test_ai.gd`의 `R.misc.max_turns`를 `Conditions.turn_limit(s.lose)`로 바꾼다.
  - `test_hud_logic.gd`: `test_turn_text`. `Hud.turn_text(3, 20) == "제 3 / 20 턴"`, `Hud.turn_text(3, 0) == "제 3 턴"`이다.
- [ ] **Step 5: 상단 턴을 조건에서 읽는다.** `battle_view._show_top`의 최대 턴은 `turn_limit(lose)`다. 0이면 `turn_limit(win)`이다. `_draw_top_bar`는 `turn_text`를 쓴다.
- [ ] **Step 6: 지도 검증 시험을 만든다.** `test_battle_data.gd`
  - `test_battle_map_conditions`: `chiyang.json`의 `win`, `lose`, 모든 사건의 `when`·`win`·`lose`의 잎이 `LEAVES` 안이다. `units`의 id는 지도 부대 id다. `cells`는 `chiyang.txt` 크기 안이다. 한 나무 묶음(지도 맨 위, 사건 하나)에 `survive`와 `turn_over`가 다 있으면 `survive`의 N이 작다.
- [ ] **Step 7: import 후 전체 GDScript 시험을 돌린다.** 실패 0. `test_full_battle_autoplay`의 결과 줄이 나온다.
- [ ] **Step 8: 커밋한다.** `feat: 승리·패배 조건을 지도 데이터로`

### Task 3: 사건과 도착 칸 표시(설계 4.3, 4.4)

**Files:**
- Modify: `game/rules/battle_state.gd`(`_check_events`), `game/view/map_view.gd`, `game/view/battle_view.gd`(`_sync`), `game/data/maps/chiyang.json`(`"events": []`)
- Modify tests: `test_conditions.gd`, `test_battle_data.gd`, `test_battle_flow.gd`

**Interfaces:**
- Consumes: `Conditions.met`, `Conditions.leaves`(Task 2)
- Produces:
  - log `{"type": "event", "id": String, "talk": Array, "changed": bool}`. `changed`는 사건에 `win`·`lose`·`victory`·`defeat` 가운데 하나라도 있었는가다.
  - `MapView.goals: Array[Vector2i]`, `MapView.set_goals(cells: Array[Vector2i]) -> void`: `marks` 층에 칸마다 2px 실선(Y) 테두리를 그린다.
  - `battle_view._sync`가 `map_view.set_goals(...)`로 지금 `win`의 `reach` 잎 칸들을 준다.
- `_check_result`의 맨 앞에서 `_check_events()`: `fired`에 없는 사건 가운데 `when`이 참인 것을 지도 순서대로 일으킨다. 있는 키만 바꾸고(`victory`→`victory_text`, `defeat`→`defeat_text`), id를 `fired`에 넣고, log를 남긴다. `end_phase`는 지금처럼 `_reveal_ambush` 뒤에 `_check_result`를 부르므로 `count` 방아쇠는 매복 등장 뒤에 본다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_conditions.gd`. 시험 안 JSON에 설계 4.3의 `ambush_flee` 사건(대사 세 줄 그대로)을 넣는다. 부대는 근초고왕(`geunchogo`), 근구수(`geungusu`), 막고해(`makgohae`)와 보이는 적 11, 1턴에 나타나는 숨은 적 1이다. 맨 위 `win`은 `defeat_all`, `lose`는 `defeat` geunchogo다. 지도는 8×4다.
  - `test_event_fires_once_and_changes_the_conditions`: 처음 `fired == []`. `end_phase()`(적군 차례, 매복 등장) 뒤 `fired == ["ambush_flee"]`이다. log에 `event` 사건이 하나, `talk.size() == 3`, `changed == true`다. `victory_text == "근초고왕이 성채에 이른다"`, `defeat_text == "근초고왕이 물러나거나 8턴이 지난다"`, `win.type == "reach"`, `turn_limit(lose) == 8`. 차례를 몇 번 더 넘겨도 `event` 사건은 하나다.
  - `test_event_reach_wins`: 사건 뒤 근초고왕을 (3,2)로 옮기면 `result == 1`이다.
  - `test_event_turn_over_8_loses`: 사건 뒤 8턴 적군 차례가 끝나면 `result == -1`, `turn == 8`이다.
  - `test_event_comes_before_the_result`: `when`이 `{"type": "defeat", "units": ["boss"]}`이고 `win`을 `reach`로 바꾸는 사건이다. 맨 위 `win`도 `defeat` boss다. boss를 쓰러뜨리면 사건이 먼저 일어나 `result == 0`이다.
  - `test_event_without_changes_only_talks`: `talk`만 있는 사건은 `changed == false`이고 `win`이 그대로다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
- [ ] **Step 4: 화면과 데이터 시험을 더한다.**
  - `test_battle_flow.gd`: `test_goal_cells_are_marked`. 치양은 `v.map_view.goals == []`다. `v.battle.win = {"type": "reach", "units": ["geunchogo"], "cells": [[3, 2], [4, 2]]}` 뒤 `v._sync()`면 `goals == [Vector2i(3, 2), Vector2i(4, 2)]`다.
  - `test_battle_data.gd`: `test_battle_map_conditions`에 사건 id가 겹치지 않는다는 단언을 더한다.
- [ ] **Step 5: 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 6: 커밋한다.** `feat: 전투 중 승리 조건을 바꾸는 사건과 도착 칸 표시`

### Task 4: 전투 저장의 새 키와 옛 전투 저장(설계 6.4 전투 저장)

**Files:**
- Modify: `game/rules/unit.gd`, `game/rules/battle_state.gd`(`load_battle`, `to_dict`, `valid_dict`, `from_dict`), `game/data/maps/chiyang.json`(부대에 `"officer"`), `game/view/battle_view.gd`(`_load_battle`)
- Modify tests: `test_battle_save.gd`, `test_battle_data.gd`, `test_battle_flow.gd`

**Interfaces:**
- Produces:
  - `Unit.officer := ""`(GameState의 장수 id, 이름 없는 부대와 적은 ""), `Unit.exp := 0`
  - `BattleState.from_dict(d: Dictionary, map_txt: String, rules_data: RulesData, battle_json: String) -> BattleState`: 넷째 인자가 새로 필수다. 없는 키를 지도 JSON에서 채운다. 부대의 `officer`는 같은 id의 항목에서, `win`·`lose`·`victory`·`defeat`는 맨 위에서 채운다. `fired`는 `[]`, `exp`는 0이다. `events`는 늘 지도 JSON에서 읽는다(저장하지 않음).
  - 저장 키: 맨 위 `"win"`, `"lose"`(Dictionary), `"victory"`, `"defeat"`(String), `"fired"`(문자열 배열). 부대 `"officer"`(String), `"exp"`(숫자).
  - `const _OPTIONAL := {...}`: 위 키들과 타입. `valid_dict`는 있으면 타입을 보고, 없으면 통과시킨다. `_TEXT_FIELDS`·`_INT_FIELDS`에는 넣지 않는다(넣으면 필수가 된다).
- 장수 id: `geunchogo`→`geunchogo`, `geungusu`→`geungusu`, `makgohae`→`makgohae`, `baekje_scholar`→`goheung`.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_battle_save.gd`
  - `test_battle_round_trip`을 늘린다. `s.fired = ["x"]`, `s.win = {"type": "defeat_all"}`, `s.units[0].exp = 40`을 넣고 돌려 읽으면 `to_dict()`가 같다. 이 시험의 「Unit의 모든 스크립트 변수」 비교가 `officer`, `exp`를 잡는다.
  - `test_old_battle_save_loads`: `to_dict()`에서 맨 위 `win`, `lose`, `victory`, `defeat`, `fired`와 부대마다 `officer`, `exp`를 지운다.
    - `ok(BattleState.valid_dict(d))`, `from_dict(d, txt, R, json)`이 null이 아니다.
    - `win`이 치양의 것이다. `victory_text == "고구려 왕 고국원왕을 물리치거나 적을 모두 무찌른다"`, `fired == []`
    - `units[0].officer == "geunchogo"`, `units[0].exp == 0`, `units[6].officer == "goheung"`, `units[3].officer == ""`
  - `test_bad_optional_keys_rejected`: `units[0].exp = "a"`, `fired = "x"`, `win = []`, `units[0].officer = 3`은 각각 `valid_dict`가 거짓이다.
  - `test_battle_flow.gd`: `test_read_slot_takes_an_old_battle`. 위처럼 지운 전투 저장을 `g.save(2, {"map": "chiyang", "win": "chiyang_after", "state": d})`로 쓰면 `g.read_slot(2)`가 참이고, 전투 화면이 그것을 불러온다(`v.battle.turn`이 같다).
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.** `load_battle`이 `entry.get("officer", "")`를 읽는다. `battle_view._load_battle`은 `from_dict`에 `battle_json`을 넘긴다.
- [ ] **Step 4: 지도 검증을 더한다.** `test_battle_data.gd`의 `test_battle_map_units`: `officer`가 있는 부대는 아군이다. 값은 `items.json`의 `start.officers` 안에 있고 겹치지 않으며, 위 네 짝 그대로다.
- [ ] **Step 5: 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 6: 커밋한다.** `feat: 전투 저장에 조건·장수·경험치, 옛 전투 저장 받기`

### Task 5: 경험치와 레벨 규칙(설계 6.1~6.3)

**Files:**
- Modify: `game/data/rules.json`(새 묶음 `growth`), `game/rules/rules_data.gd`, `game/rules/battle_state.gd`, `game/view/fx.gd`(`notice_lines`)
- Modify tests: `test_battle_state.gd`, `test_conditions.gd`, `test_rules_data.gd`, `test_fx_logic.gd`

**Interfaces:**
- Consumes: `Unit.officer`, `Unit.exp`(Task 4), `Conditions.deciding`(Task 2)
- Produces:
  - `rules.json`: `"growth": {"exp_attack": 10, "exp_down": 30, "exp_buff": 10, "exp_goal": 50, "exp_level": 100, "troops_per_level": 20}`. `RulesData`에 `var growth: Dictionary`, 여섯 키를 `INT_KEYS`에 더한다.
  - `BattleState.load_battle(map_txt, battle_json, rules_data, seed_value, officers := {}) -> BattleState`: `officers`는 장수 id → `{"level": int, "exp": int}`. 받은 장수 부대는 그 레벨·경험치를 쓰고, `max_troops = troops = 지도 troops + (받은 레벨 − 지도 level) × troops_per_level`이다. 인자가 없으면 지금과 같다.
  - `BattleState.goal_bonus() -> Array[Unit]`: `deciding(win)`에 `reach`나 `survive`가 있으면 `officer`가 있는 아군 부대마다(퇴각한 부대 포함) `exp_goal`을 준다. 레벨이 오른 부대를 돌려준다. 두 번째 부르면 아무것도 하지 않고 `[]`다.
  - `BattleState.officer_records() -> Dictionary`: 장수 id → `{"level", "exp"}`(퇴각한 부대 포함)
  - log `{"type": "level", "unit": Unit}`
  - `Fx.notice_lines`의 `"level"` → `["%s의 레벨이 올랐습니다" % unit.name]`
- 경험치 받는 때: 아군이고 `officer != ""`인 부대만이다.
  - `attack`: 공격자가 공격 한 번에 `exp_attack`, 그 공격으로 대상이 퇴각하면 그 대신 `exp_down`이다. 반격으로는 받지 않는다.
  - `scholar_buff`: 격려 한 번에 `exp_buff`(대상이 없어도)
  - 더하는 자리는 그 행동의 다른 log 사건 뒤, `_check_result()` 앞이다.
- 레벨업(`exp >= exp_level`마다 되풀이): `level += 1`, `exp -= exp_level`, `max_troops += troops_per_level`. 살아 있으면 `troops = mini(troops + troops_per_level, max_troops)`, 퇴각했으면 병력은 그대로 0이다. 오를 때마다 `level` 사건을 남긴다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_battle_state.gd`(`mk`로 만든 부대에 `officer`를 직접 단다)
  - `test_exp_for_attack_down_and_buff`: 장수 공격자가 병력 많은 적을 치면 `exp == 10`이다. 병력 1인 적을 쓰러뜨리면 `+30`(합 40)이다. 장수 박사의 격려는 10이다. 이름 없는 아군(`officer == ""`)과 `officer`를 단 적은 0이다.
  - `test_level_up_carries_over`: `exp = 95`에서 공격하면 `exp == 5`, `level`이 1 오르고, `max_troops == 520`, `troops == mini(전 병력 − 반격 + 20, 520)`다. log의 `level` 사건이 그 공격의 `attack` 사건보다 뒤다. `exp = 190`에서 퇴각시키면 레벨이 2 오르고 `exp == 20`이다.
  - `test_dead_unit_levels_without_troops`: `exp = 95`인 병력 1 장수가 범 부대를 쳐서 반격으로 퇴각한다. `level`은 오르고 `exp == 5`, `troops == 0`, `not alive()`이다.
  - `test_goal_bonus_only_for_reach_and_survive`: `defeat`로 이긴 뒤 `goal_bonus() == []`이고 경험치가 그대로다. `survive`로 이긴 뒤에는 장수마다 +50이다(퇴각한 장수 포함, 이름 없는 부대 0). 다시 부르면 바뀌지 않는다.
  - `test_officer_levels_apply_on_load`: 치양을 `{"geunchogo": {"level": 10, "exp": 40}}`로 열면 근초고왕은 `level 10`, `exp 40`, `max_troops 640`, `troops 640`이다. 근구수는 지도 그대로다. 인자 없이 열면 근초고왕은 `level 8`, `troops 600`, `exp 0`이다.
  - `test_officer_records`: 치양의 `officer_records()` 키가 `["geunchogo", "geungusu", "makgohae", "goheung"]`이다.
  - `test_conditions.gd`의 `test_event_reach_wins`에 더한다. 막고해를 먼저 퇴각시키고 승리한 뒤 `goal_bonus()`면 세 장수의 `exp`가 모두 50이다.
  - `test_rules_data.gd`: `test_growth`. 여섯 값과, 모두 `TYPE_INT`다.
  - `test_fx_logic.gd`: `level` 사건의 알림 글이 `["근초고왕의 레벨이 올랐습니다"]`다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.** `_gain_exp(u: Unit, amount: int) -> void` 하나에서 레벨업까지 한다.
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 5: 커밋한다.** `feat: 장수 경험치와 전투 중 레벨업`

### Task 6: 장수 레벨의 저장과 이어짐(설계 6.4 GameState)

**Files:**
- Modify: `game/rules/game_state.gd`, `game/data/items.json`(`start.levels`), `game/view/battle_view.gd`(`_load_battle`)
- Modify tests: `test_game_state.gd`, `test_battle_flow.gd`

**Interfaces:**
- Consumes: `BattleState.load_battle(..., officers)`(Task 5)
- Produces:
  - `GameState.levels: Dictionary`(장수 id → int), `GameState.exp: Dictionary`(장수 id → int). `to_dict`에 `"levels"`, `"exp"`로 넣는다. `KEYS`에는 넣지 않는다.
  - `GameState.officer_records() -> Dictionary`: `levels`의 id마다 `{"level": levels[id], "exp": exp.get(id, 0)}`
  - `GameState.take_officers(records: Dictionary) -> void`: `BattleState.officer_records()`의 값을 적는다.
  - `GameState.set_flag(flag: String, on: bool) -> void`: 넣거나 뺀다. 겹쳐 넣지 않는다.
- `items.json` `start.levels`: `{"geunchogo": 8, "geungusu": 6, "makgohae": 6, "goheung": 5}`. `new_game`이 복사하고 `exp`는 장수마다 0이다.
- `from_dict`: 키가 없으면 `res://data/items.json`의 `start.levels`와 0으로 채운다. 있으면 `_valid`가 본다. 둘 다 Dictionary, 값은 숫자, 레벨 ≥ 1, 경험치 0~99다. 아니면 null이다.
- `battle_view._load_battle`: 새 전투만 `Game.state.officer_records()`를 넘긴다. 저장에서 이어 하는 전투는 저장의 값 그대로다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_game_state.gd`
  - `test_new_game_copies_start_levels`: `levels == {"geunchogo": 8, "geungusu": 6, "makgohae": 6, "goheung": 5}`, `exp == {"geunchogo": 0, "geungusu": 0, "makgohae": 0, "goheung": 0}`
  - `test_levels_round_trip`: 바꾼 레벨·경험치가 `to_dict` → JSON → `from_dict`에서 같다.
  - `test_old_save_gets_start_levels`: `levels`·`exp`가 없는 사전에서 `from_dict`가 null이 아니고 시작 레벨이다.
  - `test_bad_levels_rejected`: `levels.geunchogo`가 0, `"8"`, `exp.geunchogo`가 -1, 100, `levels`가 `[]`이면 각각 null이다.
  - `test_set_flag`: 두 번 넣어도 하나다. `false`면 빠진다.
  - `test_battle_flow.gd`
    - `test_battle_uses_the_officers_levels`: `Game.state.levels.geunchogo = 10`이면 새 전투의 근초고왕이 `level 10`, `max_troops 640`이다.
    - `test_restored_battle_ignores_officer_levels`: 근초고왕이 `level 8`, `troops 300`인 전투 저장을 `battle_dict`에 두고 `Game.state.levels.geunchogo = 10`이어도, 불러온 근초고왕은 `level 8`, `troops 300`, `max_troops 600`이다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0. `test_old_save_without_flags_loads`도 통과한다.
- [ ] **Step 5: 커밋한다.** `feat: 장수 레벨과 경험치를 저장에 남김`

### Task 7: 맵 위 대화창과 전투 시작 대사(설계 5.1, 5.2)

**Files:**
- Modify: `game/view/dialog_box.gd`, `game/view/fx.gd`, `game/view/battle_view.gd`, `game/data/maps/chiyang.json`(`start_talk`), `docs/story/chapter3-dialogue.md`(새 절 「8. 전투 안 대사 [제안]」, 줄 수 표 8행)
- Modify tests: `test_scene_talk.gd`, `test_battle_flow.gd`, `test_scene_chain.gd`, `test_battle_data.gd`, `test_fx_logic.gd`(`_stage`)

**Interfaces:**
- Consumes: `TalkSlots.slot_for`, `DialogBox.say/tell/clear/keeps`(묶음 A)
- Produces:
  - `DialogBox.window: Rect2`(기본 `FrameUi.WINDOW`): 바꾸면 위 칸 y = `window.position.y`, 아래 칸 y = `window.end.y − SIZE.y`, x = `window.position.x`. `_draw`의 검은 바탕도 이 창이다. `TOP_Y`·`BOTTOM_Y` 상수는 기본 창의 값으로 남긴다.
  - `Fx.setup(battle, map_view, cursor, hud, sprites, notice_holder, dialog: DialogBox = null)`
  - `signal talk_changed(on: bool)`
  - `Fx.talk(commands: Array) -> void`(코루틴): `keeps = true`로 한 줄씩 흘리고, 끝나면 `dialog.clear()`다. 대화마다 새 `TalkSlots`를 쓴다. 앞뒤로 `talk_changed`를 낸다.
    - `say`: 말하는 부대 = `who` id의 부대. 그 그림이 보이면(`sprites[u].visible`) 그 칸으로 `glide` → `speaker_y = cell_to_screen(c).y − 40 + 16`, `tail_x = cell_to_screen(c).x − 8 + 16`. 아니면 카메라를 움직이지 않고 `speaker_y = −1`, `tail_x = −1`이다. 칸 c는 그림 위치에서 구한다(`(sprite.position / CELL).round()`). 얼굴은 `c.face` 또는 `hud.faces[who]`, 이름은 `c.name` 또는 부대 이름이다. `box` 키는 `override`다.
    - `narrate`(`over: true`): `dialog.tell(text)`
  - `Fx.glide(c: Vector2i) -> void`(코루틴): `map_view.center_on(c)`까지 2프레임에 한 칸씩 옮기고 작은 지도를 맞춘다. 이미 가운데면 바로 끝난다.
  - `battle_view`: `State.TALK`를 더한다. `var dialog := DialogBox.new()`에 `window = Rect2(8, 40, 448, 352)`를 주고 `fx.setup`에 넘긴다. `talk_changed(true)`면 앞 상태를 남기고 `TALK`, `false`면 되돌린다. `_focus`의 가운데 옮기기는 `fx.glide`로 바꾼다(Task 11에서 뺀다).
- `_fade_in(conditions_first)`: 밝아진 뒤 `conditions_first`면 `await fx.talk(_info.get("start_talk", []))` → `start_conditions()` → 차례 알림이다. 이어 하기는 지금처럼 대사와 조건 창이 없다.
- `start_talk`(설계 5.2 표 그대로): 8-1 geungusu 「대왕, 고구려 진이 보입니다. 붉은 깃발은 저 뒤쪽, 왕의 곁에 있습니다.」, 8-2 makgohae 「보병은 어깨를 붙여 서라. 저들 기병은 치고 빠진다.」, 8-3 baekje_scholar 「저는 곁의 군사들을 북돋겠습니다. 붓은 잠시 허리에 차지요.」, 8-4 goguryeo_leader 「백제 태자가 왔다고? 한 번에 짓밟아 주마.」, 8-5 geunchogo 「치양의 백성은 내 백성이다. 모두 나아가라!」
- 문서 절: 표는 `| # | 말하는 사람 | 대사 | 쓰는 곳 |`다. 말하는 사람은 `근구수 (geungusu)`처럼 늘 id를 괄호에 쓴다. 번호는 `전-1`~`전-5`, 쓰는 곳은 `start_talk`다. 줄 수 표 8행은 「전투 안 대사 N [제안]」으로 고친다(N은 Task 9가 끝날 때 11).

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_scene_talk.gd`: `test_dialog_window_moves_the_boxes`. 새 `DialogBox`의 위·아래 칸 y가 8, 264다. `window = Rect2(8, 40, 448, 352)` 뒤에는 40, 296이다.
  - `test_battle_flow.gd`
    - `test_start_talk_then_conditions_then_turn`: 화면을 연다. `await until(dialog.waiting)` 때 `state == State.TALK`, `not cursor.active`, 말하는 칸의 `speaker == "근구수"`다. 다섯 줄을 넘기면 `hud.conditions`가 보인다. 그것을 닫으면 알림 `"아군 차례 1턴"`이 뜨고, 그 뒤 `state == State.IDLE`이다.
    - `test_restored_battle_skips_talk`: 저장에서 이어 하면 처음 몇십 프레임 동안 `dialog.waiting()`과 `hud.conditions`가 한 번도 없다.
    - `test_talk_camera_centres_the_speaker`: 8-4가 떠 있을 때 `map_view.scroll == map_view.center_on(Vector2i(20, 4))`이고 꼬리 `tail_x != -1`이다.
    - `test_voice_off_the_map_keeps_the_camera`: `fx.talk([{"cmd": "say", "who": "goguryeo_ambush_1", "text": "…"}])`(숨은 매복)는 scroll이 그대로, 칸이 `BOTTOM`, `tail_x == -1`이다. 얼굴은 `"goguryeo_soldier"`, 이름은 「고구려 매복 기병」이다. 지도에 없는 `who`와 `face`·`name`을 준 명령도 그 얼굴과 이름으로 아래 칸에 뜬다.
  - `test_scene_chain.gd`: `test_battle_lines_are_the_documented_ones`. 문서의 `전-` 줄들의 `[id, 대사]`가 `chiyang.json`의 순서와 같다. 순서는 `start_talk` → 부대 순서의 `retreat_line` → `lose` 잎들의 `talk`다(아직 없는 것은 비어 있음).
  - `test_battle_data.gd`: `test_battle_map_talk`. 모든 대화 목록(`start_talk`, 사건 `talk`, 잎의 `talk`)에 대해 다음을 본다.
    - 명령은 `say`나 `over: true`인 `narrate`뿐이다. `say`의 `who`는 부대 id이거나, 명령에 `face`와 `name`이 있다.
    - 대사는 `DialogLayout.pages(text).size() == 1`이고, 줄마다 `text_width <= MAX_WIDTH`다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.** `test_fx_logic.gd`의 `_stage`도 `DialogBox`를 만들어 넘긴다.
- [ ] **Step 4: 데이터와 문서를 넣는다.**
- [ ] **Step 5: 전체 GDScript 시험을 돌린다.** 실패 0. 묶음 A의 장면 대화 시험이 모두 그대로 통과한다.
- [ ] **Step 6: 스크린숏을 찍는다.** 8-4(위 칸 꼬리)와 8-5가 떠 있는 전투 화면을 스크래치에 저장하고 Read로 본다.
- [ ] **Step 7: 커밋한다.** `feat: 전투 대화창과 카메라, 전투 시작 대사`

### Task 8: 퇴각 대사와 사건 연출(설계 5.3, 4.3 화면)

**Files:**
- Modify: `game/view/fx.gd`(`down`, `event`), `game/view/battle_view.gd`(`_ready`), `game/data/maps/chiyang.json`(`retreat_line` 다섯), `docs/story/chapter3-dialogue.md`(`전-6`~`전-10`)
- Modify tests: `test_fx_logic.gd`, `test_battle_data.gd`

**Interfaces:**
- Consumes: `Fx.talk`, `Fx.glide`(Task 7), log `event`(Task 3)
- Produces:
  - `Fx.retreat_lines: Dictionary`(부대 id → 글). `battle_view._ready`가 `hud.faces`처럼 지도 JSON에서 채운다.
  - `down` 순서: 그 부대로 `glide` → 대사가 있으면 `talk([{"cmd": "say", "who": id, "text": line}])` → 4번 깜빡임, 사라짐 → 「…퇴각하였습니다」 알림
  - `event` 순서: `talk`가 있으면 흘린다. `changed`면 알림 「승리 조건이 바뀌었습니다」(`MESSAGE_FRAMES`) → `hud.show_conditions([victory_text, defeat_text])`를 클릭까지(`notice.wait(0)`) → 닫는다.
  - `Fx.notice_lines`의 `"event"`: `changed`면 `["승리 조건이 바뀌었습니다"]`, 아니면 `[]`
- `retreat_line`(설계 5.3 그대로): geunchogo 「내가 여기서 쓰러지다니…. 백성들 볼 낯이 없구나.」, geungusu 「아직 끝나지 않았는데…. 대왕, 먼저 물러나겠습니다.」, makgohae 「아…. 여기까지인가.」, baekje_scholar 「붓을 놓을 때가 아닌데…. 물러나겠습니다.」, goguryeo_leader 「이런…. 퇴각해야겠다.」. 이름 없는 부대와 붉은 깃발 부대에는 없다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_fx_logic.gd`(`_stage`에 부대 id를 단다)
  - `test_retreat_line_before_the_blink`: `retreat_lines = {"geungusu": "아직 끝나지 않았는데…. 대왕, 먼저 물러나겠습니다."}`, `down` 사건을 재생한다. `dialog.waiting()`이 된 순간 그 부대 그림이 아직 보인다. 넘기면 깜빡이고 사라지며, `seen == ["근구수가 퇴각하였습니다"]`다.
  - `test_no_line_for_nameless_units`: 대사가 없는 부대의 `down`에서는 `dialog.waiting()`이 한 번도 참이 되지 않는다.
  - `test_event_talk_notice_and_conditions`: `{"type": "event", "id": "x", "talk": [say 한 줄], "changed": true}`이면 대사 → `seen`에 「승리 조건이 바뀌었습니다」 → `hud.conditions == [victory_text, defeat_text]` → 닫힘 순서다. `changed == false`면 대사만 흐르고 `seen == []`다.
  - `test_battle_data.gd`의 `test_battle_map_talk`에 `retreat_line`도 창에 맞는지 더한다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현하고 데이터와 문서를 넣는다.** 문서의 쓰는 곳은 `retreat_line`이다.
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0. `test_battle_lines_are_the_documented_ones` 통과.
- [ ] **Step 5: 커밋한다.** `feat: 장수의 퇴각 대사와 조건이 바뀌는 사건 연출`

### Task 9: 승리와 패배 연출(설계 7절)

**Files:**
- Modify: `game/view/battle_view.gd`(`_after_action`, `_end_turn`, `_on_accept`의 SELECTED, `_show_result`), `game/view/fx.gd`(`Result`, `show_result`), `game/view/hud.gd`(`show_message`), `game/data/maps/chiyang.json`(`reward_gold`, `turn_over`의 `talk`), `docs/story/chapter3-dialogue.md`(`전-11`)
- Modify tests: `test_battle_flow.gd`, `test_fx_logic.gd`

**Interfaces:**
- Consumes: `Conditions.deciding`, `BattleState.goal_bonus`, `officer_records`, `GameState.take_officers`, `set_flag`, `Fx.talk`
- Produces:
  - `Hud.show_message(line: String, avoid := Rect2(), color := Y)`
  - `BattleView.VICTORY_LINE := "승리하였습니다!"`, `static func gold_line(gold: int) -> String` → `"금 %dG를 얻었습니다" % gold`
  - `Fx.DEFEAT_LINE := "이로써 근초고왕의 여정은 막이 내렸다"`, `Fx.DEFEAT_BOX := Rect2(160, 176, 320, 48)`. `Fx.Result`는 패배일 때만 이 창을 그린다(9조각 틀, 글자 W, 가운데). 「승리」 큰 글자와 「클릭하면 계속」은 없앤다.
- `_show_result`는 `result > 0`이면 `_victory()`, 아니면 `_defeat()`다. 둘 다 `state = RESULT`, 커서를 막는다.
  - `_victory()`: ① `deciding(win)`의 `talk`를 흘린다. ② `VICTORY_LINE`(Y), `notice.wait(0)` ③ `reward_gold > 0`이면 `Game.state.gold += reward_gold`, `coin` 소리, `gold_line`(W), 클릭까지 ④ `battle.goal_bonus()`가 돌려준 부대마다 「(이름)의 레벨이 올랐습니다」, 클릭까지 ⑤ `Game.state.take_officers(battle.officer_records())`, `Game.state.set_flag("%s_flag_fell" % MAP, battle.flag_fallen[1])` ⑥ `fx.fade(LEVELS.size() − 1, true)` ⑦ `after_result()`
  - `_defeat()`: `deciding(lose)`의 `talk`를 흘린 뒤 `fx.show_result(-1)`이다. 클릭하면 `after_result()`(지금처럼 `restart`)다.
- `_on_accept`의 SELECTED: 이동 뒤 `battle.result != 0`이면 메뉴를 열지 않고 `_after_action()`이다.
- `chiyang.json`: `"reward_gold": 200`. `lose`의 `turn_over` 잎에 `"talk": [{"cmd": "say", "who": "geunchogo", "text": "날이 저문다…. 이대로는 치양을 되찾을 수 없구나."}]`

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_battle_flow.gd`. 알림 글은 `notice.closed`에 `hud._message`를 모아 본다(`test_fx_logic._stage`와 같은 방법). 시작 대사와 조건 창을 넘기는 도우미 `_to_idle(v)`를 둔다. 행동은 `_begin_animation()` → `battle.attack(...)` → `await _play_new()` → `_after_action()`으로 일으킨다.
  - `test_victory_flow`: 고국원왕 병력 1을 근구수가 친다.
    - 대화창이 「고국원왕」, 「이런…. 퇴각해야겠다.」다.
    - 넘기면 모인 글은 `["고국원왕이 퇴각하였습니다", "승리하였습니다!", "금 200G를 얻었습니다"]`다.
    - 금이 200 늘고, `flags`에 `chiyang_flag_fell`이 없다(미리 넣어 둔 것도 빠진다). `Game.state.exp.geungusu == 30`, `last_action == "goto goguryeo_retreat"`이다.
  - `test_victory_with_the_flag_down`: `flag_fallen[1] = true`로 이기면 `flags`에 `chiyang_flag_fell`이 있다.
  - `test_gold_given_once`: 승리 연출 중 매 프레임 `notice._close()`를 불러 끝까지 간다. 금은 정확히 +200이고 `Game.last_change`는 한 번 바뀐다. `fx._result.result == 0`이다(승리에서 결과 창 클릭이 다시 `after_result`를 부르지 않음).
  - `test_reach_win_skips_the_menu`: `battle.win`을 근초고왕의 옆 칸 `reach`로 바꾸고 `exp = 60`으로 둔다. `_on_accept`로 고르고 그 칸을 누른다.
    - 상태가 `MOVED`가 되지 않는다.
    - 모인 글은 「승리하였습니다!」, 「금 200G를 얻었습니다」, 「근초고왕의 레벨이 올랐습니다」 순서다.
    - `Game.state.levels.geunchogo == 9`, `exp.geunchogo == 10`이다.
  - `test_defeat_flow`: 근초고왕 병력 1을 적이 친다.
    - 대화창이 「내가 여기서 쓰러지다니…. 백성들 볼 낯이 없구나.」다.
    - 넘기면 알림 「근초고왕이 퇴각하였습니다」 → 어두워짐(`fx.level == 3`) → `fx._result.result == -1`이다.
    - `result_clicked` 뒤 `last_action == "restart"`다. GameState의 금과 레벨은 그대로다.
  - `test_turn_over_talk`: 20턴 적군 차례가 끝나 지면, 어두워지기 전에 근초고왕이 「날이 저문다…. 이대로는 치양을 되찾을 수 없구나.」를 말한다.
  - `test_fx_logic.gd`: `Fx.DEFEAT_LINE`의 글자 폭이 `DEFEAT_BOX` 폭 − 32 안이다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현하고 데이터와 문서(`전-11`, 쓰는 곳 `lose turn_over talk`, 줄 수 표 8행 「11」)를 넣는다.** 지금 `test_defeat_restarts_same_battle_and_keeps_items`는 그대로 통과해야 한다.
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 5: 스크린숏을 찍는다.** 「금 200G를 얻었습니다」 알림과 패배 창을 Read로 본다.
- [ ] **Step 6: 커밋한다.** `feat: 승리 알림·금·레벨, 패배 막 내림 창`

### Task 10: 붉은 깃발 갈림(설계 8절)

**Files:**
- Modify: `game/rules/script_runner.gd`, `game/view/scene_view.gd`(`run_script`, `_start` 110줄 부근), `game/data/scenes/goguryeo_retreat.json`, `game/data/scenes/chiyang_after.json`, `docs/story/chapter3-dialogue.md`(9·10장면 아래 「깃발이 남았을 때 [제안]」 표)
- Modify tests: `test_script.gd`, `test_scene_chain.gd`

**Interfaces:**
- Consumes: `GameState.flags`, 기록 이름 `chiyang_flag_fell`(Task 9)
- Produces:
  - `ScriptRunner._init(commands: Array, flags: Array = [])`. `current()`·`finished()`는 `if_flag`가 `flags`에 없는 명령과 `unless_flag`가 `flags`에 있는 명령을 건너뛴다.
  - `scene_view.run_script`와 `_start`의 첫 그림 고르기가 `ScriptRunner.new(script, Game.state.flags)`를 쓴다. 첫 그림은 거른 뒤의 `current()`로 고른다.
- 데이터
  - 원래 줄 9-1, 9-3, 9-4, 9-7, 10-3과 `goguryeo_retreat`의 `{"cmd": "picture", "image": "cut_4"}`에 `"if_flag": "chiyang_flag_fell"`을 단다.
  - 각 원래 줄 바로 뒤에 대체 줄을 `"unless_flag": "chiyang_flag_fell"`로 넣는다(같은 `cmd`, `who`, `to`). 글은 설계 8.3 표 그대로다.
  - 원래 줄의 글자는 그대로다.
- 문서 표는 장면 표와 같은 다섯 칸(`# | 말하는 사람 | 듣는 사람 | 대사 | 칸`)이고, 번호는 `9-1b`, `9-3b`, `9-4b`, `9-7b`, `10-3b`다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_script.gd`: `test_runner_skips_by_flag`. `[a(if X), b(unless X), c]`는 기록 `["X"]`에서 a, c, 기록 `[]`에서 b, c를 차례로 낸다. 남은 명령이 모두 건너뛸 것이면 `finished()`가 참이다.
  - `test_scene_chain.gd`
    - `test_dialogue_is_the_approved_one`을 고친다. 번호 뒷부분이 `b`로 끝나는 줄은 대체 줄로 모은다. 장면의 `unless_flag` 명령은 대체 줄과, 나머지는 원래 줄과 맞춘다. `eq(total, 162)`, `eq(alternates, 5)`다.
    - `test_flag_branches_play_through`: `Game.state.flags`가 `["chiyang_flag_fell"]`일 때와 `[]`일 때 `goguryeo_retreat`, `chiyang_after`를 `_auto`로 끝까지 돌린다. 매 프레임 말하는 칸의 글을 모은다.
      - 기록이 있으면 9-1, 10-3의 원래 글이 나오고 b 글은 없다. 없으면 그 반대다.
      - 기록이 없을 때는 매 프레임 `dialog._picture`가 `cut_4`가 아니다.
    - `test_no_flag_scene_fades_in_on_black`: `Game.state.scene = "goguryeo_retreat"`, `flags = []`로 `scene.tscn`을 루트에 붙이면, 밝아지는 동안 `not dialog.has_picture()`다. 기록이 있으면 `has_picture()`다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현하고 장면 데이터와 문서를 고친다.**
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0. `test_all_texts_fit_the_box`가 대체 줄도 잡는다.
- [ ] **Step 5: 커밋한다.** `feat: 붉은 깃발을 꺾었는지에 따라 9·10장면 대사가 갈림`

### Task 11: 턴 종료 확인과 카메라(설계 9.2, 9.7, 9.4)

**Files:**
- Modify: `game/view/hud.gd`, `game/view/battle_view.gd`(`_on_end_turn_pressed`, `_after_action`, `_focus`, `_end_turn`), `game/view/fx.gd`(`_strike`)
- Modify tests: `test_battle_flow.gd`, `test_fx_logic.gd`

**Interfaces:**
- Consumes: `Fx.glide`(Task 7)
- Produces:
  - `Hud.CONFIRM_BOX := Rect2(104, 180, 256, 72)`, `CONFIRM_YES := Rect2(160, 220, 56, 20)`, `CONFIRM_NO := Rect2(248, 220, 56, 20)`, `CONFIRM_LINE := "턴을 종료합니다. 괜찮습니까?"`
  - `signal confirm_closed(yes: bool)`, `Hud.confirm_open: bool`, `Hud.ask_end_turn() -> bool`(코루틴)
  - 그리기: 9조각 틀에 N 바탕, 글은 W로 y 192 가운데다. 단추는 `_draw_button`과 같은 상자이고, 마우스를 올린 단추의 글은 Y, 나머지는 W다.
  - 입력(창이 떠 있을 때 `_input`에서 모두 삼킨다): 「예」 클릭이나 `ui_accept`는 참, 「아니오」 클릭, 오른쪽 클릭, `ui_cancel`은 거짓이다.
  - `battle_view._ask_end_turn() -> void`: `state = NOTICE`, 커서를 막는다. 참이면 `_end_turn()`, 거짓이면 커서를 풀고 `IDLE`이다.
    - `_on_end_turn_pressed`(단추, 기능 메뉴, `end_turn` 키가 모두 여기로 옴)는 `IDLE`에서만 소리를 내고 이것을 부른다.
    - `_after_action`의 「모두 행동함」도 `_end_turn()` 대신 이것이다.
- `_focus`: 두 번 깜빡이기만 한다(가운데 옮기기를 뺌).
- `Fx._strike`: 적(side 1)의 `attack` 사건(반격 아님)이면 앞에서 `await glide(공격자 칸)`이다.
- `_end_turn` 시작에서 `map_view.scroll`과 `cursor.cell`을 남긴다. 적군 차례 뒤 「아군 차례」 알림 앞에서 `cursor.jump(cell)` → `map_view.scroll_by(남긴 scroll − 지금 scroll)` → `hud.scroll_minimap`으로 한 번에 되돌린다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_battle_flow.gd`(`_to_idle` 뒤)
  - `test_end_turn_asks_first`: 다음 세 가지 각각에서 `hud.confirm_open`, `state == NOTICE`, `battle.phase == 0`이다.
    - `hud.end_turn_pressed.emit()`
    - `end_turn` 동작 이벤트를 `_unhandled_input`에 줌
    - 아군을 하나만 남기고 `acted`로 둔 뒤 그 부대 `finish` → `_after_action()`
  - `test_no_and_yes`: `CONFIRM_NO` 가운데 왼쪽 클릭을 `hud._input`에 주면 `IDLE`, `phase 0`이다. 오른쪽 클릭도 같다. `CONFIRM_YES` 클릭이면 적군 차례가 돌고 끝나 `battle.turn == 2`, `phase 0`이다.
  - `test_end_turn_twice_opens_one_window`: 창이 떠 있는 동안 `end_turn_pressed`를 두 번 더 내고 `end_turn` 키도 준다. 「예」 한 번 뒤 적군 차례가 끝나면 `battle.turn == 2`다.
  - `test_click_on_unit_keeps_scroll`: 아군을 눌러 고르고 깜빡임이 끝나도 `map_view.scroll`이 그대로다. 적을 눌러도 같다.
  - `test_enemy_attack_centres_the_attacker`: 고구려 범 부대 옆에 아군을 두고 범 부대의 `attack` 사건을 재생하면, 치기 전에 `map_view.scroll == center_on(범 부대 칸)`이다.
  - `test_player_view_comes_back`: scroll을 (3, 2), 커서를 (5, 5)로 두고 「예」로 넘긴다. 「아군 차례 2턴」 알림이 뜬 순간 scroll이 (3, 2), 커서가 (5, 5)다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 고르기 뒤 scroll이 가운데로 간다고 보던 시험이 있으면 이 설계(9.7)에 맞춰 고친다. 실패 0
- [ ] **Step 5: 스크린숏을 찍는다.** 턴 종료 확인 창에 「아니오」 위 마우스.
- [ ] **Step 6: 커밋한다.** `feat: 턴 종료 확인 창, 고를 때 카메라 고정, 적 공격과 아군 차례 카메라`

### Task 12: 부대 목록 탭과 생각·팁(설계 9.8, 9.10)

**Files:**
- Modify: `game/view/hud.gd`(탭, 목록, 「부대」 탭 다시 놓기, 아래 상자), `game/view/battle_view.gd`(`unit_listed`, `hud.thoughts`), `game/data/maps/chiyang.json`(부대마다 `thought`), `docs/story/chapter3-dialogue.md`(8절에 생각 표 `생-N`)
- Modify tests: `test_hud_logic.gd`, `test_battle_flow.gd`, `test_battle_data.gd`, `test_scene_chain.gd`, `test_view_logic.gd`(`test_side_boxes_fit_the_panel`이 있으면 새 자리로)

**Interfaces:**
- Produces:
  - `Hud.TABS: Array[String] = ["부대", "아군", "적군"]`, `Hud.TAB_RECTS`는 `Rect2(472, 10, 52, 18)`, `Rect2(524, 10, 52, 18)`, `Rect2(576, 10, 52, 18)`이다. `Hud.tab := 0`(저장하지 않음)
    - 고른 탭은 B 바탕에 글자 Y, 나머지는 N 바탕에 글자 h다.
  - `static func list_name(u: Unit) -> String`: 앞의 「백제 」·「고구려 」를 뺀다.
  - `func list_rows(side: int) -> Array[Unit]`: 지도 순서, `hidden`인 부대는 뺀다. 퇴각한 부대는 남긴다.
  - `static func row_rect(i: int) -> Rect2`: `Rect2(472, 34 + i * 18, 148, 18)`. `LIST_ROWS := 12`
  - 줄 그리기
    - 이름은 x 476에 W다. 병력은 x 624에서 오른쪽 맞춤으로 W다.
    - 퇴각한 줄은 모두 GREY이고 병력 자리에 「퇴각」이다.
    - 마우스를 올린 줄과 `_unit`(커서의 부대)의 줄은 이름이 Y다.
  - `signal unit_listed(u: Unit)`: 살아 있는 줄을 왼쪽 클릭할 때만 낸다.
  - 「부대」 탭 자리: `PORTRAIT := Rect2(470, 32, 68, 84)`, `NAME_AT := Vector2(470, 118)`, `TROOPS_Y := 136`, `MORALE_Y := 166`, `PREVIEW_BOX := Rect2(472, 204, 156, 56)`
    - x 542에 병종(y 34), 「Lv N」(y 50), 「경험」(y 66, 장수만), 「무력」(y 82), 「통솔」(y 98)이다.
    - 라벨은 C, 값은 x 582에 W다.
  - `Hud.thoughts: Dictionary`(부대 id → 글), `const THOUGHT_WIDTH := 140`
  - `func box_lines() -> Array[String]`: 아래 상자에 쓸 줄이다. 공격 예상이 있으면 `["공격 예상", "예상 피해 N", "예상 반격 M"]`, 없으면 `_unit`의 생각을 `DialogLayout._lines(text, 140)`으로 나눈 것, 둘 다 없으면 `[]`다. 글자는 상자 안 (8, 4)에서 16px 간격이다.
- `battle_view._on_unit_listed(u)`: `battle.phase == 0`이고 `IDLE`·`SELECTED`일 때만 받는다. `await fx.glide(u.cell)`, `cursor.jump(u.cell)` 뒤 다음을 한다.
  - 행동하지 않은 아군이면 `_select(u)`
  - 행동을 마친 아군이면 그대로 둔다.
  - 적이면 `_show_enemy(u)`
- 생각(설계 9.10 표 그대로, 부대마다): geunchogo 「내가 물러나면 이 싸움은 끝이다.」, geungusu 「붉은 깃발이 저 뒤에서 펄럭인다.」, makgohae 「보병끼리 붙어 서야 덜 다친다.」, baekje_foot_1·2 「옆에 보병이 있으면 든든하다.」, baekje_archer 「두 칸 떨어져야 쏠 수 있다.」, baekje_scholar 「곁의 아군을 북돋을 수 있다.」, baekje_flag 「이 깃발이 꺾이면 모두 흔들린다.」, goguryeo_leader 「백제 태자쯤이야.」, goguryeo_cavalry_1~3 「치고 빠지면 저들은 못 따라온다.」, goguryeo_horse_archer_1·2 「멀리서 쏘고 물러난다.」, goguryeo_foot 「진을 지킨다.」, goguryeo_tiger 「숲과 산은 우리 땅이다.」, goguryeo_flag 「이 깃발이 서 있는 한 지지 않는다.」, goguryeo_ambush_1·2 「때가 오면 뒤를 친다.」
- 문서의 생각 표는 `| # | 부대 | 생각 |`이고, 부대는 `근초고왕 (geunchogo)`처럼 id를 괄호에 쓴다. 한 줄에 한 부대(19줄)다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_hud_logic.gd`
    - `test_list_name`: 「백제 보병」→「보병」, 「고구려 기마 궁수」→「기마 궁수」, 「붉은 깃발 부대」와 「근초고왕」은 그대로다.
    - `test_row_rect`: `row_rect(11).end.y == 250`이다.
  - `test_battle_flow.gd`
    - `test_list_rows_skip_hidden_keep_down`: 치양 `list_rows(1).size() == 9`다. 적 하나가 퇴각해도 9, 매복이 나타나면 11이다.
    - `test_tabs_switch`: `TAB_RECTS[1]` 가운데 클릭으로 `hud.tab == 1`이 된다. 새로 연 전투는 0이다.
    - `test_list_click_selects`: 「아군」 탭에서 근구수 줄을 누르면 scroll이 `center_on(근구수 칸)`, 커서가 그 칸, `state == SELECTED`, `selected`가 근구수다.
      - 행동을 마친 아군 줄은 scroll만 바뀌고 `IDLE`이다.
      - 적 줄은 「이동 가능한 유닛이 아닙니다」 알림이 뜬다.
      - 퇴각한 줄은 scroll과 상태가 그대로다.
      - `ENEMY_PHASE`에서는 아무 일도 없다.
    - `test_thought_or_preview`: 커서가 근초고왕 위면 `hud.box_lines() == ["내가 물러나면 이 싸움은 끝이다."]`다. 빈 칸으로 옮기면 `[]`다(앞 생각이 남지 않음). 공격 대상을 고르는 중 적 위면 첫 줄이 「공격 예상」이다.
  - `test_battle_data.gd`의 `test_battle_map_units`에 다음을 더한다.
    - 모든 부대에 `thought`가 있고, `DialogLayout._lines(thought, 140).size() <= 3`이다.
    - `list_name`의 글자 폭은 148 − 4 − 병력 칸 폭(「퇴각」과 최대 병력 숫자 중 넓은 것) − 4 안이다.
    - 편마다 부대가 12 이하다.
  - `test_scene_chain.gd`: `test_battle_lines_are_the_documented_ones`에 생각 표(`생-` 줄)와 부대 순서의 `thought`를 맞추는 단언을 더한다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현하고 데이터와 문서를 넣는다.**
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 5: 스크린숏을 찍는다.** 「부대」 탭(장수의 경험 줄과 생각), 「적군」 탭(퇴각한 회색 줄 하나)
- [ ] **Step 6: 커밋한다.** `feat: 오른쪽 칸의 부대 목록 탭과 생각·팁`

### Task 13: 방진·치고 빠지기·마을 회복 알림(설계 9.5, 9.6)

**Files:**
- Modify: `game/rules/combat.gd`, `game/rules/battle_state.gd`(`attack`, `move`, `end_phase`), `game/data/rules.json`(지형마다 `heal_morale`), `game/rules/rules_data.gd`(`INT_KEYS`에 `heal_morale`), `game/view/fx.gd`
- Modify tests: `test_battle_state.gd`, `test_fx_logic.gd`, `test_rules_data.gd`

**Interfaces:**
- Produces:
  - `Combat.phalanx_supporters(def: Unit, units: Array) -> Array[Unit]`: `phalanx_cut`과 같은 조건의 옆 백제 보병이다. `phalanx_cut`은 이것의 수로 계산한다.
  - `attack`·`counter` log에 `"supporters": Array[Unit]`, `move` log에 `"run": bool`(`running`)
  - `rules.json`: `v`의 `"heal_morale": 10`, 다른 지형은 `0`이다.
  - `heal` log: `{"type": "heal", "unit", "amount", "troops", "morale"}`. `morale`은 오른 양이다(최대 `morale.max`). 병력이나 사기 중 하나라도 오르면 남긴다.
  - `Fx.notice_lines`
    - `move`: `run`이면 `["치고 빠지기!"]`
    - `heal`: 둘 다 오르면 `"%s의 병력과 사기가 회복됐습니다!"`, 병력만이면 `"%s의 병력이 회복됐습니다!"`, 사기만이면 `"%s의 사기가 회복됐습니다!"`
- `Fx` 재생
  - `move`: `run`이면 걷기 전에 그 부대 곁에 알림을 `MESSAGE_FRAMES` 띄운다.
  - `heal`: +N이 떠오른 뒤 사기를 `_morale`에 맞추고 알림을 `MESSAGE_FRAMES` 띄운다.
  - 방진 알림: `hud.show_message`로 글을 먼저 띄운다. 그동안 `supporters`가 모두 함께 1번 깜빡인다(마지막 것의 `blinked`를 기다림). 그 뒤 `notice(...)`로 시간을 센다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_battle_state.gd`
    - `test_phalanx_supporters_logged`: 옆에 백제 보병 둘이 있는 보병을 치면 log `supporters`가 그 둘이고 `phalanx`가 0.2다. 옆에 없으면 `[]`다.
    - `test_run_marked_on_move`: 치고 빠지는 이동은 `run == true`, 보통 이동은 `false`다.
    - `test_village_heals_morale`: 마을 위 병력 가득, 사기 70인 아군은 차례 두 번 뒤 사기 80이고, heal log의 `amount == 0`, `morale == 10`이다. 사기 95면 100(`morale == 5`)이다. 평지 위는 heal log가 없다.
  - `test_fx_logic.gd`
    - `test_notice_lines_for_run_and_heal`: 위 세 문구와 「치고 빠지기!」, 보통 이동은 `[]`
    - `test_phalanx_supporters_blink`: 방진 공격을 재생하면 `seen == ["방진! 피해 20% 감소"]`이고, 그동안 옆 보병 그림이 한 번 보이지 않았다가 끝에 다시 보인다.
  - `test_rules_data.gd`: `R.terrain.v.heal_morale == 10`(`TYPE_INT`), `R.terrain.g.heal_morale == 0`
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.** `test_village_heal_on_phase_start`는 그대로 통과해야 한다.
- [ ] **Step 4: 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 5: 커밋한다.** `feat: 방진 옆 보병 깜빡임, 치고 빠지기와 마을 회복 알림`

### Task 14: 칸 표시, 막힌 칸, 화려한 테두리(설계 9.9, 9.3, 9.1)

**Files:**
- Modify: `tools/art/export.py`(`ui_sheet`; `blocked_mark`와 커서 두 장을 지움; `frame_rich`를 그림), `tools/art/test_art.py`, `game/assets/ui.png`, `game/assets/ui.json`(내보내기 결과), `game/view/cursor.gd`, `game/view/map_view.gd`, `game/view/hud.gd`(`_draw_background`, `TOP_BAR`·`PANEL` 틀)
- Modify tests: `test_view_logic.gd`, `test_final_fixes.gd`(`ui.json`의 `cursor`·`blocked`를 읽는 곳이 있으면)

**Interfaces:**
- Produces:
  - `ui.json`에서 `"cursor"`, `"blocked"`를 지운다. `"frame_rich": {"rect": [184, 0, 48, 48], "slice": 16}`을 더한다. 시트는 232×48이고, 창 틀·화살표 자리는 그대로다.
  - `Hud.rich_style() -> StyleBoxTexture`(정적, `window_style`과 같은 방식)
  - `MapView.bracket_rects(c: Vector2i) -> Array[Rect2]`(정적, 맵 픽셀): 칸 네 모서리마다 8×2와 2×8의 막대, 모두 8개다. 색 r로 그린다.
  - `Cursor._draw`: 칸 32×32 바깥 1px K, 그 안 2px W 실선이다. 깜빡이지 않는다. `setup`은 `ui.json`의 `cursor`를 읽지 않는다.
- **테두리의 두께 [계획의 판단]:** 설계 9.1의 층(K, Y, b, 뇌문 4, b, Y = 9px)과 16×16 모서리 장식은 설계가 정한 안쪽 자리와 겹친다. 「기능」 단추가 (9, 9), 탭이 y 10, 얼굴이 x 470에 있기 때문이다. 그래서 띠를 6px로 줄인다.
  - 층은 바깥부터 K 1px, 뇌문 띠 4px(R 바탕에 Y 선), Y 1px다.
  - 구름무늬(Y, s, b)는 16×16 모서리 조각의 바깥 6px L자 띠 안에만 그린다. 조각의 나머지는 N 바탕이다.
  - 아침 확인 목록에 「9px 안을 쓰려면 칸 안 배치를 3px씩 안으로 옮겨야 한다」를 적는다.
- 맵 창 둘레는 `map.grow(4)`에서 바깥부터 K, Y, b, Y 1px씩이다. 바깥 바탕(R)은 그대로다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_art.py`
    - `test_ui_layout`을 고친다. `cursor`, `blocked` 키가 없다. 시트가 232×48이다.
    - `test_blocked_mark_in_ui`는 지운다.
    - `test_frame_rich`: 48×48, 팔레트 안이다. (0, 24)가 K, (1~4, 24)에 R과 Y만 있다. (5, 24)가 Y다. 가운데 (24, 24)가 N이다. 네 모서리 16×16이 좌우·상하 대칭이다.
  - `test_view_logic.gd`: `test_bracket_rects`. `bracket_rects(Vector2i(1, 2))`가 8개이고, 모두 칸 `Rect2(32, 64, 32, 32)` 안이다. 크기는 (8, 2)와 (2, 8)이 넷씩이다.
- [ ] **Step 2: 실패하는지 본다.** `python -m pytest tools -q -k "ui or frame"`, GDScript 시험
- [ ] **Step 3: 그림을 그리고 내보낸다.** `python tools/art/export.py && python -m pytest tools -q` → 모두 통과(팔레트 검사 포함)
- [ ] **Step 4: 화면을 바꾼다.** `map_view._draw_marks`는 X 대신 `bracket_rects`를 그린다. `_blocked_region`을 지운다. `TOP_BAR`와 `PANEL`은 `rich_style()`로 그린다. 알림, 메뉴, 대화창, 확인 창은 지금의 가는 틀이다.
- [ ] **Step 5: import 후 전체 GDScript 시험을 돌린다.** 실패 0
- [ ] **Step 6: 스크린숏을 찍는다.** 테두리 전체, 이동 범위 안의 막힌 칸(부대가 보이는지), 커서 실선을 2배로 키워 스크래치에 저장하고 Read로 본다.
- [ ] **Step 7: 커밋한다.** `art: 칸 실선 표시, 막힌 칸 꺾쇠, 뇌문·구름무늬 테두리`

### Task 15: 함께 고칠 문서, 일곱 역할 검토, 사용자 확인 목록(설계 10절, 14절)

**Files:**
- Modify docs: `docs/superpowers/specs/2026-12-27-battle-prototype-design.md`. 4.8절에 「바뀜: 2026-12-31 설계 4절」, 10.2절 「화면 가운데로 옮김」에 「바뀜: 9.7」, 10.3절 막힌 칸 X에 「바뀜: 9.3」을 단다.
- `docs/planning-log.md`의 49번은 사용자가 설계 12절에 답한 뒤에 쓴다(이 계획에서 쓰지 않는다).

- [ ] **Step 1: 문서를 고치고 커밋한다.** `docs: 앞 전투 설계에 바뀐 곳 표시`
- [ ] **Step 2: 일곱 역할이 한 번씩 검토한다.** 역할은 `.claude/agents/`의 history-checker, eiketsuden-fidelity, retro-style, copyright-checker, story-consistency, balance-feel, first-time-player다.
  - history-checker: 대체 줄과 전투 안 대사, 생각을 본다.
  - copyright-checker: 테두리 무늬를 본다.
  - balance-feel: 경험치 수치와 치양 자동 대국 결과를 본다.
- [ ] **Step 3: 결과를 나눈다.** 「지금 고칠 것」은 고치고 커밋한다. 「사용자가 정할 것」은 목록에 더한다.
- [ ] **Step 4: 확인 스크린숏을 모은다.** 깃발을 꺾고 이긴 판과 꺾지 못하고 이긴 판의 9장면 첫 화면, 패배 창, 확인 창, 목록, 대화창 위치다.
- [ ] **Step 5: 사용자 확인 목록을 만든다.**
  - 설계 12절의 질문 10가지
  - 테두리 두께 판단(Task 14)
  - 작은 지도의 기본 조건(Task 2)
  - 「아군」「적군」 탭에서는 공격 예상이 보이지 않는 점(설계 질문 6과 이어짐)
- [ ] **Step 6: 전체 시험 두 벌을 돌린다.** GDScript와 pytest 둘 다 실패 0

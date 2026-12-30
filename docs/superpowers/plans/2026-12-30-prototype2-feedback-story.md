# 시제품 2 고치기 A: 이야기, 장면, 지도 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 3장 「붉은 깃발을 꺾어라」를 10개 장면, 컷씬 그림 4장, 위아래 대화창, 마우스 표시(깜빡임·손가락·이름), 출구 화살표, 구역별 도시 지도로 다시 짠다.

**Architecture:**
- **규칙(`game/rules/`):** 판정 규칙은 여기에 두고 헤드리스로 시험한다.
  - 대화 칸 배정 `TalkSlots`
  - 마우스 대상 찾기 `Hover`
  - 진행 표시(`GameState.flags`)
  - 지도 묶음(`WorldMap`의 여러 지도)
- **화면(`game/view/`):** 위 규칙을 쓴다. 대화창 두 칸, 말하는 사람 표시, 커서, 깜빡임, 이름표, 출구 화살표, 지도 그리기다.
- **그림(`tools/art/`):** 파이썬이 만든다. 컷씬은 사용자가 만든 원본(`tools/art/src/cutscene_*.jpeg`)을 16색으로 줄인다.
- **데이터:** 장면과 대사는 `game/data/scenes/*.json`에 둔다.

**Tech Stack:** Godot 4.8 GDScript, Python 3.12 + Pillow

**Spec:** `docs/superpowers/specs/2026-12-30-prototype2-feedback-story-design.md`(우선). 그 바탕은 `docs/superpowers/specs/2026-12-29-story-scenes-prototype-design.md`다.

## Global Constraints

- **팔레트:** 16색 MIX(`tools/art/palette.py`의 `MIX`)와, 그 색에 밝기(1.0, 0.7, 0.4, 0.0)를 곱한 색만 화면에 쓴다.
  - PNG는 밝은 16색만 쓴다.
  - 이름에 `_dark_`가 든 파일은 0.7 색만, `_dim_`이 든 파일은 0.4 색만 쓴다.
  - 0.7로 남는 앞사람 대화창은 `modulate = Color(0.7, 0.7, 0.7)`로 그린다. 밝기 단계와 같은 곱이다.
- **화면:** 반투명, 그라데이션, 이징, 확대·축소, 입자 효과를 쓰지 않는다. 깜빡임은 색이나 그림을 번갈아 바꾸는 방식으로만 한다. 640×400, 정수 배율, Nearest, 픽셀 스냅이다.
- **글자:** HBIOS-SYS 16px로 쓰고 안티앨리어싱을 끈다. 한글 한 자는 16px, ASCII 한 자는 8px 폭이다.
- **화면 틀:** 장면 창은 Rect2(8, 8, 448, 352), 오른쪽 칸은 Rect2(464, 4, 172, 356), 아래 띠는 Rect2(4, 364, 632, 32)다. 전투 화면 배치는 바꾸지 않는다.
- **조작:** 마우스만으로 끝까지 할 수 있어야 한다. 왼쪽 클릭은 고르기와 넘기기, 오른쪽 클릭은 닫기다. 오른쪽 단추를 누르고 있으면 빨리 넘긴다.
- **장 이름:** 3장의 모든 장면은 `"chapter": "제3장 붉은 깃발을 꺾어라"`다.
- **고증과 저작권:** 대사는 사서의 국역문을 옮기지 않는다. 지어낸 장면은 [각색]으로 적는다. 원작(영걸전) 그림·대사·UI를 베끼지 않는다.
- **테스트:** 진짜 `user://save_*.json`, `settings.json`에 쓰지 않는다(`run_tests.gd`가 막는다). Windows에서 파이썬으로 저장소 파일을 쓸 때는 `newline=''`로 쓴다. 한글을 출력할 때는 `PYTHONIOENCODING=utf-8`을 둔다.
- **명령**
  - GDScript 테스트: `<godot> --headless --path game -s res://tests/run_tests.gd`. 새 클래스, PNG, wav를 넣은 뒤에는 먼저 `<godot> --headless --path game --import`를 돌린다. `<godot>` = `/c/Users/Hyungmin/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`
  - 그림: `python tools/art/export.py` 다음 `python -m pytest tools -q`
- **커밋:** 작업마다 커밋하고, 끝에 `Co-Authored-By` 줄을 단다. `.superpowers/`는 커밋하지 않는다.

## Review Focus

1. **대화창, 상점, 기능 메뉴, 지도 이동 중의 마우스:** 마우스를 인물 위에 올려도 깜빡임, 손가락, 이름표가 나오지 않는다. 대사가 다 나온 대화창에서만 「다음」 커서가 된다. → Task 4 `test_no_hover_while_busy`
2. **진행 표시가 없는 옛 저장:** `flags` 없이 저장된 파일도 불러진다(빈 목록). 피난민 대본을 본 뒤 저장하고 불러와도 대본이 다시 흐르지 않는다. → Task 6 `test_old_save_without_flags_loads`, `test_once_script_survives_save`
3. **장면에 조형이 없는 목소리:** 두 칸으로 대화하는 중에 사관 같은 목소리가 끼어도 아래 칸에 뜨고, 꼬리를 달지 않으며, 멈추지 않는다. → Task 2 `test_voice_goes_bottom`, Task 3 `test_no_tail_without_figure`
4. **가장 긴 장 이름:** 하단 바에서 장 이름이 건물 이름을 밀어내거나 넘치지 않는다. → Task 5 `test_band_fits_longest_chapter`
5. **창 크기를 바꾼 뒤의 커서:** 정수 배율이 2나 3이 되어도 커서가 1배 크기로 작아지지 않는다. 배율에 맞춘 커서 그림을 다시 단다. → Task 4 `test_cursor_follows_scale`

---

### Task 1: 컷씬 16색 변환

**Files:**
- Create: `tools/art/cutscene.py`
- Modify: `tools/art/export.py`(`story_assets`에서 부른다), `tools/art/test_art.py`
- Out: `game/assets/story/cut_1.png` … `cut_4.png`(416×224)

**Interfaces:**
- Produces: `cutscene.convert(src: Path, crop: tuple[int,int,int,int], touch: Path | None) -> PIL.Image`, `cutscene.CUTS: dict[int, dict]`(그림 번호 → `{"src", "crop", "touch"}`), 게임이 쓸 이름 `res://assets/story/cut_N.png`
- Consumes: `palette.MIX`, 원본 `tools/art/src/cutscene_{1_hanseong,2_gogugwon,3_sagi,4_retreat}.jpeg`(1344×756)

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_art.py`에 `test_cutscenes`를 둔다.
  - 네 장이 모두 416×224다.
  - 모든 점이 MIX 16색 안에 있다(`check_palette` 사용).
  - `convert`를 두 번 돌리면 결과 바이트가 같다(`PYTHONHASHSEED`가 달라도).
- [ ] **Step 2: 시험이 실패하는지 본다.** `python -m pytest tools -q -k cutscene` → 실패(모듈 없음)
- [ ] **Step 3: `convert`를 구현한다.**
  - 순서: 자르기 → LANCZOS로 416×224 → 4×4 Bayer 질서 디더링 → 가장 가까운 MIX 색
  - 색 거리: 밝기 차와 색조 차를 따로 잰다. 채도가 낮은 점(쇠갑옷, 하늘, 물)이 초록(G, g, l)으로 가지 않고 회갈색(H, h)이나 남색(N, n, c)으로 가게 한다.
  - 맛보기(1344×756 → 416×224, 단순 RGB 거리)에서는 회색 갑옷이 올리브색이 되고, 그림 1의 강물이 베이지와 파랑 얼룩으로 갈렸다. 이 둘이 바로잡혀야 한다.
  - `touch`가 있으면 원본 크기와 같은 손질층 PNG(16색, 투명은 그대로 두기)를 맨 위에 덮는다.
  - 자르기 범위는 `CUTS`에 그림마다 적는다. 16:9에서 1.857:1로 자르는 것이라 세로를 조금 덜어 낸다. 주인공(그림 2의 왕, 그림 3의 두 사람, 그림 4의 기병과 깃발)이 잘리지 않게 고른다.
- [ ] **Step 4: 내보내고 시험을 돌린다.** `python tools/art/export.py && python -m pytest tools -q` → 모두 통과
- [ ] **Step 5: 눈으로 본다.** 네 장을 2배로 키워 스크래치 폴더에 저장하고 Read로 열어 본다. 갑옷과 물의 색, 얼굴이 읽히는지 본다. 보고서에 경로를 적는다.
- [ ] **Step 6: 커밋한다.** `art: 3장 컷씬 4장을 16색으로`

### Task 2: 대화 칸 배정과 대화창 두 칸, 여백, 끝 표시

**Files:**
- Create: `game/rules/talk_slots.gd`, `game/tests/test_talk_slots.gd`
- Modify: `game/view/dialog_box.gd`, `game/rules/dialog_layout.gd`, `game/view/scene_view.gd`(`_say`), `game/tests/test_scene_talk.gd`

**Interfaces:**
- Produces:
  - `class_name TalkSlots`. 상수는 `TOP := 0`, `BOTTOM := 1`이다.
    - `func slot_for(who: String, speaker_y: int, window_h: int, override: String, picture: bool) -> int`
    - `func reset() -> void`
  - `DialogBox.say(face: String, speaker: String, text: String, slot: int) -> Signal`(지금의 `on_top: bool`을 대신함)
  - `DialogBox.finished_page() -> bool`: 지금 장의 글자가 다 찍혔는가
  - `DialogBox.last_page() -> bool`
  - `DialogBox.clear()`: 두 칸 모두 닫는다
- Consumes: `DialogLayout.box_on_top(speaker_y, window_h)`(위치 규칙으로 그대로 씀)

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_talk_slots.gd`
  - `test_first_speaker_by_position`: 위쪽 절반에 선 사람이 처음 말하면 `BOTTOM`, 아래쪽 절반이면 `TOP`이다.
  - `test_reply_takes_other_slot`: A가 `TOP`을 받은 뒤 B가 말하면, B는 위치와 상관없이 `BOTTOM`이다. 그 뒤 A, B는 처음 받은 칸을 그대로 쓴다.
  - `test_third_speaker_by_position`: 두 사람이 칸을 가진 뒤 C가 말하면 위치 규칙을 따른다.
  - `test_override_wins`: `override == "top"` 또는 `"bottom"`이면 그 칸이다.
  - `test_voice_goes_bottom`: `speaker_y == -1`(장면에 조형이 없음)이면 `BOTTOM`이다. 칸 기억에 남기지 않는다.
  - `test_picture_forces_bottom`: `picture == true`면 늘 `BOTTOM`이다.
  - `test_reset_forgets`
- [ ] **Step 2: 실패하는지 본다.** 클래스가 없다는 오류로 실패해야 한다.
- [ ] **Step 3: `TalkSlots`를 구현한다.** 위 규칙 그대로다. 기억은 `who → slot` 사전과 마지막으로 말한 사람이다.
- [ ] **Step 4: `DialogBox`를 두 칸으로 바꾼다.** 값은 설계 6절이다.
  - **두 칸**
    - 칸마다 얼굴, 이름, 본문을 따로 가진다.
    - 새 말이 뜨는 칸은 1.0 밝기다. 다른 칸에 남은 창은 0.7(`modulate`)이다.
    - 서술(`narrate`)과 그림(`show_picture`)이 있을 때는 다른 칸을 닫는다.
  - **여백**
    - 얼굴: `FACE_AT = (12, 8)`. 창 높이가 96이라 위아래 여백은 8로 둔다.
    - 이름: `NAME_AT = (92, 12)`
    - 본문: `BODY_AT = (92, 32)`
    - 본문 폭: `DialogLayout.MAX_WIDTH = 448 - 92 - 16 = 340`
    - 서술: `NARRATION_AT = (32, 18)`. 서술 폭도 같이 맞춘다.
  - **끝 표시:** 글자가 다 찍히면 창 오른쪽 아래(테두리에서 12px 안)에 ▼를 그린다. 장의 끝이면 □를 그린다. 16프레임 켜짐, 16프레임 꺼짐으로 깜빡인다. 색은 노랑(y)이다.
- [ ] **Step 5: `SceneView._say`를 바꾼다.**
  - 장면마다 `TalkSlots`를 하나 둔다. `load_scene`에서 `reset`한다.
  - `say` 명령의 `"box"` 키를 `override`로 넘긴다. 그림이 떠 있으면 `picture = dialog.has_picture()`다.
  - 대본이 끝나거나(`free`), 장면이 바뀔 때 `dialog.clear()`를 부른다.
- [ ] **Step 6: 시험을 더한다.**
  - `test_scene_talk.gd`
    - `test_two_speakers_use_both_boxes`: 두 사람이 번갈아 말하면 두 칸이 모두 보인다. 앞 칸의 `modulate`가 0.7이다.
    - `test_page_end_marker`: 다 찍힌 뒤 `finished_page()`가 참이다. 장의 끝에서 `last_page()`가 참이다.
  - `test_view_logic.gd` 등의 `DialogLayout` 시험
    - 새 폭 340에서 기존 대사 파일 모두가 3줄을 넘지 않는다.
    - 한 장에 들어가는 문단은 나누지 않는다.
- [ ] **Step 7: 전체 GDScript 시험을 돌린다.** 모두 통과해야 한다.
- [ ] **Step 8: 커밋한다.** `feat: 대화창 위아래 두 칸, 여백, 끝 표시`

### Task 3: 누가 말하는지

**Files:**
- Modify: `game/view/actor_sprite.gd`, `game/view/dialog_box.gd`, `game/view/scene_view.gd`, `tools/art/story_ui.py`(▼ 머리 표시와 꼬리 그림을 `story_ui.png`에 넣음), `game/tests/test_scene_talk.gd`

**Interfaces:**
- Produces:
  - `ActorSprite.hop() -> Signal`: 두 번 뛴다. 위로 2px, 4프레임 오르고 4프레임 내리기를 두 번 한다.
  - `ActorSprite.speaking: bool`: 참이면 머리 위에 ▼를 그린다.
  - `DialogBox.say(..., slot, tail_x: int = -1)`: `tail_x`는 장면 창 안에서 조형의 x다. -1이면 꼬리를 달지 않는다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_speaker_hops_then_talks`: 말하기 전 16프레임 동안 조형의 y가 -2까지 오르내린다. 그 뒤 글자가 찍힌다.
  - `test_marker_only_on_speaker`: 말하는 사람만 `speaking`이다. 다음 사람이 말하면 앞사람은 거짓이 된다.
  - `test_no_tail_without_figure`: 목소리와 화면 밖 조형은 `tail_x == -1`이다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
  - 꼬리는 8px 삼각형이다. 위 칸이면 창 아래 테두리에서 아래로, 아래 칸이면 위로 그린다. x는 `clamp(tail_x, 창 왼쪽+24, 창 오른쪽-24)`다.
  - 그림은 `story_ui.py`에서 16색으로 그린다.
- [ ] **Step 4: 그림을 내보내고 import한 뒤 전체 시험을 돌린다.**
- [ ] **Step 5: 스크린숏을 찍는다.** 궁 장면에서 두 칸에 꼬리, ▼가 보이는 순간을 찍어 Read로 확인한다.
- [ ] **Step 6: 커밋한다.** `feat: 말하는 조형이 뛰고, 머리 표시와 창 꼬리`

### Task 4: 마우스 표시(커서, 깜빡임, 이름표)

**Files:**
- Create: `game/rules/hover.gd`, `game/view/cursors.gd`(자동 로드 `Cursors` 또는 `Game` 안의 노드), `game/tests/test_hover.gd`
- Modify: `game/view/scene_view.gd`, `game/view/actor_sprite.gd`, `game/view/dialog_box.gd`, `game/autoload/game.gd`, `tools/art/story_ui.py`(커서 세 가지), `game/data/scenes/hanseong_town.json`, `hanseong_shop.json`, `chiyang_camp.json`(문과 출구에 `"name"`)

**Interfaces:**
- Produces:
  - `class_name Hover`
    - `static func at(view: SceneView, pos: Vector2) -> Dictionary`
    - 돌려주는 값: `{"kind": "actor"|"door"|"exit"|"", "name": String, "target": Object}`
    - 판정 순서: 인물 → 문·출구 그림과 칸 → 없음
  - `Cursors.set_kind(kind: String)`: `"arrow" | "hand" | "next"`
  - `ActorSprite.highlight: bool`: 8프레임마다 보통 그림과 밝은 테두리 그림을 번갈아 그린다
  - 소품(문 그림)에도 같은 깜빡임을 준다
- **데이터:** 문과 출구에 `"name"`을 둔다. 도구상 문은 「도구상」, 성문 출구는 「성문」, 실내 출구는 「나가기」, 진영 출구는 「나가기」다. 궁은 들어갈 수 없으니 이름표를 두지 않는다(설계 7.1).

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_hover.gd`
  - `test_actor_door_exit_floor`: 마을에서 주민 위, 도구상 문 그림 위, 성문 위, 빈 바닥 위, 막힌 칸 위마다 `kind`와 `name`이 맞다. 커서는 앞의 셋이 `"hand"`, 나머지 둘이 `"arrow"`다.
  - `test_moving_resident_keeps_hover`: 걷는 주민 위에 마우스를 둔 채 몇 프레임 지나도, 주민이 같은 칸 안에 있으면 그 주민을 가리킨다.
  - `test_no_hover_while_busy`: 대화 중, 상점이 열린 동안, 기능 메뉴가 열린 동안, 주인공이 걸어 들어가는 중에는 `kind == ""`이고 깜빡임이 없다. 대화 중에는 장이 다 찍혔을 때만 커서가 `"next"`다.
  - `test_cursor_follows_scale`: 창 배율을 2로 바꾸면 커서 그림이 2배로 다시 설정된다(`Cursors`가 쓴 마지막 크기를 본다).
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
  - **커서:** 커서 그림은 32×32 안의 16색 도트다(화살표, 손가락, 손가락+작은 ▼). `Input.set_custom_mouse_cursor`로 단다. 창 크기가 바뀌면(`get_tree().root.size_changed`) 지금 정수 배율만큼 Nearest로 키운 그림으로 다시 단다.
  - **이름표:** 조형이나 소품 머리 위 4px에 둔다. 검은(K) 바탕, 흰(w) 글자, 1px h 테두리다. 장면 창 밖으로 나가면 창 안으로 밀어 넣는다.
  - **커서 상태:** 대화창이 떠 있으면 커서는 `"next"`(장이 다 찍힘) 아니면 `"arrow"`다.
- [ ] **Step 4: 그림을 내보내고 import한 뒤 전체 시험을 돌린다.**
- [ ] **Step 5: 스크린숏을 찍는다.** 주민 위와 도구상 문 위에 마우스를 둔 화면이다. 커서는 스크린숏에 안 찍힐 수 있으니 이름표와 깜빡임을 본다.
- [ ] **Step 6: 커밋한다.** `feat: 마우스를 올린 인물과 건물에 깜빡임, 손가락 커서, 이름표`

### Task 5: 출구 화살표와 문 방향, 주민 속도, 하단 바

**Files:**
- Modify: `game/view/scene_view.gd`, `game/rules/wander.gd`, `game/view/frame_ui.gd`, `tools/art/story_ui.py`(출구 화살표 네 방향), `game/data/scenes/hanseong_town.json`, `hanseong_shop.json`, `chiyang_camp.json`, `game/tests/test_wander.gd`, `test_scene_view.gd`, `test_hud_logic.gd`
- Modify docs: `docs/superpowers/specs/2026-12-28-baekje-characters-design.md` 7절(장 제목: 설계 10절 후보를 「[제안]」으로 적고, 3장은 「붉은 깃발을 꺾어라」로 확정 표시), `docs/superpowers/specs/2026-12-29-story-scenes-prototype-design.md` 6.4·7.1·7.2·9절(「바뀜: 2026-12-30 설계」 표시)

**Interfaces:**
- **데이터:**
  - 문(`doors`)에 `"facing"`을 둔다. 값은 `"dl"|"dr"|"ul"|"ur"`이고, 문이 마을에서 보는 방향이다.
  - 실내 장면의 출구(`exits`)에 같은 `"facing"`을 둔다. 값은 출구가 실내에서 바깥으로 가리키는 방향이다.
  - 마을 성문 출구에도 `"facing"`을 둔다.
- Produces: `SceneView.exit_arrows() -> Array[Dictionary]`(`{"cell", "facing"}`, 그리는 화살표 목록, 시험용)
- 바뀌는 값
  - `Wander.REACH := 2`, `PAUSE_MIN := 60`, `PAUSE_MAX := 180`
  - 주민 걸음은 설정과 상관없이 「느림」(프레임당 (2,1)px)이다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_door_and_exit_face_alike`: 모든 장면 파일을 읽는다. 마을의 문 `facing`과, 그 문이 가는 실내 장면의 출구 `facing`이 같다.
  - `test_enter_and_leave_stand_right`
    - 들어가면 주인공은 출구 앞 칸에서 출구 반대쪽(안쪽)을 본다.
    - 나오면 문 앞 칸에서 문의 `facing` 쪽(바깥)을 본다.
  - `test_exit_arrows_shown`: 도구상 실내와 마을 성문에 화살표가 있다. 화살표 방향은 `facing`이다.
  - `test_wander.gd`
    - 쉼이 60~180이다.
    - 걸음은 1~2칸이다.
    - 보통·빠름 설정에서도 주민 한 칸 걷기가 느림과 같은 프레임 수다.
  - `test_band_fits_longest_chapter`
    - `FrameUi`의 띠 칸 폭이 글자 폭 + 좌우 12px다.
    - 「제3장 붉은 깃발을 꺾어라」와 가장 긴 후보 제목에서 건물 칸이 띠 안에 들어간다.
    - 게임 제목 칸은 남는 자리가 모자라면 빠진다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 데이터를 맞춘다.**
  - 도구상 문이 마을 그림에서 실제로 보는 방향을 그림(`iso_art.py`의 `shop_front`)에서 확인한다.
  - 실내 출구 칸과 벽을 그 방향 쪽 가장자리로 옮긴다. 예: 문이 남서를 보면 실내 출구는 왼쪽 아래 벽이다.
  - 나오는 칸 `at`도 함께 맞춘다.
  - 3장 모든 장면의 `"chapter"`를 「제3장 붉은 깃발을 꺾어라」로 바꾼다.
- [ ] **Step 4: 구현한다.**
  - **화살표:** 노랑, 16×16이다. 출구 칸 위 8px에 그리고 32프레임마다 깜빡인다. 시제품 2의 출구 표식은 뺀다.
  - **하단 바:** 칸 폭을 글자에 맞춘다.
- [ ] **Step 5: 그림을 내보내고 import한 뒤 전체 시험을 돌린다. 마을과 도구상 스크린숏을 찍는다.**
- [ ] **Step 6: 문서를 고친다.**
- [ ] **Step 7: 커밋한다.** `feat: 출구 화살표, 문과 출구 방향 맞추기, 느린 주민, 장 이름 칸` (문서는 따로 `docs:`)

### Task 6: 진행 표시, 한 번만 흐르는 대본, 그림과 함께 하는 대화

**Files:**
- Modify: `game/rules/game_state.gd`, `game/view/scene_view.gd`, `game/view/battle_view.gd`는 바꾸지 않는다(이긴 뒤 장면은 `battle` 명령의 `win`이 정함), `game/tests/test_game_state.gd`, `test_script.gd`, `test_scene_talk.gd`

**Interfaces:**
- Produces:
  - `GameState.flags: Array[String]`. `to_dict`/`from_dict`에 들어간다. 없으면 빈 목록이다. 문자열이 아닌 것이 섞이면 `from_dict`가 null을 돌려준다(기존 검사 방식).
  - 장면 JSON의 `"once": {"flag": String, "script": Array}`. 장면에 들어설 때 `flag`가 `flags`에 없으면 `script`를 먼저 흘린다. 끝나면 `flag`를 넣는다. 그다음 평소 `script`가 흐른다.
  - 새 대본 명령
    - `{"cmd": "picture", "image": String}`: 그림을 띄우고 둔다. 경로는 `res://assets/story/cut_N.png`다.
    - `{"cmd": "unpicture"}`: 그림을 내린다.
    - 그림이 떠 있는 동안 `say`는 아래 칸 하나만 쓴다(Task 2의 `picture` 인자). `KEEPS_PICTURE`에 `"say"`를 넣는다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_old_save_without_flags_loads`
  - `test_flags_round_trip`
  - `test_bad_flags_rejected`
  - `test_once_script_runs_once`: 마을에 두 번 들어가면 `once` 대본은 처음에만 흐른다.
  - `test_once_script_survives_save`: `once`가 끝난 뒤 저장하고 불러와 다시 들어가도 흐르지 않는다.
  - `test_picture_then_say_bottom`: `picture` 다음의 `say`는 아래 칸이다. 그림이 남아 있고, 위 칸은 비어 있다. `unpicture` 뒤에는 두 칸 규칙으로 돌아간다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
  - 자리 그림: Task 1의 `cut_N.png`가 이미 있으니 그것을 쓴다.
- [ ] **Step 4: 전체 시험을 돌린다.**
- [ ] **Step 5: 커밋한다.** `feat: 진행 표시와 한 번만 흐르는 대본, 컷씬 그림과 대화`

### Task 7: 3장 대사 초안(사용자 확인용)

**Files:**
- Create: `docs/story/chapter3-dialogue.md`

**Interfaces:**
- Produces: 장면 1~10(설계 4.1 표)의 대사 초안이다. 장면마다 아래를 담는다.
  - 머리에 「무엇을 납득시킬 것」 한 줄
  - 대사 표(`말하는 사람 | 듣는 사람 | 대사 | 칸 지정(있으면)`)
  - 고증 근거 표(`대사 번호 | 근거(『삼국사기』 백제본기 근초고왕 24년 등) | 사실/[각색]/[학설이 갈림]`)
- Task 9가 이 파일을 그대로 장면 JSON으로 옮긴다.

- [ ] **Step 1: 자료를 읽는다.**
  - `docs/superpowers/specs/2026-12-28-baekje-characters-design.md`의 인물 표, 3장, 말투 규칙
  - 지금 장면 파일의 대사 28줄
  - 설계 4절
- [ ] **Step 2: 쓴다.**
  - 장면마다 10~30줄이다. 모두 합쳐 150~200줄이다. 한 사람이 세 말 넘게 잇지 않는다.
  - 장면 4(한성 마을): 「처음 들어설 때 피난민이 성문으로 들어오는 대본(once)」과 고를 수 있는 주민 대화를 나눠 쓴다.
  - 장면 2·7·9(적 쪽)는 고구려 사람의 시각에서 쓴다. 고국원왕을 악당으로 만들지 않는다. 그림 2·4(`picture`)가 언제 뜨고 내리는지 적는다.
  - 서막(장면 1)은 그림 1 위에서 사관의 서술로 시작한다.
  - 장면 6(사기의 귀순)은 그림 3을 띄우고 시작한다. 그림을 내린 뒤 진영에서 대화를 잇는다.
  - 기존 확정 대사(「벤 적의 머리만 오천이 넘습니다」, 「태자, 숨이 찬 모양이구나」, 사기의 붉은 깃발 대사, 승리 조건 문구)는 살린다.
- [ ] **Step 3: 자체 점검을 한다.**
  - 국역문을 옮긴 문장이 없는지 본다.
  - 사극의 창작 설정이 없는지 본다.
  - 각 장면의 「납득시킬 것」이 대화에서 오가는지 본다.
- [ ] **Step 4: 커밋한다.** `docs: 3장 대사 초안`
- **사용자 확인:** 이 초안은 사용자가 확정한다(설계 11절). 컨트롤러가 사용자에게 보이고, 확정본을 기다리는 동안 Task 8, 10, 11을 먼저 한다. Task 9는 확정본으로 한다.

### Task 8: 군막 실내와 새 인물 그림

**Files:**
- Modify: `tools/art/iso_art.py`(천막 바닥 칸 `tent`, 소품 `tent_wall_l`, `tent_wall_r`, `banner_stand_red`, `brazier`, `map_table`), `tools/art/faces.py`, `tools/art/people.py`(명림우, 진정, 피난민 남·여), `tools/art/test_art.py`, `game/view/scene_view.gd`(`WALKABLE`/`INDOOR`에 `"tent"`)

**Interfaces:**
- Produces
  - 바닥 키 `"tent"`: 걸을 수 있고 실내다.
  - 소품 키는 위 이름 그대로다.
  - 얼굴 키 `myeongrimu`, `jinjeong`, `refugee_m`, `refugee_f`(64×80)
  - 조형 키 같은 이름(24×32, 네 방향 × 걷기 2프레임)
- 인물 설정은 `2026-12-28-baekje-characters-design.md`를 따른다.
  - 명림우: 고구려 붉은 깃발 정예의 장수, 비늘갑옷
  - 진정: 백제 귀족, 공을 부풀리는 사람
  - 피난민: 해진 옷에 봇짐
- 시제품 2의 그림 규칙을 따른다: 얼굴은 작게, 배는 들이고, 다리는 살짝 길게(기획 기록 46번).

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_art.py`: 새 키가 각 시트 JSON에 있다. 얼굴에 투명 구멍이 없다(기존 flood-fill 시험 대상에 더함).
  - GDScript: `test_tent_is_walkable_indoor`
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 그린다.** 천막은 고구려풍이다. 짐승 가죽 색 천, 나무 기둥, 붉은 깃발이다.
- [ ] **Step 4: 내보내고 import한 뒤 시험 둘을 돌린다.**
- [ ] **Step 5: 새 그림을 확대해 Read로 본다.** 경로를 보고서에 적는다.
- [ ] **Step 6: 커밋한다.** `art: 고구려 군막, 명림우·진정·피난민`

### Task 9: 3장 장면 데이터(확정 대사로)

**Files:**
- Create: `game/data/scenes/goguryeo_camp.json`, `goguryeo_front.json`, `goguryeo_retreat.json`
- Modify: `game/data/scenes/prologue.json`, `hanseong_palace.json`, `hanseong_town.json`(once), `chiyang_camp.json`, `chiyang_after.json`, `game/tests/test_scene_chain.gd`

**Interfaces:**
- Consumes
  - 확정된 `docs/story/chapter3-dialogue.md`
  - Task 6의 `once`, `picture`, `unpicture`, `flags`
  - Task 8의 그림 키
  - Task 2의 `"box"`
- **장면 사슬:** prologue → goguryeo_camp → hanseong_palace → hanseong_town(⇄ hanseong_shop) → world → chiyang_camp → goguryeo_front → 전투 `{"cmd": "battle", "map": "chiyang", "win": "goguryeo_retreat"}` → goguryeo_retreat → chiyang_after → ending
- **적 쪽 장면:** 대본만 흐르고 `free`가 없다. 끝은 `goto`다.
  - `goguryeo_camp`, `goguryeo_front`: 천막 실내 장면이다. 크기는 12×10 안팎, 바닥은 `tent`다.
  - `goguryeo_retreat`: 그림 4와 서술·대화만 있다. 장면 지도는 최소한(빈 바닥 한 칸, 주인공 없음)으로 둔다. 그것이 지금 `SceneView`에서 안 되면 `prologue`와 같은 방식을 쓴다.

- [ ] **Step 1: 실패하는 시험을 쓴다.** `test_scene_chain.gd`를 늘린다.
  - 처음부터 위 순서로 끝 화면까지 닿는다(전투는 기존처럼 이긴 것으로 건너뜀).
  - 패배로 다시 하기를 고르면 goguryeo_retreat를 지나지 않는다.
  - 모든 3장 장면의 `chapter`가 같다.
  - 모든 `say`의 `who`가 그 장면의 인물이거나, 알려진 목소리다.
  - 모든 `picture`의 그림 파일이 있다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 확정 대사를 옮긴다.** 문장은 한 글자도 바꾸지 않는다. 3줄을 넘는 말은 `DialogLayout`이 나눈다.
- [ ] **Step 4: 전체 시험을 돌린다.** 장면마다 스크린숏을 한 장씩 찍어 Read로 확인한다(대화 두 칸, 그림 장면).
- [ ] **Step 5: 커밋한다.** `feat: 3장 장면 10개와 대사`

### Task 10: 구역별 도시 지도 데이터와 그림

**Files:**
- Create: `game/data/world/han.json`(지도 1), `game/data/world/southeast.json`(지도 2)
- Delete(→ 옮김): `game/data/world.json`. 이 작업이 낸 파일이니 지워도 된다.
- Modify: `game/rules/world_map.gd`, `tools/art/world_art.py`, `tools/art/export.py`, `tools/art/test_art.py`, `game/tests/test_world_map.gd`
- Out: `game/assets/story/world_han.png`, `world_han_dark_.png`, `world_southeast.png`, `world_southeast_dark_.png`. 옛 `world.png`, `world_dark_.png`는 내보내기에서 빼고 지운다.

**Interfaces:**
- Produces
  - `WorldMap.load(json)`의 형식은 그대로 두고 키를 더한다. `"id"`, `"bounds": [lon0, lat0, lon1, lat1]`, `"territories"`의 각 영토에 `"nation"`, `"kind": "own"|"enemy"|"neutral"|"friend"`, `"label_at": [x, y]`다.
  - `static func map_of(city: String) -> String`: 도시가 있는 지도 id를 돌려준다. 모르면 `"han"`이다.
  - 좌표는 그림 픽셀이다. 경도와 위도에서 바꾸는 식은 지도마다 `bounds`와 그림 크기로 정한다.
- **지도 1 `han`**
  - 범위: 경도 125.6~128.4, 위도 36.2~38.7
  - 도시: 한성(송파), 치양(배천, [학설이 갈림]), 수곡성(신계, [학설이 갈림])
  - 영토: 백제(own), 고구려(enemy)
  - 그림 크기는 장면 창보다 조금 크게 잡는다(예: 576×512). 축척은 시제품 2의 약 3배다.
- **지도 2 `southeast`**
  - 범위: 경주·울산 중심, 대략 경도 128.0~129.6, 위도 35.0~36.4
  - 도시: 금성(경주). 범위에 들면 금관도 넣는다.
  - 영토: 신라(neutral). 가야(friend)는 범위에 들면 넣는다.
- 길과 해안선의 선분은 가로, 세로, 45도, 2:1만 쓴다(기존 `road_ok`).
- **영토 그림**
  - 경계: 굵은 점선(2px, 4px 켜짐, 4px 꺼짐)
  - 영토 안쪽 디더링: 백제 n, 고구려 r, 신라 y로, 4×4 칸에 한 점 꼴
  - 나라 이름: 큰 글자(16px)로 `label_at`에 쓴다
  - 적 영토: `_dark_` 그림으로 0.7이다

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_world_map.gd`
    - `test_cities_inside_bounds`: 두 지도의 도시가 모두 그림 범위 안에 있다.
    - `test_territories_closed`: 영토 다각형이 닫혀 있고, 점이 셋 이상이다.
    - `test_open_cities_only_on_han`: 갈 수 있는 도시(3장)는 지도 1에만 있다.
    - `test_map_of`: 각 도시가 맞는 지도를 돌려준다. 모르는 도시는 `"han"`이다.
    - `test_roads_straight`
  - `test_art.py`: 네 그림의 크기와 팔레트, `_dark_`는 0.7 색만, 결정성
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 데이터와 그림을 만든다.**
  - 해안선과 강(한강, 임진강, 예성강, 금강 상류)은 대략적인 좌표로 손수 적는다.
  - 369년 경계는 [대략, 학설이 갈림]이다. 데이터 파일 머리의 `"note"`에 적는다.
- [ ] **Step 4: 내보내고 import한 뒤 시험 둘을 돌린다.**
- [ ] **Step 5: 두 지도를 Read로 본다.** 영토가 또렷한지 본다.
- [ ] **Step 6: 커밋한다.** `feat: 구역별 도시 지도 두 장과 나라 영토`

### Task 11: 도시 지도 화면을 여러 지도로

**Files:**
- Modify: `game/view/world_view.gd`, `game/tests/test_world_view.gd`, `game/tests/test_final_fixes.gd`(옛 `world.json` 경로를 쓰는 시험이 있으면 맞춤)

**Interfaces:**
- Consumes: Task 10의 `WorldMap.map_of`, 지도 JSON과 그림, Task 4의 `Hover`/`Cursors`(커서와 깜빡임)
- Produces: `WorldView.map_id: String`. `_ready`에서 `WorldMap.map_of(Game.state.city)`로 정한다.

- [ ] **Step 1: 실패하는 시험을 쓴다.**
  - `test_opens_map_of_city`: 한성에서 열면 `han` 지도다. 시험에서 도시를 금성으로 두면 `southeast` 지도다.
  - `test_city_hover`: 갈 수 있는 도시 위에서는 커서가 손가락이고, 성 그림이 깜빡이며, 이름이 노랗다. 갈 수 없는 도시와 빈 땅에서는 화살표다.
  - 기존 지도 시험(성문 도착, 모르는 도시는 한성으로, 막힘 소리)이 새 지도에서도 통과한다.
- [ ] **Step 2: 실패하는지 본다.**
- [ ] **Step 3: 구현한다.**
  - 그림과 데이터를 `map_id`로 고른다.
  - 걷기 속도는 지금대로 둔다. 「너무 빠름」은 사용자가 정할 일 나번이고, 이번 범위 밖이다.
- [ ] **Step 4: 전체 시험을 돌린다. 지도 1 스크린숏을 찍는다.**
- [ ] **Step 5: 커밋한다.** `feat: 도시 지도가 도시의 구역 지도를 연다`

### Task 12: 일곱 역할 검토와 사용자 확인 목록

**Files:** 없음(고칠 것이 나오면 해당 파일)

- [ ] **Step 1: 일곱 역할이 한 번씩 검토한다.** 역할은 `.claude/agents/`의 history-checker, eiketsuden-fidelity, retro-style, copyright-checker, story-consistency, balance-feel, first-time-player다.
  - copyright-checker: `tools/art/src/cutscene_*.txt`와 생성 원본을 본다.
  - history-checker: 늘어난 대사와 지도 경계를 본다.
- [ ] **Step 2: 결과를 나눈다.** 「지금 고칠 것」은 고치고 커밋한다. 「사용자가 정할 것」은 목록으로 남긴다.
- [ ] **Step 3: 사용자 확인 목록을 만든다.**
  - 대화 두 칸의 흐름
  - 말하는 사람 표시
  - 끝 표시와 「다음」 커서
  - 마우스 표시
  - 출구 화살표와 문 방향
  - 주민 속도
  - 컷씬 4장
  - 적 쪽 장면 셋(많은지)
  - 지도 1의 영토
  - 하단 바
- [ ] **Step 4: 전체 시험 두 벌을 돌린다.** 둘 다 통과해야 한다.

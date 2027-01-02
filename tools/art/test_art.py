# 그림 산출물 검사. 먼저 python tools/art/export.py 를 돌린다.
import json
from pathlib import Path

import pytest
from PIL import Image

import check_palette
from palette import DIM, MIX

ASSETS = Path(__file__).resolve().parents[2] / "game" / "assets"
ROWS = ["baekje_lord", "baekje_cavalry", "baekje_foot", "baekje_archer", "baekje_scholar", "baekje_flag",
        "goguryeo_cavalry", "goguryeo_horse_archer", "goguryeo_foot", "goguryeo_tiger", "goguryeo_flag", "mahan_archer", "gaya_foot"]


def load(name):
    return Image.open(ASSETS / name).convert("RGBA")


def cell(sheet, row, col):
    return sheet.crop((col * 32, row * 32, col * 32 + 32, row * 32 + 32))


STORY_PNGS = ["tiles", "props", "people", "faces", "cities", "cities_dim_", "story_ui", "art_chiyang",
              "cut_1", "cut_2", "cut_3", "cut_4",
              "world_han", "world_han_dark_", "world_southeast", "world_southeast_dark_"]


def test_all_assets_in_palette():
    assert len([p for p in ASSETS.rglob("*.png")]) == 7 + len(STORY_PNGS)
    assert {p.stem for p in (ASSETS / "story").glob("*.png")} == set(STORY_PNGS)
    assert check_palette.check(ASSETS) == []


def test_check_palette_reports_file_and_position(tmp_path, capsys):
    im = Image.new("RGBA", (4, 4))
    im.putpixel((2, 1), (1, 2, 3, 255))
    im.save(tmp_path / "bad.png")
    assert check_palette.main(tmp_path) == 1
    assert "bad.png:2,1" in capsys.readouterr().out


def test_units_sheet_layout():
    index = json.loads((ASSETS / "units.json").read_text(encoding="utf-8"))
    assert index == {name: i for i, name in enumerate(ROWS)}
    sheet = load("units.png")
    assert sheet.size == (128, 32 * len(ROWS))
    for row in range(len(ROWS)):
        for col in range(4):
            assert cell(sheet, row, col).getbbox(), (ROWS[row], col)


def test_left_is_redrawn_not_flipped():
    sheet = load("units.png")
    row = ROWS.index("baekje_foot")
    right, left = cell(sheet, row, 0), cell(sheet, row, 2)
    assert left.tobytes() != right.transpose(Image.Transpose.FLIP_LEFT_RIGHT).tobytes()
    # w는 옷과 투구의 밝은 면에도 쓰이므로, 창날이 있는 위쪽 바깥 8칸만 센다
    white = MIX["w"] + (255,)

    def blade(im, x0):
        return sum(im.getpixel((x, y)) == white for y in range(16) for x in range(x0, x0 + 8))

    assert blade(left, 0) > blade(left, 24)
    assert blade(right, 24) > blade(right, 0)


def test_dim_sheet_uses_dim_map():
    sheet, dim = load("units.png"), load("units_dim.png")
    assert dim.size == sheet.size
    table = {MIX[a] + (255,): MIX[b] + (255,) for a, b in DIM.items()}
    for y in range(sheet.height):
        for x in range(sheet.width):
            p = sheet.getpixel((x, y))
            assert dim.getpixel((x, y)) == (table[p] if p[3] else p), (x, y)


def test_map_size():
    for f in (0, 1):
        assert load(f"maps/chiyang_{f}.png").size == (768, 512)


def test_dark_map():
    table = {c + (255,): tuple(round(v * 0.7) for v in c) + (255,) for c in MIX.values()}
    for f in (0, 1):
        light, dark = load(f"maps/chiyang_{f}.png"), load(f"maps/chiyang_dark_{f}.png")
        assert dark.size == light.size
        assert set(dark.get_flattened_data()) <= set(table.values())
        assert list(dark.get_flattened_data()) == [table[p] for p in light.get_flattened_data()]


def test_dark_colours_only_pass_in_dark_maps(tmp_path):
    dim = tuple(round(v * 0.7) for v in MIX["l"]) + (255,)
    Image.new("RGBA", (1, 1), dim).save(tmp_path / "map_dark_0.png")
    assert check_palette.check(tmp_path) == []
    Image.new("RGBA", (1, 1), dim).save(tmp_path / "map_0.png")
    assert [p.name for p, *_ in check_palette.check(tmp_path)] == ["map_0.png"]


def test_ui_layout():
    ui = json.loads((ASSETS / "ui.json").read_text(encoding="utf-8"))
    sheet = load("ui.png")
    assert "cursor" not in ui and "blocked" not in ui and "range" not in ui
    assert sheet.size == (264, 48)
    assert sheet.crop((64, 0, 88, 24)).getbbox()
    assert ui["window"] == {"rect": [64, 0, 24, 24], "slice": 8}
    assert ui["frame_rich"] == {"rect": [184, 0, 48, 48], "slice": 16}
    assert ui["frame_thin"] == {"rect": [232, 0, 32, 32], "slice": 8}


def test_frame_rich():
    """밖에서부터 K 1px, 뇌문 띠 4px(R·Y), Y 1px. 가운데는 N, 네 모서리는 서로 거울상"""
    x, y, w, h = json.loads((ASSETS / "ui.json").read_text(encoding="utf-8"))["frame_rich"]["rect"]
    im = load("ui.png").crop((x, y, x + w, y + h))
    assert im.size == (48, 48)
    c = {k: MIX[k] + (255,) for k in MIX}
    assert set(im.get_flattened_data()) <= set(c.values())
    assert im.getpixel((0, 24)) == c["K"] and im.getpixel((5, 24)) == c["y"] and im.getpixel((24, 24)) == c["N"]
    assert {im.getpixel((i, 24)) for i in range(1, 5)} <= {c["R"], c["y"]}
    corner = im.crop((0, 0, 16, 16))
    lr, tb = Image.Transpose.FLIP_LEFT_RIGHT, Image.Transpose.FLIP_TOP_BOTTOM
    assert im.crop((32, 0, 48, 16)).tobytes() == corner.transpose(lr).tobytes()
    assert im.crop((0, 32, 16, 48)).tobytes() == corner.transpose(tb).tobytes()
    assert im.crop((32, 32, 48, 48)).tobytes() == corner.transpose(lr).transpose(tb).tobytes()
    assert all(corner.getpixel((i, j)) == c["N"] for i in range(6, 16) for j in range(6, 16))
    # 위쪽 막대(높이 30)는 세로 조각을 15로 쓴다: 15번째 줄과 칸은 곧은 변과 같다
    assert [im.getpixel((i, 15)) for i in range(16)] == [im.getpixel((i, 24)) for i in range(16)]


def test_frame_thin():
    """frame_rich의 얇은 판: 밖에서부터 K 1px, 뇌문 띠 3px(R·y), 안은 N"""
    ui = json.loads((ASSETS / "ui.json").read_text(encoding="utf-8"))
    sheet = load("ui.png")
    cuts = {}
    for name in ("frame_thin", "frame_rich"):
        x, y, w, h = ui[name]["rect"]
        cuts[name] = sheet.crop((x, y, x + w, y + h))
    thin = cuts["frame_thin"]
    c = {k: MIX[k] + (255,) for k in MIX}
    assert set(thin.get_flattened_data()) <= set(c.values())
    assert thin.getpixel((0, 16)) == c["K"]
    assert {thin.getpixel((i, j)) for i in range(1, 4) for j in range(8, 24)} == {c["R"], c["y"]}
    depth = {name: next(i for i in range(16) if all(im.getpixel((j, im.height // 2)) == c["N"] for j in range(i, 16)))
             for name, im in cuts.items()}
    assert depth["frame_thin"] == 4 < depth["frame_rich"] == 6
    lr, tb = Image.Transpose.FLIP_LEFT_RIGHT, Image.Transpose.FLIP_TOP_BOTTOM
    assert thin.tobytes() == thin.transpose(lr).tobytes() == thin.transpose(tb).tobytes()


def test_arrows_in_ui():
    ui = json.loads((ASSETS / "ui.json").read_text(encoding="utf-8"))
    sheet = load("ui.png")
    assert list(ui["arrow"]) == ["left", "right", "up", "down"]
    allowed = {c + (255,) for c in MIX.values()}
    for x, y, w, h in ui["arrow"].values():
        assert (w, h) == (16, 16)
        cut = sheet.crop((x, y, x + w, y + h))
        assert cut.getbbox()
        assert all(p[3] == 0 or p in allowed for p in cut.get_flattened_data())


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


STORY = ASSETS / "story"
PEOPLE = "geunchogo geungusu makgohae goheung sagi sagwan merchant old_soldier man woman elder child soldier myeongrimu jinjeong refugee_m refugee_f gogugwon goguryeo_soldier aji mongnageunja geochil haeru sao gukji".split()
SEATED = ["geunchogo_seated", "gogugwon_seated"]
FACES = ("geunchogo geungusu makgohae goheung sagi sagwan merchant old_soldier man woman elder child gogugwon goguryeo_soldier myeongrimu jinjeong refugee_m refugee_f "
         "aji mongnageunja geochil haeru sao gukji goguryeo_cavalry goguryeo_horse_archer goguryeo_foot goguryeo_tiger goguryeo_flag").split()
TILES = "dirt yard grass field wood mat tent tent_inside".split()
PROPS = ("pillar dais daebed curtain screen lamp banner choga pit_house office earth_wall mud_wall gate fence well jar jars_row tree pine "
         "shop_front shelf chest cloth iron_bars counter tent stockade "
         "tent_wall_l tent_wall_r banner_stand_red brazier map_table chair "
         "tent_inside_wall_l tent_inside_wall_r tent_inside_wall_red_l tent_inside_wall_red_r").split()


def story_json(name):
    return json.loads((STORY / f"{name}.json").read_text("utf-8"))


def test_story_sheets_list_every_name():
    assert set(story_json("people")) == set(PEOPLE + SEATED)
    assert set(story_json("faces")) == set(FACES)
    props = story_json("props")
    for name in "choga pit_house office earth_wall gate jar well shop_front tent daebed lamp".split():
        assert props[name]["footprint"], name


def test_no_stone_wall_or_late_folk_props():
    assert not {"stone_wall", "jangdokdae", "sotdae", "candle", "throne"} & set(story_json("props"))


MAPS = ["han", "southeast"]


def map_json(name):
    return json.loads((ASSETS.parent / "data" / "world" / f"{name}.json").read_text("utf-8"))


@pytest.mark.parametrize("name", MAPS)
def test_world_map_size_and_bounds(name):
    import world_art
    data = map_json(name)
    assert data["id"] == name
    assert load(f"story/world_{name}.png").size == load(f"story/world_{name}_dark_.png").size == tuple(data["size"]) == (576, 512)
    assert data["bounds"] == world_art.MAPS[name]["bounds"]


@pytest.mark.parametrize("name", MAPS)
def test_world_dark_is_world_at_0_7(name):
    table = {c + (255,): tuple(round(v * 0.7) for v in c) + (255,) for c in MIX.values()}
    light, dark = load(f"story/world_{name}.png"), load(f"story/world_{name}_dark_.png")
    assert list(dark.get_flattened_data()) == [table[p] for p in light.get_flattened_data()]


def test_tiles_sheet():
    index = story_json("tiles")
    assert set(TILES) <= set(index)
    sheet = load("story/tiles.png")
    assert sheet.height == 16 and sheet.width == 32 * len(index)
    for name, i in index.items():
        cut = sheet.crop((i * 32, 0, i * 32 + 32, 16))
        assert cut.getbbox(), name
        if name in TILES:  # full diamond: every pixel inside, none outside
            import iso_art
            for y in range(16):
                for x in range(32):
                    assert bool(cut.getpixel((x, y))[3]) == iso_art.inside(x, y), (name, x, y)


def test_people_sheet():
    index = story_json("people")
    sheet = load("story/people.png")
    assert sheet.size == (24 * 8, 32 * len(PEOPLE + SEATED))
    assert sorted(index.values()) == list(range(len(PEOPLE + SEATED)))
    for name, row in index.items():
        if name in SEATED:
            continue
        cells = [sheet.crop((c * 24, row * 32, c * 24 + 24, row * 32 + 32)) for c in range(8)]
        assert all(c.getbbox() for c in cells), name
        assert len({c.tobytes() for c in cells}) == 8, name  # every direction and frame is its own drawing
        flipped = cells[0].transpose(Image.Transpose.FLIP_LEFT_RIGHT).tobytes()
        assert cells[2].tobytes() != flipped, name


def test_faces_sheet():
    index = story_json("faces")
    sheet = load("story/faces.png")
    assert sheet.size == (64 * len(FACES), 80)
    assert sorted(index.values()) == list(range(len(FACES)))
    cuts = {n: sheet.crop((i * 64, 0, i * 64 + 64, 80)).tobytes() for n, i in index.items()}
    assert len(set(cuts.values())) == len(FACES)


def test_face_numbers_keep_their_order():
    """faces.json의 번호는 FACES 순서 그대로다: 기존 키는 안 바뀌고 새 얼굴은 뒤에 붙는다"""
    assert story_json("faces") == {n: i for i, n in enumerate(FACES)}


def test_goguryeo_class_faces_differ_in_silhouette():
    """고구려 병종 얼굴은 색이 같으므로 머리 쪽 윤곽으로 구별된다"""
    index = story_json("faces")
    sheet = load("story/faces.png")
    names = ["goguryeo_soldier"] + [n for n in FACES if n.startswith("goguryeo_") and n != "goguryeo_soldier"]
    heads = [sheet.crop((index[n] * 64, 0, index[n] * 64 + 64, 30)).getchannel("A") for n in names]
    for i, a in enumerate(heads):
        for j in range(i + 1, len(heads)):
            assert sum(p != q for p, q in zip(a.get_flattened_data(), heads[j].get_flattened_data())) > 60, (names[i], names[j])


def test_old_faces_are_unchanged():
    """앞의 얼굴 18장은 8f1bd9d의 faces.png와 픽셀이 같다"""
    import hashlib
    old = load("story/faces.png").crop((0, 0, 64 * 18, 80)).convert("RGBA")
    assert hashlib.sha256(old.tobytes()).hexdigest() == "73c295a6d0d7539690625c3be3e349fe67135ec75d1e26a2e9cb5e5751f2f37a"


def test_props_layout():
    props = story_json("props")
    assert set(PROPS) <= set(props)
    sheet = load("story/props.png")
    for name, p in props.items():
        x, y, w, h = p["rect"]
        assert x + w <= sheet.width and y + h <= sheet.height, name
        assert sheet.crop((x, y, x + w, y + h)).getbbox(), name
        ax, ay = p["anchor"]
        assert 0 <= ax < w and 0 <= ay < h, name
        assert [0, 0] in p["footprint"], name
        # one part per footprint cell; drawn in depth order the parts rebuild the whole prop
        assert sorted(q["cell"] for q in p["parts"]) == sorted(p["footprint"]), name
        whole = Image.new("RGBA", (w, h))
        for q in sorted(p["parts"], key=lambda q: (q["cell"][0] + q["cell"][1], q["cell"][0])):
            px, py, pw, ph = q["rect"]
            cx, cy = q["cell"]
            at = (ax + (cx - cy) * 16 - q["anchor"][0], ay + (cx + cy) * 8 - q["anchor"][1])
            whole.alpha_composite(sheet.crop((px, py, px + pw, py + ph)), at)
        assert whole.tobytes() == sheet.crop((x, y, x + w, y + h)).tobytes(), name


def test_long_walls_are_one_cell_pieces():
    props = story_json("props")
    for name in ("earth_wall earth_wall_y earth_wall_corner mud_wall mud_wall_y fence fence_y stockade stockade_y curtain curtain_y tent_wall_l tent_wall_r "
                 "tent_inside_wall_l tent_inside_wall_r tent_inside_wall_red_l tent_inside_wall_red_r").split():
        assert props[name]["footprint"] == [[0, 0]], name


def test_story_ui_layout():
    ui = story_json("story_ui")
    sheet = load("story/story_ui.png")
    assert ui["dialog"][2:] == [448, 108]
    for name in "dialog title exit_dl exit_dr exit_ul exit_ur".split():
        x, y, w, h = ui[name]
        assert sheet.crop((x, y, x + w, y + h)).getbbox(), name
    for name in "exit_dl exit_dr exit_ul exit_ur".split():
        x, y, w, h = ui[name]
        assert (w, h) == (16, 16) and x + w <= sheet.width and y + h <= sheet.height, name
    assert ui["tail_down"][3] == ui["tail_up"][3] == 16  # 테두리 두께 8줄의 곧은 목과 8픽셀 삼각형
    for name in "marker tail_down tail_up".split():
        x, y, w, h = ui[name]
        assert sheet.crop((x, y, x + w, y + h)).getbbox(), name


def test_marker_has_black_outline():
    """말하는 표시의 속(노랑)은 대각선까지 검정에 둘러싸인다"""
    x, y, w, h = story_json("story_ui")["marker"]
    im = load("story/story_ui.png").crop((x, y, x + w, y + h))
    black = MIX["K"] + (255,)
    clear = lambda i, j: not (0 <= i < w and 0 <= j < h) or im.getpixel((i, j))[3] == 0
    for j in range(h):
        for i in range(w):
            if not clear(i, j) and any(clear(i + a, j + b) for a in (-1, 0, 1) for b in (-1, 0, 1)):
                assert im.getpixel((i, j)) == black, (i, j)


def test_cursors():
    ui, sheet = story_json("story_ui"), load("story/story_ui.png")
    for name in "cursor_arrow cursor_hand cursor_next".split():
        x, y, w, h = ui[name]
        assert (w, h) == (32, 32) and y + h <= sheet.height and x + w <= sheet.width, name
        assert sheet.crop((x, y, x + w, y + h)).getbbox(), name


def test_dialog_band_is_thin():
    import story_ui
    assert story_ui.BAND == 7


def test_cities_sheets():
    bright, dim = load("story/cities.png"), load("story/cities_dim_.png")
    assert bright.size == (32, 16) and dim.size == (16, 16)
    table = {c + (255,): tuple(round(v * 0.4) for v in c) + (255,) for c in MIX.values()}
    plain = bright.crop((0, 0, 16, 16))
    assert list(dim.get_flattened_data()) == [table.get(p, p) for p in plain.get_flattened_data()]
    ringed = bright.crop((16, 0, 32, 16))
    assert MIX["y"] + (255,) in ringed.get_flattened_data()


def test_illustration_fits():
    w, h = load("story/art_chiyang.png").size
    assert w <= 416 and h <= 224


@pytest.mark.parametrize("name", MAPS)
def test_territories_are_land_and_match_art(name):
    import world_art
    from PIL import ImageDraw
    land = world_art.land_mask(name)
    w, h = land.size
    for t in map_json(name)["territories"]:
        assert t["polygon"] == world_art.territory(name, t["nation"]), t["nation"]
        area = Image.new("1", (w, h))
        ImageDraw.Draw(area).polygon([tuple(p) for p in t["polygon"]], fill=1)
        inside = [(x, y) for y in range(h) for x in range(w) if area.getpixel((x, y))]
        sea = sum(1 for x, y in inside if not land.getpixel((x, y)))
        assert inside and sea <= len(inside) * 0.01, (t["nation"], sea, len(inside))


@pytest.mark.parametrize("name", MAPS)
def test_territories_do_not_overlap(name):
    from PIL import ImageChops, ImageDraw
    inner = []  # 테두리 1px를 뺀 안쪽
    for t in map_json(name)["territories"]:
        area = Image.new("1", tuple(map_json(name)["size"]))
        ImageDraw.Draw(area).polygon([tuple(p) for p in t["polygon"]], fill=1, outline=0)
        inner.append(area)
    for i, a in enumerate(inner):
        for b in inner[i + 1:]:
            assert ImageChops.logical_and(a, b).getbbox() is None


def test_mud_wall_is_low():
    props = story_json("props")
    assert props["mud_wall"]["rect"][3] < props["earth_wall"]["rect"][3] - 12


DIGEST = """
import hashlib, sys
sys.path.insert(0, sys.argv[1])
import export, iso_art, story_ui, world_art
ims = [export.props_sheet()[0], iso_art.tile_sheet()[0], export.people_sheet()[0], export.faces_sheet()[0],
       story_ui.sheet()[0], story_ui.chiyang_art(), world_art.world("han"), world_art.world("southeast")]
print(hashlib.sha256(b"".join(im.tobytes() for im in ims)).hexdigest())
"""


def test_story_art_is_deterministic_and_committed(tmp_path):
    """다른 PYTHONHASHSEED 두 번에서 같은 그림이 나오고, 그것이 game/assets/story의 그림과 같다"""
    import hashlib, os, subprocess, sys
    art = str(Path(__file__).resolve().parent)
    runs = {subprocess.run([sys.executable, "-c", DIGEST, art], env=os.environ | {"PYTHONHASHSEED": seed},
                           capture_output=True, text=True, check=True).stdout for seed in ("1", "2")}
    assert len(runs) == 1
    files = ["props", "tiles", "people", "faces", "story_ui", "art_chiyang", "world_han", "world_southeast"]
    saved = hashlib.sha256(b"".join(load(f"story/{n}.png").tobytes() for n in files)).hexdigest()
    assert runs.pop().strip() == saved


def test_faces_have_no_enclosed_holes():
    """얼굴 칸의 테두리에서 투명을 채워 나가면 안쪽에 남는 투명 픽셀이 없다(대화창 바탕이 구멍으로 비치지 않는다)"""
    index = story_json("faces")
    sheet = load("story/faces.png")
    for name, i in index.items():
        cut = sheet.crop((i * 64, 0, i * 64 + 64, 80)); px = cut.load()
        clear = {(x, y) for y in range(80) for x in range(64) if px[x, y][3] == 0}
        todo = [p for p in clear if p[0] in (0, 63) or p[1] in (0, 79)]; seen = set(todo)
        while todo:
            x, y = todo.pop()
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q in clear and q not in seen: seen.add(q); todo.append(q)
        assert clear == seen, (name, sorted(clear - seen))


def test_field_does_not_read_as_a_path():
    """A blocked field is a crop field: mostly leaves and shadow, none of the paths' tans."""
    index = story_json("tiles")
    i = index["field"]
    px = [p[:3] for p in load("story/tiles.png").crop((i * 32, 0, i * 32 + 32, 16)).get_flattened_data() if p[3]]
    assert sum(p in (MIX["g"], MIX["l"], MIX["G"]) for p in px) > len(px) / 2
    assert not any(p in (MIX["s"], MIX["b"], MIX["h"]) for p in px)


CUT_DIGEST = """
import hashlib, sys
sys.path.insert(0, sys.argv[1])
import cutscene
print(hashlib.sha256(b"".join(cutscene.convert(**c).tobytes() for c in cutscene.CUTS.values())).hexdigest())
"""


def test_cutscenes():
    """네 장이 416×224의 16색이고, 다른 PYTHONHASHSEED 두 번에서 같으며 game/assets/story의 그림과 같다"""
    import hashlib, os, subprocess, sys
    import cutscene
    assert list(cutscene.CUTS) == [1, 2, 3, 4]
    cuts = [load(f"story/cut_{n}.png") for n in cutscene.CUTS]
    assert [im.size for im in cuts] == [(416, 224)] * 4
    allowed = {c + (255,) for c in MIX.values()}
    assert all(set(im.get_flattened_data()) <= allowed for im in cuts)
    art = str(Path(__file__).resolve().parent)
    runs = {subprocess.run([sys.executable, "-c", CUT_DIGEST, art], env=os.environ | {"PYTHONHASHSEED": seed},
                           capture_output=True, text=True, check=True).stdout.strip() for seed in ("1", "2")}
    assert runs == {hashlib.sha256(b"".join(im.tobytes() for im in cuts)).hexdigest()}


def test_cutscene_touch_layer(tmp_path):
    """원본 크기의 손질층은 같은 범위로 잘려 맨 위에 덮인다. 투명한 곳은 그대로다"""
    import cutscene
    src, touch = tmp_path / "src.png", tmp_path / "touch.png"
    Image.new("RGB", (832, 464), MIX["n"]).save(src)
    layer = Image.new("RGBA", (832, 464))
    layer.paste(MIX["r"] + (255,), (0, 16, 416, 464))  # 자른 범위의 왼쪽 반
    layer.save(touch)
    crop = (0, 16, 832, 464)
    plain, touched = cutscene.convert(src, crop, None), cutscene.convert(src, crop, touch)
    assert touched.size == (416, 224)
    assert touched.crop((0, 0, 208, 224)).getcolors() == [(208 * 224, MIX["r"] + (255,))]
    assert touched.crop((208, 0, 416, 224)).tobytes() == plain.crop((208, 0, 416, 224)).tobytes()


def test_seated_kings():
    """앉은 왕은 선 조형과 같은 24×32 틀이고 dl 한 방향뿐이다: 8칸이 모두 같은 그림"""
    index, sheet = story_json("people"), load("story/people.png")
    for name in SEATED:
        stand = name.removesuffix("_seated")
        cells = [sheet.crop((c * 24, index[name] * 32, c * 24 + 24, index[name] * 32 + 32)) for c in range(8)]
        assert cells[0].getbbox() and len({c.tobytes() for c in cells}) == 1, name
        standing = sheet.crop((48, index[stand] * 32, 72, index[stand] * 32 + 32))  # dl
        assert cells[0].size == standing.size == (24, 32)
        assert cells[0].tobytes() != standing.tobytes(), name
        assert cells[0].getbbox()[1] > standing.getbbox()[1], name  # lower when seated


def test_camp_furniture():
    props = story_json("props")
    assert props["chair"]["footprint"] == [[0, 0]]
    xs, ys = zip(*props["map_table"]["footprint"])
    assert max(xs) >= 1 and max(ys) >= 1 and len(xs) == (max(xs) + 1) * (max(ys) + 1)


@pytest.mark.parametrize("side", "lr")
def test_camp_walls_carry_nation_trim(side):
    props, sheet = story_json("props"), load("story/props.png")

    def colours(name):
        x, y, w, h = props[name]["rect"]
        return {p[:3] for p in sheet.crop((x, y, x + w, y + h)).get_flattened_data() if p[3]}

    baekje, goguryeo = colours(f"tent_inside_wall_{side}"), colours(f"tent_inside_wall_red_{side}")
    assert MIX["y"] in baekje and not {MIX["r"], MIX["R"]} & baekje
    assert {MIX["r"], MIX["R"]} <= goguryeo and MIX["y"] not in goguryeo


NEW_UNITS = {"mahan_archer": "gG", "gaya_foot": "nN"}


def test_new_units_wear_their_nation_with_baekje_flag_and_belt():
    """마한·가야 부대는 제 나라 옷 색이고, 등의 깃발과 허리띠가 백제 노랑이다"""
    sheet = load("units.png")
    for name, own in NEW_UNITS.items():
        for col in range(4):
            cut = cell(sheet, ROWS.index(name), col)
            px = [p for p in cut.get_flattened_data() if p[3]]
            assert sum(p in [MIX[c] + (255,) for c in own] for p in px) > 60, (name, col)
            assert MIX["r"] + (255,) not in px, (name, col)
            # 깃발: 위쪽 12줄의 등 쪽에 노랑 덩어리(왼쪽 방향은 오른쪽 끝)
            flag = cut.crop((0, 0, 14, 12) if col < 2 else (18, 0, 32, 12))
            assert sum(p == MIX["y"] + (255,) for p in flag.get_flattened_data()) >= 15, (name, col)


def test_old_units_are_unchanged():
    """앞의 부대 11줄은 b5affd0의 units.png, units_dim.png와 픽셀이 같다"""
    import hashlib
    for name, want in (("units", "7e20bf9aa0b9175434792aee64faa3c1883066c9167abe8f1eb07307af6d9c80"),
                       ("units_dim", "c60d4435afd49b13cfb57f2857111a74bae3e1dbe9622e62ac3404339aa5fa87")):
        old = load(f"{name}.png").crop((0, 0, 128, 32 * 11))
        assert hashlib.sha256(old.tobytes()).hexdigest() == want, name


def test_old_people_are_unchanged():
    """앞의 조형 21명은 b5affd0의 people.png와 픽셀이 같다(이름으로 찾는다)"""
    import hashlib
    index, sheet = story_json("people"), load("story/people.png")
    old = [n for n in PEOPLE[:19] + SEATED]
    data = b"".join(sheet.crop((0, index[n] * 32, 192, index[n] * 32 + 32)).tobytes() for n in old)
    assert hashlib.sha256(data).hexdigest() == "e93c2dc8d1596c9471ba3865e16dd007c0f82b49400d359b9a183095369e0bc0"


def load_props_picture(kind):
    x, y, w, h = story_json("props")[kind]["rect"]
    return load("story/props.png").crop((x, y, x + w, y + h))


def test_pine_has_a_red_trunk_and_dark_tiers():
    """소나무: 붉은 갈색 줄기, 옆으로 퍼진 짙은 초록 가지 덩이 셋 이상"""
    p = load_props_picture("pine")
    w, h = p.size
    px = p.load()
    colour = {MIX[n]: n for n in MIX}
    rows = [[colour[px[x, y][:3]] for x in range(w) if px[x, y][3]] for y in range(h)]
    trunk = [c for row in rows[h * 3 // 4:] for c in row if c != "K"]
    assert trunk.count("R") + trunk.count("b") > len(trunk) * .6, "red-brown trunk"
    greens = [sum(c in ("G", "g") for c in row) for row in rows]
    leaves = [c for row, n in zip(rows, greens) if n >= 8 for c in row]
    assert leaves.count("G") > leaves.count("g") + leaves.count("l"), "dark green"
    # 층: 초록이 넓은 줄 묶음 사이에 좁아지는 틈이 있다
    tiers, wide = 0, False
    for n in greens:
        if not wide and n >= 12: tiers, wide = tiers + 1, True
        elif wide and n <= 6: wide = False
    assert tiers >= 3, greens


def test_old_props_are_unchanged():
    """소나무 전의 소품 43종은 a427de5의 props.png와 그림·기준점·칸 조각이 같다(시트 안의 자리만 다를 수 있다)"""
    import hashlib
    sheet, index = load("story/props.png").convert("RGBA"), story_json("props")
    h = hashlib.sha256()
    for name in sorted(set(index) - {"pine"}):
        e = index[name]
        for q in [e] + e["parts"]:
            x, y, w, hh = q["rect"]
            h.update(f"{name} {w} {hh} {q['anchor']} {q.get('cell', e['footprint'])}".encode()); h.update(sheet.crop((x, y, x + w, y + hh)).tobytes())
    assert h.hexdigest() == "48d51fcff4b0ef0c7972159a009c06eb1c0ecdf60ceef663a31adc658c605a9b"

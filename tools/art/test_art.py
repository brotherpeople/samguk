# 그림 산출물 검사. 먼저 python tools/art/export.py 를 돌린다.
import json
from pathlib import Path

from PIL import Image

import check_palette
from palette import DIM, MIX

ASSETS = Path(__file__).resolve().parents[2] / "game" / "assets"
ROWS = ["baekje_lord", "baekje_cavalry", "baekje_foot", "baekje_archer", "baekje_scholar", "baekje_flag",
        "goguryeo_cavalry", "goguryeo_horse_archer", "goguryeo_foot", "goguryeo_tiger", "goguryeo_flag"]


def load(name):
    return Image.open(ASSETS / name).convert("RGBA")


def cell(sheet, row, col):
    return sheet.crop((col * 32, row * 32, col * 32 + 32, row * 32 + 32))


def test_all_assets_in_palette():
    assert len(list(ASSETS.rglob("*.png"))) == 7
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


def test_blocked_mark_in_ui():
    ui = json.loads((ASSETS / "ui.json").read_text(encoding="utf-8"))
    x, y, w, h = ui["blocked"]
    assert (w, h) == (32, 32)
    mark = load("ui.png").crop((x, y, x + w, y + h))
    assert mark.getbbox() == (20, 0, 32, 12)  # 오른쪽 위 12×12
    assert MIX["K"] + (255,) in mark.get_flattened_data()
    assert MIX["r"] + (255,) in mark.get_flattened_data()


def test_ui_layout():
    ui = json.loads((ASSETS / "ui.json").read_text(encoding="utf-8"))
    sheet = load("ui.png")
    for x, y, w, h in ui["cursor"] + [ui["window"]["rect"]]:
        assert sheet.crop((x, y, x + w, y + h)).getbbox()
    assert len(ui["cursor"]) == 2
    assert "range" not in ui and sheet.size == (184, 32)
    assert ui["window"]["rect"][2:] == [24, 24] and ui["window"]["slice"] == 8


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

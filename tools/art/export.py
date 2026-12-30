# game/assets 의 그림을 모두 다시 만든다: python tools/art/export.py
import json
from pathlib import Path

from PIL import Image, ImageDraw

import cutscene
import faces
import iso_art
import nations
import people
import special
import story_ui
import units
import world_art
from palette import DIM, MIX, scaled
from terrain import terrain

ART = Path(__file__).resolve().parent
GAME = ART.parents[1] / "game"
ASSETS = GAME / "assets"


def nation(line, nat):
    return lambda f, mirror: nations.unit32(line, nat, 0, f, mirror)


def u13(kind, foe):
    return lambda f, mirror: units.unit32(kind, MIX, foe, f, mirror)


# 순서가 units.png의 행 순서다
SPRITES = {
    "baekje_lord": u13("lord", False),
    "baekje_cavalry": nation("horse", 0),
    "baekje_foot": nation("foot", 0),
    "baekje_archer": nation("bow", 0),
    "baekje_scholar": special.scholar,
    "baekje_flag": u13("flag", False),
    "goguryeo_cavalry": nation("horse", 1),
    "goguryeo_horse_archer": nation("bow", 1),
    "goguryeo_foot": nation("foot", 1),
    "goguryeo_tiger": special.tiger,
    "goguryeo_flag": u13("flag", True),
}


def unit_sheet():
    """열: 오른쪽 f0, 오른쪽 f1, 왼쪽 f0, 왼쪽 f1"""
    sheet = Image.new("RGBA", (128, 32 * len(SPRITES)))
    for row, draw in enumerate(SPRITES.values()):
        for col, (mirror, f) in enumerate(((False, 0), (False, 1), (True, 0), (True, 1))):
            sheet.paste(draw(f, mirror), (col * 32, row * 32))
    return sheet


def dimmed(im):
    table = {MIX[a] + (255,): MIX[b] + (255,) for a, b in DIM.items()}
    out = im.copy()
    out.putdata([table.get(p, p) for p in im.get_flattened_data()])
    return out


def darkened(im):
    table = {c + (255,): scaled(c) + (255,) for c in MIX.values()}
    out = im.convert("RGBA")
    out.putdata([table[p] for p in out.get_flattened_data()])
    return out


def blocked_mark():
    """멈출 수 없는 칸 표시: 오른쪽 위 구석의 12×12 빨간 X. 검은 테두리를 두른다"""
    im = Image.new("RGBA", (32, 32))
    red = {(x, y) for x in range(21, 31) for y in range(1, 11)
           if abs((x - 21) - (y - 1)) <= 1 or abs((30 - x) - (y - 1)) <= 1}
    for x, y in red:
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                im.putpixel((x + a, y + b), MIX["K"] + (255,))
    for p in red:
        im.putpixel(p, MIX["r"] + (255,))
    return im


def ui_sheet():
    """커서 2프레임, 창 테두리 9조각, 화살표 마우스 커서 4개, 막힌 칸 X"""
    sheet = Image.new("RGBA", (184, 32))
    d = ImageDraw.Draw(sheet)
    white = MIX["w"] + (255,)
    for f in (0, 1):  # 네 귀퉁이 꺾쇠. 둘째 프레임은 2픽셀 안으로 좁아진다
        lo, hi = 2 * f, 31 - 2 * f
        for x, m in ((lo, 1), (hi, -1)):
            for y, n in ((lo, 1), (hi, -1)):
                for q in (0, 1):
                    d.line((32 * f + x, y + n * q, 32 * f + x + m * 8, y + n * q), fill=white)
                    d.line((32 * f + x + m * q, y, 32 * f + x + m * q, y + n * 8), fill=white)
    for i, c in enumerate("KybK"):
        d.rectangle((64 + i, i, 87 - i, 23 - i), outline=MIX[c] + (255,))
    d.rectangle((68, 4, 83, 19), fill=MIX["N"] + (255,))
    layout = {"cursor": [[0, 0, 32, 32], [32, 0, 32, 32]], "window": {"rect": [64, 0, 24, 24], "slice": 8}, "arrow": {}}
    right = arrow()
    turns = {"left": Image.Transpose.FLIP_LEFT_RIGHT, "right": None,
             "up": Image.Transpose.ROTATE_90, "down": Image.Transpose.ROTATE_270}
    for i, (name, turn) in enumerate(turns.items()):
        sheet.paste(right if turn is None else right.transpose(turn), (88 + 16 * i, 0))
        layout["arrow"][name] = [88 + 16 * i, 0, 16, 16]
    sheet.paste(blocked_mark(), (152, 0))
    layout["blocked"] = [152, 0, 32, 32]
    return sheet, layout


def arrow():
    """오른쪽을 보는 16×16 화살표 마우스 커서. 팁은 (15, 7)"""
    def inside(x, y):
        half = abs(y - 7.5)
        return 0 <= x < 16 and 0 <= y < 16 and (half <= 15.5 - x if x >= 8 else x >= 1 and half <= 3.5)

    im = Image.new("RGBA", (16, 16))
    for y in range(16):
        for x in range(16):
            if inside(x, y):
                edge = not all(inside(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))
                im.putpixel((x, y), MIX["K" if edge else "w"] + (255,))
    return im


def preview(sheet):
    """확인용 4배 그림: 행마다 왼쪽 반은 오른쪽 보기, 오른쪽 반은 왼쪽 보기"""
    out = Image.new("RGBA", (136, sheet.height), MIX["l"] + (255,))
    out.alpha_composite(sheet.crop((0, 0, 64, sheet.height)), (0, 0))
    out.alpha_composite(sheet.crop((64, 0, 128, sheet.height)), (72, 0))
    return out.resize((out.width * 4, out.height * 4), Image.Resampling.NEAREST)


FACINGS = [(fc, f) for fc in ("dr", "dl", "ur", "ul") for f in (0, 1)]  # people.png의 열 순서


def people_sheet():
    names = list(people.LOOKS)
    sheet = Image.new("RGBA", (24 * 8, 32 * len(names)))
    for row, who in enumerate(names):
        for col, (fc, f) in enumerate(FACINGS):
            sheet.alpha_composite(people.person(who, fc, f), (col * 24, row * 32))
    return sheet, {n: i for i, n in enumerate(names)}


def faces_sheet():
    names = list(faces.WHO)
    sheet = Image.new("RGBA", (64 * len(names), 80))
    for i, who in enumerate(names): sheet.alpha_composite(faces.face(who), (i * 64, 0))
    return sheet, {n: i for i, n in enumerate(names)}


def props_sheet(width=512):
    """소품 전체 그림과 칸 조각을 선반식으로 늘어놓는다. props.json: 이름 → rect, anchor(칸 (0, 0) 중심), footprint,
    parts([{cell, rect, anchor(그 칸 중심)}]). 게임은 조각을 칸마다 따로 놓아 Iso.depth(같으면 x)로 정렬한다"""
    items, index = [], {}
    for kind in iso_art.PROPS:
        full, fp, anchor = iso_art.prop(kind)
        entry = {"rect": len(items), "anchor": list(anchor), "footprint": [list(c) for c in fp], "parts": []}
        items.append(full)
        for cell, im, anc in iso_art.parts(kind):
            entry["parts"].append({"cell": list(cell), "rect": len(items), "anchor": list(anc)}); items.append(im)
        index[kind] = entry
    rects, x, y, row = [], 0, 0, 0
    for im in items:
        if x + im.width > width: x, y, row = 0, y + row + 1, 0
        rects.append([x, y, im.width, im.height]); x += im.width + 1; row = max(row, im.height)
    sheet = Image.new("RGBA", (width, y + row))
    for im, (rx, ry, _, _) in zip(items, rects): sheet.alpha_composite(im, (rx, ry))
    for entry in index.values():
        entry["rect"] = rects[entry["rect"]]
        for q in entry["parts"]: q["rect"] = rects[q["rect"]]
    return sheet, index


def dim(im, level=0.4):
    table = {c + (255,): scaled(c, level) + (255,) for c in MIX.values()}
    out = im.copy(); out.putdata([table.get(p, p) for p in im.get_flattened_data()])
    return out


def story_assets(out):
    """game/assets/story 의 그림 전부"""
    out.mkdir(parents=True, exist_ok=True)
    for name, (im, index) in (("tiles", iso_art.tile_sheet()), ("props", props_sheet()), ("people", people_sheet()),
                              ("faces", faces_sheet()), ("story_ui", story_ui.sheet())):
        im.save(out / f"{name}.png"); write_json(out / f"{name}.json", index)
    for name in world_art.MAPS:
        world = world_art.world(name)
        world.save(out / f"world_{name}.png"); darkened(world).save(out / f"world_{name}_dark_.png")
    cities = Image.new("RGBA", (32, 16)); cities.alpha_composite(world_art.castle(), (0, 0)); cities.alpha_composite(world_art.castle(True), (16, 0))
    cities.save(out / "cities.png"); dim(world_art.castle()).save(out / "cities_dim_.png")
    story_ui.chiyang_art().save(out / "art_chiyang.png")
    for n, cut in cutscene.CUTS.items():
        cutscene.convert(**cut).save(out / f"cut_{n}.png")


TOWN = ["ggggggdddggggg", "gyyyyydddyyyyg", "gyyyyydddyyyyg", "gyyyyydddyyyyg", "gggggddddddggg", "gyyygddddyyyyg",
        "gyyygddddyyyyg", "gyyyyddddyyyyg", "gffggddddggffg", "gffggddddggffg"]


def story_preview():
    """이야기 장면 그림을 모은 확인용 그림(2배): 조형 19명 × 8칸, 얼굴 18장, 마을 한 구석, 궁 안, 도구상 안, 진영,
    대화창, 도시 지도 두 장(적 영토는 어둡게, 도시 표시)"""
    king = lambda f, fr=0: people.person("geunchogo", f, fr)
    who = lambda n, f="dr", fr=0: people.person(n, f, fr)
    walls = [("earth_wall_corner", 0, 0)] + [("earth_wall", x, 0) for x in range(1, 6)] + [("gate", 6, 0)] + \
            [("earth_wall", x, 0) for x in range(8, 14)] + [("earth_wall_y", 0, y) for y in range(1, 10)]
    town = iso_art.compose(TOWN, walls + [("office", 2, 1), ("choga", 10, 1), ("pit_house", 2, 5), ("shop_front", 10, 5), ("jar", 9, 4),
                                          ("jars_row", 11, 3), ("well", 7, 7), ("tree", 12, 8), ("fence_y", 9, 1), ("fence_y", 9, 2), ("jar_sunk", 4, 8)],
                           [(king("dr"), 6, 2), (who("merchant", "dl"), 12, 7), (who("old_soldier", "dl"), 8, 1), (who("woman", "ur", 1), 5, 6),
                            (who("child", "dr", 1), 7, 5), (who("elder", "dl"), 4, 4), (who("man", "ul"), 8, 4)])
    palace = iso_art.compose(["mmmmmmmm", "mmmmmmmm", "wwmmmmww", "wwwmmwww", "wwwmmwww", "wwwmmwww"],
                             [("curtain", x, 0) for x in range(0, 8)] + [("curtain_y", 0, y) for y in range(1, 6)] +
                             [("screen", 3, 0), ("dais", 3, 1), ("daebed", 3, 1), ("pillar", 1, 2), ("pillar", 6, 2), ("lamp", 2, 1), ("lamp", 6, 1), ("banner", 7, 1)],
                             [(king("dr"), 4, 2), (who("geungusu", "ul"), 5, 4), (who("goheung", "ul"), 2, 4), (who("makgohae", "ul", 1), 6, 4)])
    shop = iso_art.compose(["wwwwww", "wwwwww", "wwwwww", "wwwwww", "wwwwww"],
                           [("shelf", x, 0) for x in range(1, 5)] + [("counter", 2, 2), ("chest", 0, 1), ("cloth", 5, 1), ("iron_bars", 0, 3), ("jar", 5, 3)],
                           [(who("merchant", "dr"), 3, 1), (king("ur"), 3, 4)])
    camp = iso_art.compose(["ggggggg", "gyyyyyg", "gyyyyyg", "gyyyyyg", "gddddyg", "gyyyyyg"],
                           [("stockade", x, 0) for x in range(0, 7)] + [("stockade_y", 0, y) for y in range(1, 6)] +
                           [("tent", 1, 1), ("tent", 4, 1), ("banner", 3, 3), ("tree", 6, 5)],
                           [(who("soldier", "dl"), 4, 4), (who("soldier", "dr", 1), 2, 4), (who("sagi", "dl"), 5, 4)])
    psheet, _ = people_sheet(); fsheet, _ = faces_sheet()
    box = story_ui.dialog_frame(*story_ui.DIALOG); box.alpha_composite(faces.face("geunchogo"), (8, 8))
    maps = []
    for name in world_art.MAPS:  # 적 영토는 어둡게, 갈 수 있는 도시는 밝게
        world, info = world_art.world(name), world_art.data(name)
        dark = darkened(world)
        for t in info["territories"]:
            if t["kind"] == "enemy":
                mask = Image.new("L", world.size)
                ImageDraw.Draw(mask).polygon([tuple(p) for p in t["polygon"]], fill=255)
                world.paste(dark, (0, 0), mask)
        for cid, c in info["cities"].items():
            im = world_art.castle(cid in ("hanseong", "chiyang"))
            if cid not in ("hanseong", "chiyang"): im = dim(im)
            world.alpha_composite(im, (c["pos"][0] - 8, c["pos"][1] - 12))
        maps.append(world)
    out = Image.new("RGBA", (1270, 1254), MIX["l"] + (255,))
    out.alpha_composite(psheet, (4, 4)); out.alpha_composite(fsheet.crop((0, 0, 448, 80)), (200, 4)); out.alpha_composite(fsheet.crop((448, 0, 896, 80)), (200, 88)); out.alpha_composite(fsheet.crop((896, 0, 1152, 80)), (200, 172))
    out.alpha_composite(town, (200, 256)); out.alpha_composite(palace, (4, 624)); out.alpha_composite(shop, (240, 654)); out.alpha_composite(camp, (430, 624))
    out.alpha_composite(box, (4, 844)); out.alpha_composite(story_ui.sheet()[0].crop((0, 96, 448, 132)), (4, 944))
    out.alpha_composite(story_ui.chiyang_art(), (4, 984))
    out.alpha_composite(maps[0], (690, 4)); out.alpha_composite(maps[1], (690, 520))
    return out.resize((out.width * 2, out.height * 2), Image.Resampling.NEAREST)


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8", newline="\n")


def main():
    (ASSETS / "maps").mkdir(parents=True, exist_ok=True)
    sheet = unit_sheet()
    sheet.save(ASSETS / "units.png")
    dimmed(sheet).save(ASSETS / "units_dim.png")
    write_json(ASSETS / "units.json", {name: i for i, name in enumerate(SPRITES)})
    rows = (GAME / "data" / "maps" / "chiyang.txt").read_text(encoding="utf-8").split()
    for f in (0, 1):
        bright = terrain(rows, f)
        bright.save(ASSETS / "maps" / f"chiyang_{f}.png")
        darkened(bright).save(ASSETS / "maps" / f"chiyang_dark_{f}.png")
    ui, layout = ui_sheet()
    ui.save(ASSETS / "ui.png")
    write_json(ASSETS / "ui.json", layout)
    story_assets(ASSETS / "story")
    preview(sheet).save(ART / "preview_left.png")
    story_preview().save(ART / "preview_story.png")


if __name__ == "__main__":
    main()

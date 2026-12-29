# game/assets 의 그림을 모두 다시 만든다: python tools/art/export.py
import json
from pathlib import Path

from PIL import Image, ImageDraw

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


def story_preview():
    """이야기 장면 시안을 4배로 늘린 한 장: 조형 4방향×2프레임과 얼굴, 마을 한 구석, 대화창, 한성 둘레 지도(밝은 것, 어두운 것)"""
    out = Image.new("RGBA", (396, 582), MIX["l"] + (255,))
    for i, (fc, f) in enumerate((fc, f) for fc in ("dr", "dl", "ur", "ul") for f in (0, 1)):
        out.alpha_composite(people.person("geunchogo", fc, f), (4 + i * 28, 28))
    king = faces.face("geunchogo")
    out.alpha_composite(king, (236, 4))
    out.alpha_composite(iso_art.corner(people.person("geunchogo", "dr", 0)), (30, 90))
    box = story_ui.dialog_frame(336, 104)
    box.alpha_composite(king, (14, 12))
    out.alpha_composite(box, (30, 324))
    out.alpha_composite(world_art.world(False), (4, 434))
    out.alpha_composite(world_art.world(True), (200, 434))
    return out.resize((out.width * 4, out.height * 4), Image.Resampling.NEAREST)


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
    preview(sheet).save(ART / "preview_left.png")
    story_preview().save(ART / "preview_story.png")


if __name__ == "__main__":
    main()

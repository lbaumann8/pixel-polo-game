#!/usr/bin/env python3
"""Star-upgrade sprites for the recruit pack opening (the editable source: change it here, re-run,
never edit the PNG).

  uv run --with pillow python3 tools/art/make_star_fx.py [--out game/assets/packs] [--preview DIR]

Writes star_fx.png, a 96 x 64 atlas at 1x in the game's palette only (art/palettes/pixel-polo.hex,
plus Deck.STAR_OPEN / STAR_HOLLOW, the game's own empty-star colours). StarUpgradeAnimator.REGIONS
names every sprite's rectangle: keep the two in step.

  gold        17 x 17  a filled star: INK outline, light from the upper left (white, gold, amber,
                       bronze), a facet line down its middle
  white       17 x 17  the same silhouette all white: the impact frame
  socket      17 x 17  an empty star: the game's hollow-star outline and inside, a recessed edge
  socket_hot  17 x 17  the socket calling for its star: a white outline, a gold glint inside
  core        17 x 17  a star made of light: white body, a gold rim (forming, before it turns gold)
  halo1..3    29 x 29  stepped glow round a star (centred on it: 6 px out each way), no alpha:
                       halo1 a dithered amber ring, halo2 two rings, halo3 a solid gold edge too
  spark0..3    7 x 7   a sparkle's four frames (dot, small cross, big cross with diagonals, cross)
  mini_gold    7 x 7   a star fragment / small star particle
  mini_white   7 x 7   the same in white
  bubble       9 x 9   a star-shaped bubble: pool-light outline, a white glint
  drop         3 x 4   a water droplet
--preview DIR also writes an 8x sheet (star_fx_preview.png) to look at.
"""
import argparse
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]

C = {
    "ink": "06103a", "navy": "0b1d5c", "white": "ffffff", "gold": "ffd23f", "gold_hi": "ffd84a",
    "amber": "ffb13b", "bronze": "d08a4b", "shine": "8fd0f5", "ice": "a8dcff", "accent": "5cc8ff",
    "water_light": "1688ff",
    # Deck.STAR_OPEN / Deck.STAR_HOLLOW (the game's hollow stars)
    "open": "7886aa", "hollow": "1b2342",
}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in C.items()}

# the star's body, 15 x 15 (the outline adds a pixel each way: 17 x 17)
STAR = [
    ".......#.......",
    "......###......",
    "......###......",
    ".....#####.....",
    "###############",
    ".#############.",
    "..###########..",
    "...#########...",
    "....#######....",
    "....#######....",
    "...#########...",
    "...####.####...",
    "..####...####..",
    "..###.....###..",
    ".##.........##.",
]
MINI = [
    "...#...",
    "..###..",
    "#######",
    ".#####.",
    "..###..",
    ".##.##.",
    ".#...#.",
]
SPARKS = [
    [".......", ".......", ".......", "...w...", ".......", ".......", "......."],
    [".......", ".......", "...g...", "..gwg..", "...g...", ".......", "......."],
    ["...g...", ".g.g.g.", "..gwg..", "ggwwwgg", "..gwg..", ".g.g.g.", "...g..."],
    [".......", "...g...", "...g...", ".ggwgg.", "...g...", "...g...", "......."],
]
DROP = [".s.", "sws", "sss", ".s."]


def body(mask):
    return {(x, y) for y, row in enumerate(mask) for x, ch in enumerate(row) if ch == "#"}


def outline(pts):
    out = set()
    for (x, y) in pts:
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            q = (x + dx, y + dy)
            if q not in pts:
                out.add(q)
    return out


def dist_map(pts, r):
    """Chebyshev-ish ring distance (4-neighbour steps) from the shape, out to r."""
    d = {p: 0 for p in pts}
    frontier = set(pts)
    for k in range(1, r + 1):
        nxt = set()
        for (x, y) in frontier:
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
                q = (x + dx, y + dy)
                if q not in d:
                    d[q] = k
                    nxt.add(q)
        frontier = nxt
    return d


def put(img, ox, oy, pts, col):
    for (x, y) in pts:
        img.putpixel((ox + x, oy + y), RGB[col] if isinstance(col, str) else col)


S = body(STAR)
S1 = {(x + 1, y + 1) for (x, y) in S}          # the body inside its 17 x 17 cell
O1 = outline(S1)


def shade(x, y):
    """The gold star's colour at body pixel (x, y) (0..14): light from the upper left, the right
    half a step darker below the arms (a folded, two-facet star), the lower-right rim in bronze."""
    def inside(a, b):
        return (a, b) in S
    lower_right = not inside(x + 1, y) or not inside(x, y + 1)
    upper_left = not inside(x - 1, y) or not inside(x, y - 1)
    if upper_left and (y <= 4 and x <= 7):
        return "white"                                   # the lit top spike and left arm
    if lower_right and (x >= 8 or y >= 11):
        return "bronze"                                  # the rim in shadow
    if x >= 8 and y >= 5:
        return "amber"                                   # the darker facet
    if x == 7 and y >= 7:
        return "amber"
    return "gold"


def draw_gold(img, ox, oy):
    put(img, ox, oy, O1, "ink")
    for (x, y) in S:
        img.putpixel((ox + x + 1, oy + y + 1), RGB[shade(x, y)])
    for g in ((5, 6), (6, 6), (5, 7)):                  # a glint
        img.putpixel((ox + g[0], oy + g[1]), RGB["white"])


def draw_white(img, ox, oy):
    put(img, ox, oy, O1 | S1, "white")


def draw_socket(img, ox, oy, hot=False):
    put(img, ox, oy, O1, "white" if hot else "open")
    put(img, ox, oy, S1, "hollow")
    # a recessed edge: the inside's upper-left rim in INK
    rim = {(x, y) for (x, y) in S1 if (x - 1, y) not in S1 or (x, y - 1) not in S1}
    put(img, ox, oy, rim, "ink")
    if hot:
        put(img, ox, oy, {(8, 7), (8, 8), (7, 8), (9, 8), (8, 9)}, "gold")


def draw_core(img, ox, oy):
    put(img, ox, oy, O1, "gold")
    put(img, ox, oy, S1, "white")
    put(img, ox, oy, {(8, 8), (8, 9), (7, 9), (9, 9)}, "gold_hi")


def draw_halo(img, ox, oy, level):
    s6 = {(x + 6, y + 6) for (x, y) in S1}
    d = dist_map(s6 | {(x + 6, y + 6) for (x, y) in O1}, 6)
    for (x, y), k in d.items():
        if k == 0 or not (0 <= x < 29 and 0 <= y < 29):
            continue
        col = None
        if level >= 3 and k == 1:
            col = "gold"
        elif k <= (3 if level >= 3 else 2) and (x + y) % 2 == 0:
            col = "amber"
        elif level >= 2 and k <= 4 and (x + y) % 2 == 0 and y % 2 == 0:
            col = "bronze"
        if col:
            img.putpixel((ox + x, oy + y), RGB[col])


def draw_pattern(img, ox, oy, rows, cols):
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in cols:
                img.putpixel((ox + x, oy + y), RGB[cols[ch]])


def draw_mini(img, ox, oy, col, edge):
    pts = body(MINI)
    put(img, ox, oy, pts, col)
    put(img, ox, oy, {(3, 1), (2, 2)}, edge)


REGIONS = {
    "gold": (0, 0, 17, 17), "white": (17, 0, 17, 17), "socket": (34, 0, 17, 17),
    "socket_hot": (51, 0, 17, 17), "core": (68, 0, 17, 17),
    "halo1": (0, 17, 29, 29), "halo2": (29, 17, 29, 29), "halo3": (58, 17, 29, 29),
    "spark0": (0, 46, 7, 7), "spark1": (7, 46, 7, 7), "spark2": (14, 46, 7, 7), "spark3": (21, 46, 7, 7),
    "mini_gold": (28, 46, 7, 7), "mini_white": (35, 46, 7, 7), "bubble": (42, 46, 9, 9), "drop": (51, 46, 3, 4),
}


def build():
    img = Image.new("RGBA", (96, 64), (0, 0, 0, 0))
    draw_gold(img, *REGIONS["gold"][:2])
    draw_white(img, *REGIONS["white"][:2])
    draw_socket(img, *REGIONS["socket"][:2])
    draw_socket(img, *REGIONS["socket_hot"][:2], hot=True)
    draw_core(img, *REGIONS["core"][:2])
    for lv in (1, 2, 3):
        draw_halo(img, *REGIONS["halo%d" % lv][:2], lv)
    for i, rows in enumerate(SPARKS):
        draw_pattern(img, *REGIONS["spark%d" % i][:2], rows, {"w": "white", "g": "gold"})
    draw_mini(img, *REGIONS["mini_gold"][:2], "gold", "white")
    draw_mini(img, *REGIONS["mini_white"][:2], "white", "gold_hi")
    bub = outline({(x + 1, y + 1) for (x, y) in body(MINI)})
    put(img, *REGIONS["bubble"][:2], bub, "shine")
    img.putpixel((REGIONS["bubble"][0] + 3, REGIONS["bubble"][1] + 3), RGB["white"])
    draw_pattern(img, *REGIONS["drop"][:2], DROP, {"s": "shine", "w": "white"})
    return img


def preview(img, out):
    bg = Image.new("RGBA", img.size, RGB["navy"])
    bg.alpha_composite(img)
    bg.resize((img.width * 8, img.height * 8), Image.NEAREST).save(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "game" / "assets" / "packs"))
    ap.add_argument("--preview")
    a = ap.parse_args()
    img = build()
    out = Path(a.out) / "star_fx.png"
    img.save(out)
    print("wrote", out)
    if a.preview:
        p = Path(a.preview) / "star_fx_preview.png"
        preview(img, p)
        print("wrote", p)


if __name__ == "__main__":
    main()

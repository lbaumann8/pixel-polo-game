#!/usr/bin/env python3
"""Recruit pack art for Pixel Polo (the editable source: change it here, re-run, never edit the PNGs).

  uv run --with pillow python3 tools/art/make_recruit_packs.py [--out game/assets/packs] [--preview DIR]

Writes, at 1x, in the game's palette only (art/palettes/pixel-polo.hex; no new colours):
  pack_rookie.png, pack_pro.png, pack_elite.png   64 x 92 sports-card wrappers. Rows 0-14 are the
                                                  strip that tears off (TEAR_Y in the game's
                                                  RecruitPackArt); crimped seals top and bottom.
  card_back.png                                   84 x 118 recruit card back, Pixel Polo branded.
  --preview DIR also writes a 4x contact sheet (packs_preview.png) to look at.

Look: light from the upper left (a lighter left edge, a darker right one, a diagonal sheen),
an INK outline like the game's cards, crisp text (the game's own pixel fonts, no antialiasing).
  ROOKIE  cream and bronze, a plain ball emblem, minimal decoration.
  PRO     royal blue with silver chevrons and a silver star badge: metallic, more detail.
  ELITE   gold with a diamond lattice, an INK crest with laurels, a ball and three stars; the game
          adds the moving sheen (rarity_glow) on top.
"""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT / "game" / "assets" / "fonts"
W, H = 64, 92
TEAR_Y = 14          # the first row of the body: rows above it tear off
CW, CH = 84, 118     # card back

# every colour is one of the palette's (ui.gd / pool_art.gd / skin): named here for readability
C = {
    "ink": "06103a", "navy": "0b1d5c", "shadow": "123287", "panel": "1d4ab8", "bg": "2a68f5",
    "bg_hi": "3b7bff", "accent": "5cc8ff", "ice": "a8dcff", "dim": "c3d4ff", "white": "ffffff",
    "silver": "d3dbe6", "silver2": "aeb6c2", "silver3": "8d97a6", "plate": "4b5068", "plate_d": "323650",
    "gold": "ffd23f", "ball": "ffd84a", "ball_line": "2e5bd6", "warn": "ffb13b", "bronze": "d08a4b",
    "tan": "c68a5e", "brown": "9e6e4b", "brown_d": "7d4a2b", "deck": "e5e0d1", "deck_d": "c9c2ae",
    "red": "ff4545", "cap_red": "d9423b", "good": "7fe35f",
}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) + (255,) for k, v in C.items()}


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


SILK = font("Silkscreen-Regular.ttf", 8)
JERSEY = font("Jersey10-Regular.ttf", 16)
JERSEY_BIG = font("Jersey10-Regular.ttf", 20)
TINY = font("Tiny5-Regular.ttf", 8)


class Canvas:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.d.fontmode = "1"   # no antialiasing: every text pixel is on or off
        self.w, self.h = w, h

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), RGB[c])

    def get(self, x, y):
        return self.im.getpixel((x, y))

    def rect(self, x, y, w, h, c):
        if w > 0 and h > 0:
            self.d.rectangle([x, y, x + w - 1, y + h - 1], fill=RGB[c])

    def frame(self, x, y, w, h, c):
        self.d.rectangle([x, y, x + w - 1, y + h - 1], outline=RGB[c])

    def text_w(self, s, f):
        b = self.d.textbbox((0, 0), s, font=f)
        return b[2] - b[0], b[0], b[1], b[3] - b[1]

    def text(self, cx, y, s, f, c, shadow=None):
        """Centred on column cx, top of the glyphs at y."""
        w, ox, oy, _ = self.text_w(s, f)
        x = cx - w // 2 - ox
        if shadow:
            self.d.text((x + 1, y - oy + 1), s, font=f, fill=RGB[shadow])
        self.d.text((x, y - oy), s, font=f, fill=RGB[c])

    def inside(self, x, y):
        return self.get(x, y)[3] > 0


# ----------------------------------------------------------------------------- shared pieces
def wrapper_shape(cv, base, hi, lo, seal, seal_d):
    """The wrapper: body, crimped seals (teeth every 2 px), light left edge, dark right edge."""
    cv.rect(1, 6, W - 2, H - 12, base)
    for y in (0, H - 6):
        cv.rect(1, y + 1, W - 2, 4, seal)
        for x in range(1, W - 1):
            if x % 2 == 0:
                cv.px(x, y + 1 if y == 0 else y + 4, seal_d)   # ridges
            # the teeth: every other column one pixel longer
        for x in range(1, W - 1, 2):
            cv.px(x, y if y == 0 else y + 5, seal)
        for x in range(2, W - 1, 4):
            for yy in range(y + 1, y + 5):
                cv.px(x, yy, seal_d)
    # edges: light from the upper left
    for y in range(6, H - 6):
        cv.px(1, y, hi)
        cv.px(W - 2, y, lo)


def outline(cv):
    """An INK outline round everything drawn (4-neighbours), like the game's card frames."""
    src = cv.im.copy()
    for y in range(cv.h):
        for x in range(cv.w):
            if src.getpixel((x, y))[3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < cv.w and 0 <= ny < cv.h and src.getpixel((nx, ny))[3] > 0:
                    cv.px(x, y, "ink")
                    break


def tear_line(cv, y, dot, notch):
    """Perforation along row y, and the little tear notches cut into each edge."""
    for x in range(3, W - 3, 3):
        cv.px(x, y, dot)
    for x, d in ((1, 1), (W - 2, -1)):
        cv.px(x, y, notch)
        cv.px(x + d, y, notch)


def sheen(cv, x0, top, bottom, c, width=2, slope=2):
    """A diagonal highlight band, upper right to lower left, only over the body."""
    for y in range(top, bottom):
        x = x0 - (y - top) // slope
        for i in range(width):
            if 2 <= x + i < W - 2 and cv.inside(x + i, y):
                cv.px(x + i, y, c)


def ball(cv, cx, cy, r, body="ball", line="ball_line", shade="warn"):
    """A water polo ball: yellow, two swirled blue seams (the S-curves of a real ball, not a
    basketball's cross), a shade on the lower right and a shine on the upper left."""
    import math
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            if x * x + y * y <= r * r + r * 0.6:
                cv.px(cx + x, cy + y, body)
                if (x + 0.6) ** 2 + (y + 0.6) ** 2 > (r - 1.4) ** 2 and x + y > 0:
                    cv.px(cx + x, cy + y, shade)
    for s in (-1, 1):
        for t in range(-4 * r, 4 * r + 1):
            y = t / 4.0
            x = s * (0.42 * r) + 0.38 * r * math.sin(math.pi * y / r)
            xi, yi = int(round(x)), int(round(y))
            if xi * xi + yi * yi <= (r - 1) ** 2:
                cv.px(cx + xi, cy + yi, line)
    cv.px(cx - r // 2 - 1, cy - r // 2, "white")   # the shine
    cv.px(cx - r // 2, cy - r // 2 - 1, "white")
    cv.px(cx - r // 2, cy - r // 2, "white")


def star(cv, cx, cy, c, big=False):
    rows = ["..#..", ".###.", "#####", ".###.", ".#.#."] if not big else \
        ["...#...", "...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."]
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == "#":
                cv.px(cx - len(row) // 2 + i, cy - len(rows) // 2 + j, c)


def brand(cv, y, c, shadow=None):
    cv.text(W // 2, y, "PIXEL POLO", SILK, c, shadow)


# ----------------------------------------------------------------------------- ROOKIE
def rookie():
    cv = Canvas(W, H)
    wrapper_shape(cv, "deck", "white", "deck_d", "bronze", "brown")
    # top strip: bronze band with the brand
    cv.rect(2, 6, W - 4, 8, "bronze")
    cv.rect(2, 13, W - 4, 1, "brown")
    brand(cv, 7, "white", "brown")
    tear_line(cv, TEAR_Y, "deck_d", "brown")
    # body: plain cream, two thin bronze pinstripes, the ball, the name on a bronze plate
    for y in (19, 21):
        cv.rect(2, y, W - 4, 1, "deck_d")
    ball(cv, W // 2, 40, 10)
    # (the ball's shadow on the wrapper)
    for x in range(W // 2 - 8, W // 2 + 10):
        cv.px(x, 52, "deck_d")
    cv.rect(6, 58, W - 12, 13, "bronze")
    cv.rect(6, 70, W - 12, 1, "brown")
    cv.text(W // 2, 60, "ROOKIE", JERSEY, "white", "brown")
    cv.text(W // 2, 75, "1 RECRUIT", TINY, "brown_d")
    for y in (83, 85):
        cv.rect(2, y, W - 4, 1, "deck_d")
    outline(cv)
    return cv.im


# ----------------------------------------------------------------------------- PRO
def pro():
    cv = Canvas(W, H)
    wrapper_shape(cv, "panel", "bg_hi", "shadow", "silver2", "silver3")
    # top strip: silver, brand in navy
    cv.rect(2, 6, W - 4, 8, "silver")
    cv.rect(2, 13, W - 4, 1, "silver3")
    brand(cv, 7, "navy")
    tear_line(cv, TEAR_Y, "silver3", "shadow")
    # body: chevrons in two blues running down
    for y in range(15, H - 6):
        for x in range(2, W - 2):
            k = (y + abs(x - W // 2)) % 12
            if k < 3:
                cv.px(x, y, "bg")
            elif k == 3:
                cv.px(x, y, "bg_hi")
    # silver frame on the body
    cv.frame(4, 17, W - 8, H - 25, "silver2")
    cv.frame(5, 18, W - 10, H - 27, "silver3")
    # the badge: a navy disc ringed silver, a big silver star, the ball under it
    cx, cy, r = W // 2, 38, 13
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            d = x * x + y * y
            if d <= r * r:
                cv.px(cx + x, cy + y, "silver" if d > (r - 2) ** 2 else "navy")
                if d > (r - 2) ** 2 and x + y > 2:
                    cv.px(cx + x, cy + y, "silver3")
    star(cv, cx, cy - 2, "silver", True)
    star(cv, cx - 1, cy - 3, "white", False)
    cv.rect(cx - 6, cy + 5, 13, 1, "accent")
    # the name: big silver PRO on a navy plate
    cv.rect(8, 56, W - 16, 15, "navy")
    cv.rect(8, 56, W - 16, 1, "accent")
    cv.text(W // 2, 58, "PRO", JERSEY_BIG, "silver", "plate")
    cv.text(W // 2, 75, "2 RECRUITS", TINY, "ice")
    outline(cv)
    return cv.im


# ----------------------------------------------------------------------------- ELITE
def elite():
    cv = Canvas(W, H)
    wrapper_shape(cv, "gold", "white", "bronze", "bronze", "brown")
    # top strip: INK with gold brand
    cv.rect(2, 6, W - 4, 8, "ink")
    cv.rect(2, 13, W - 4, 1, "bronze")
    brand(cv, 7, "gold")
    tear_line(cv, TEAR_Y, "bronze", "brown")
    # body: a diamond lattice in gold and amber
    for y in range(15, H - 6):
        for x in range(2, W - 2):
            a, b = (x + y) % 8, (x - y) % 8
            if a == 0 or b == 0:
                cv.px(x, y, "warn")
            elif (a == 4 and b == 4):
                cv.px(x, y, "white")
    # an INK crest: shield with a gold edge, laurels, the ball and three stars
    cx, top = W // 2, 20
    for j in range(34):
        half = 16 if j < 22 else max(0, 16 - (j - 21) * 16 // 12)
        for i in range(-half, half + 1):
            edge = abs(i) >= half - 1 or j == 0
            cv.px(cx + i, top + j, "gold" if edge else "ink")
            if edge and i > 0:
                cv.px(cx + i, top + j, "bronze")
    for k in range(3):
        star(cv, cx - 7 + k * 7, top + 5, "gold")
    ball(cv, cx, top + 18, 7)
    # laurels either side of the shield: a stem curving up, leaves in pairs
    for side in (-1, 1):
        for k in range(7):
            y = top + 30 - k * 4
            x = cx + side * (18 + (2 if 1 <= k <= 5 else 1) - (1 if k == 6 else 0))
            cv.px(x, y, "brown")
            cv.px(x, y + 1, "brown")
            cv.px(x + side, y - 1, "white")      # outer leaf
            cv.px(x + 2 * side, y - 2, "bronze")
            cv.px(x - side, y - 1, "bronze")     # inner leaf
    # the name on an INK band
    cv.rect(2, 59, W - 4, 13, "ink")
    cv.rect(2, 59, W - 4, 1, "white")
    cv.rect(2, 71, W - 4, 1, "bronze")
    cv.text(W // 2, 61, "ELITE", JERSEY, "gold", "bronze")
    cv.text(W // 2, 76, "3 RECRUITS", TINY, "ink")
    # corner ornaments
    for x, y in ((4, 17), (W - 5, 17), (4, H - 10), (W - 5, H - 10)):
        cv.px(x, y, "white")
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            cv.px(x + dx, y + dy, "bronze")
    outline(cv)
    return cv.im


# ----------------------------------------------------------------------------- card back
def card_back():
    cv = Canvas(CW, CH)
    cv.rect(0, 0, CW, CH, "ink")
    cv.rect(1, 1, CW - 2, CH - 2, "gold")
    cv.rect(2, 2, CW - 4, CH - 4, "bronze")
    cv.rect(3, 3, CW - 6, CH - 6, "navy")
    # a diamond lattice of pool blues
    for y in range(4, CH - 4):
        for x in range(4, CW - 4):
            if (x + y) % 10 == 0 or (x - y) % 10 == 0:
                cv.px(x, y, "panel")
    # lane-rope bands top and bottom (red and white floats): water polo
    for y in (10, CH - 13):
        cv.rect(4, y, CW - 8, 3, "ink")
        for x in range(5, CW - 5, 4):
            col = "red" if (x // 4) % 2 else "white"
            cv.rect(x, y, 3, 3, col)
    # the centre: a gold ring, the ball, the brand
    cx, cy, r = CW // 2, CH // 2 - 6, 17
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            d = x * x + y * y
            if (r - 2) ** 2 < d <= r * r:
                cv.px(cx + x, cy + y, "gold" if x + y < 0 else "warn")
            elif d <= (r - 2) ** 2:
                cv.px(cx + x, cy + y, "ink")
    ball(cv, cx, cy, 10)
    cv.rect(10, cy + 22, CW - 20, 11, "ink")
    cv.text(cx, cy + 24, "PIXEL POLO", SILK, "gold")
    cv.text(cx, cy + 37, "RECRUIT", TINY, "dim")
    return cv.im


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "game" / "assets" / "packs"))
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    arts = {"pack_rookie": rookie(), "pack_pro": pro(), "pack_elite": elite(), "card_back": card_back()}
    for k, im in arts.items():
        im.save(out / f"{k}.png")
        print("wrote", out / f"{k}.png", im.size)
    if a.preview:
        s = 4
        sheet = Image.new("RGBA", ((W * 3 + CW + 5 * 8) * s, (CH + 16) * s), RGB["bg"])
        x = 8
        for k in ("pack_rookie", "pack_pro", "pack_elite", "card_back"):
            im = arts[k]
            sheet.alpha_composite(im.resize((im.width * s, im.height * s), Image.NEAREST), (x * s, 8 * s))
            x += im.width + 8
        Path(a.preview).mkdir(parents=True, exist_ok=True)
        sheet.save(Path(a.preview) / "packs_preview.png")
        print("wrote", Path(a.preview) / "packs_preview.png")


if __name__ == "__main__":
    main()

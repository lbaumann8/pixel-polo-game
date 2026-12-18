#!/usr/bin/env python3
"""Pixel Polo demo athlete: one original water polo player, drawn pixel by pixel in the game's style
(PoolArt swimmers: no outline, cap with ear guards, shoulders breaking the waterline, game palette).

This script IS the editable source: change the pixel plans below and re-run.

  uv run --with pillow python3 tools/art/make_demo_athlete.py [out_dir]

Writes athlete.png (24x24), athlete_sheet.png (8 frames: idle x4, shoot x4, one row), athlete_sheet.json
(Aseprite-style frame data), preview GIFs at 8x, and checks every pixel against the palette.
"""
import json, sys
from pathlib import Path
from PIL import Image

W = H = 24
# Colours taken from the game (src/autoload/ui.gd, src/match/pool_art.gd, src/core/polo_player.gd).
PAL = {
    "cap": "1d4ab8",        # UI.PANEL: a navy cap...
    "cap_hi": "3b7bff",     # UI.BG_HI
    "trim": "ffd23f",       # UI.GOLD: ...with gold trim
    "guard": "c3d4ff",      # UI.BORDER_HI: ear guard
    "skin": "e0ac85",       # PoloPlayer.SKIN[1]
    "skin_dk": "b38a6a",    # SKIN[1] darkened 0.2, as PoolArt shades him
    "eye": "1a1a1a",        # PoolArt.EYE
    "water": "0869f5",      # UI.WATER
    "water_dk": "064fc0",   # PoolArt.WATER_DARK
    "shine": "8fd0f5",      # UI.WATER_SHINE
    "foam": "ffffff",
    "ball": "ffd84a",       # PoolArt.BALL
    "ball_ln": "2e5bd6",    # PoolArt.BALL_LINE
}
RGB = {k: tuple(int(v[i:i + 2], 16) for i in (0, 2, 4)) for k, v in PAL.items()}
WATERLINE = 16


def rect(img, x, y, w, h, c):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if 0 <= xx < W and 0 <= yy < H:
                img.putpixel((xx, yy), RGB[c] + (255,))


def head(img, dy):
    # cap dome, gold trim band, ear guard, face looking right
    rect(img, 10, 3 + dy, 4, 1, "cap")
    rect(img, 9, 4 + dy, 6, 1, "cap")
    rect(img, 8, 5 + dy, 8, 2, "cap")
    rect(img, 10, 4 + dy, 2, 1, "cap_hi")          # light on the dome
    rect(img, 8, 7 + dy, 8, 1, "trim")
    rect(img, 9, 8 + dy, 6, 4, "skin")             # face
    rect(img, 15, 9 + dy, 1, 1, "skin")            # nose
    rect(img, 13, 9 + dy, 1, 1, "eye")
    rect(img, 8, 8 + dy, 2, 2, "guard")            # ear guard
    rect(img, 9, 12 + dy, 5, 1, "skin_dk")         # neck / chin shadow


def torso(img, dy):
    # rounded shoulders lit from the upper left, a sternum line, the right side in shade
    rect(img, 10, 12 + dy, 4, 1, "skin_dk")        # neck
    rect(img, 7, 13 + dy, 10, 1, "skin_dk")
    rect(img, 8, 13 + dy, 8, 1, "skin")            # tops of the shoulders
    rect(img, 6, 14 + dy, 12, 2, "skin_dk")
    rect(img, 7, 14 + dy, 5, 1, "skin")            # left (lit) shoulder and pec
    rect(img, 13, 14 + dy, 3, 1, "skin")
    rect(img, 8, 15 + dy, 3, 1, "skin")


def water(img, phase, dy=0):
    rect(img, 0, WATERLINE, W, H - WATERLINE, "water")
    rect(img, 5, WATERLINE + 1, 14, 3, "water_dk")  # his body under the surface
    rect(img, 7, WATERLINE + 4, 10, 2, "water_dk")
    for x in range(0, W, 6):                       # ripples drift with the phase
        rect(img, (x + phase) % W, WATERLINE, 3, 1, "shine")
    rect(img, 4 - phase % 2, WATERLINE, 2, 1, "foam")
    rect(img, 18 + phase % 2, WATERLINE, 2, 1, "foam")


def sculling_hands(img, phase):
    rect(img, 3 + phase % 2, WATERLINE - 1, 2, 1, "skin")
    rect(img, 19 - phase % 2, WATERLINE - 1, 2, 1, "skin")


def ball(img, x, y):
    # 4x4, corners off, a diagonal seam so it reads as a ball at 1x
    rect(img, x + 1, y, 2, 1, "ball"); rect(img, x, y + 1, 4, 2, "ball"); rect(img, x + 1, y + 3, 2, 1, "ball")
    rect(img, x + 1, y + 1, 1, 1, "ball_ln"); rect(img, x + 2, y + 2, 1, 1, "ball_ln")


def idle(phase):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dy = [0, 0, 1, 1][phase]                       # treading water: a one-pixel bob
    torso(img, dy); head(img, dy)
    water(img, phase); sculling_hands(img, phase)
    return img


def shoot(step):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lift = [1, 1, 2, 0][step]                      # eggbeater kick lifts him for the shot
    torso(img, -lift); head(img, -lift)
    sx, sy = 16, 12 - lift                         # shoulder
    if step == 0:   # wind-up: elbow up, ball cocked behind the head
        rect(img, sx, sy - 3, 2, 3, "skin"); rect(img, sx + 1, sy - 6, 2, 3, "skin"); ball(img, sx, sy - 10)
    elif step == 1: # loaded: arm long and high
        rect(img, sx + 1, sy - 6, 2, 6, "skin"); rect(img, sx + 2, sy - 7, 2, 1, "skin"); ball(img, sx + 2, sy - 10)
    elif step == 2: # release: arm whips forward, ball leaves the hand
        rect(img, sx + 1, sy - 5, 2, 5, "skin"); rect(img, sx + 3, sy - 6, 2, 2, "skin"); ball(img, sx + 5, sy - 9)
    else:           # follow-through: arm reaching down toward the water
        rect(img, sx + 1, sy, 3, 2, "skin"); rect(img, sx + 3, sy + 2, 2, 2, "skin")
    rect(img, 3, WATERLINE - 1, 2, 1, "skin")      # off hand sculling
    water(img, step)
    return img


def main(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    frames = [("idle", i, idle(i)) for i in range(4)] + [("shoot", i, shoot(i)) for i in range(4)]
    frames[0][2].save(out / "athlete.png")
    clipped = [f"{t}_{k}" for t, k, im in frames if any(im.getpixel((x, 0))[3] for x in range(W))]
    if clipped:
        print(f"clipped at the top edge: {clipped}")
        return 1
    sheet = Image.new("RGBA", (W * len(frames), H), (0, 0, 0, 0))
    meta = {"frames": [], "meta": {"image": "athlete_sheet.png", "size": {"w": sheet.width, "h": H},
            "frameTags": [{"name": "idle", "from": 0, "to": 3, "direction": "forward"},
                          {"name": "shoot", "from": 4, "to": 7, "direction": "forward"}],
            "app": "tools/art/make_demo_athlete.py", "scale": "1"}}
    durations = {"idle": [220, 220, 220, 220], "shoot": [140, 90, 70, 200]}
    for i, (tag, k, im) in enumerate(frames):
        sheet.paste(im, (i * W, 0))
        meta["frames"].append({"filename": f"{tag}_{k}", "frame": {"x": i * W, "y": 0, "w": W, "h": H},
                               "duration": durations[tag][k]})
    sheet.save(out / "athlete_sheet.png")
    (out / "athlete_sheet.json").write_text(json.dumps(meta, indent=2))
    # previews at 8x, nearest neighbour, on the pool colour
    for tag in ("idle", "shoot"):
        seq = [im for t, _, im in frames if t == tag]
        big = []
        for im in seq:
            bg = Image.new("RGBA", (W, H), RGB["water"] + (255,)); bg.alpha_composite(im)
            big.append(bg.resize((W * 8, H * 8), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
        big[0].save(out / f"preview_{tag}.gif", save_all=True, append_images=big[1:],
                    duration=durations[tag], loop=0, disposal=2)
    sheet.resize((sheet.width * 8, H * 8), Image.NEAREST).save(out / "preview_sheet_8x.png")
    # palette check: every opaque pixel must be a palette colour
    allowed = set(RGB.values())
    bad = {px[:3] for px in list(sheet.get_flattened_data()) if px[3] and px[3] < 255 or (px[3] == 255 and px[:3] not in allowed)}
    print(f"wrote {out}: {len(frames)} frames, {len({p[:3] for p in list(sheet.get_flattened_data()) if p[3]})} colours, off-palette: {sorted(bad) or 'none'}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1] if len(sys.argv) > 1 else "game/sandbox/athlete")))

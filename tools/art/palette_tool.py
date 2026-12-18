#!/usr/bin/env python3
"""Palette + pixel-art lint tool for Pixel Polo.

  uv run --with pillow python3 tools/art/palette_tool.py extract          # game code -> art/palettes/pixel-polo.{gpl,hex,png}
  uv run --with pillow python3 tools/art/palette_tool.py swatches         # .hex -> .png swatch for every palette in art/palettes
  uv run --with pillow python3 tools/art/palette_tool.py lint IMG... [--palette art/palettes/pixel-polo.hex] [--strict]

extract reads the colour constants the game actually uses (src/autoload/ui.gd, src/match/pool_art.gd,
PoloPlayer.SKIN). It never changes them: the code stays the source of truth.
lint reports, per image: colour count, off-palette colours (only an error with --strict), pixels
with partial alpha (blurry edges), art touching the frame edge, and whether the size suits the grid.
Exit 1 on any error.
"""
import re, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
PAL_DIR = ROOT / "art" / "palettes"
SOURCES = ["game/src/autoload/ui.gd", "game/src/match/pool_art.gd"]


def extract():
    seen, entries = set(), []
    for src in SOURCES:
        for line in (ROOT / src).read_text().splitlines():
            m = re.match(r'\s*const\s+([A-Z_0-9]+)\s*:?=\s*Color\("([0-9a-fA-F]{6})"\s*\)', line)
            if m and m.group(2).lower() not in seen:
                seen.add(m.group(2).lower()); entries.append((m.group(1), m.group(2).lower(), src))
    skin = re.search(r'const SKIN := \[([^\]]+)\]', (ROOT / "game/src/core/polo_player.gd").read_text())
    for i, h in enumerate(re.findall(r'"([0-9a-fA-F]{6})"', skin.group(1))):
        if h.lower() not in seen:
            seen.add(h.lower()); entries.append((f"SKIN_{i}", h.lower(), "game/src/core/polo_player.gd"))
        # PoolArt shades a swimmer with skin.darkened(0.2) at runtime: include those derived shades
        r, g, b = (round(int(h[j:j + 2], 16) * 0.8) for j in (0, 2, 4))
        d = f"{r:02x}{g:02x}{b:02x}"
        if d not in seen:
            seen.add(d); entries.append((f"SKIN_{i}_SHADE", d, "PoolArt.draw_body: skin.darkened(0.2)"))
    PAL_DIR.mkdir(parents=True, exist_ok=True)
    (PAL_DIR / "pixel-polo.hex").write_text("".join(f"{h}\n" for _, h, _ in entries))
    gpl = ["GIMP Palette", "#Palette Name: Pixel Polo (from game code, do not edit by hand)", f"#Colors: {len(entries)}"]
    for name, h, _ in entries:
        r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
        gpl.append(f"{r}\t{g}\t{b}\t{name}")
    (PAL_DIR / "pixel-polo.gpl").write_text("\n".join(gpl) + "\n")
    swatch(PAL_DIR / "pixel-polo.hex")
    print(f"pixel-polo: {len(entries)} colours from {len(SOURCES) + 1} files -> {PAL_DIR}")


def load_hex(path):
    return [tuple(int(l.strip()[i:i + 2], 16) for i in (0, 2, 4)) for l in Path(path).read_text().splitlines() if l.strip()]


def swatch(hex_path):
    cols = load_hex(hex_path)
    img = Image.new("RGB", (len(cols), 1))
    img.putdata(cols)
    img.save(Path(hex_path).with_suffix(".png"))   # 1px per colour: Aseprite/LibreSprite "load palette", magick -remap


def swatches():
    for h in sorted(PAL_DIR.rglob("*.hex")):
        swatch(h); print("swatch", h.with_suffix(".png").relative_to(ROOT))


def lint(paths, palette, strict):
    pal = set(load_hex(palette)) if palette else None
    errors = 0
    for p in paths:
        im = Image.open(p).convert("RGBA")
        px = list(im.get_flattened_data()) if hasattr(im, "get_flattened_data") else list(im.getdata())
        opaque = {q[:3] for q in px if q[3] == 255}
        partial = sum(1 for q in px if 0 < q[3] < 255)
        w, h = im.size
        edge = any(im.getpixel((x, 0))[3] for x in range(w)) or any(im.getpixel((x, h - 1))[3] for x in range(w)) \
            or any(im.getpixel((0, y))[3] for y in range(h)) or any(im.getpixel((w - 1, y))[3] for y in range(h))
        off = sorted(opaque - pal) if pal else []
        problems = []
        if partial: problems.append(f"{partial} half-transparent px")
        if off: problems.append(f"{len(off)} off-palette colours e.g. {['%02x%02x%02x' % c for c in off[:4]]}")
        if w % 8 or h % 8: problems.append(f"size {w}x{h} is not a multiple of 8")
        is_err = bool(partial) or (strict and bool(off))
        errors += is_err
        print(f"{'FAIL' if is_err else 'ok  '} {p}: {w}x{h}, {len(opaque)} colours"
              + (", touches the frame edge" if edge else "") + ("; " + "; ".join(problems) if problems else ""))
    return 1 if errors else 0


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a: print(__doc__); sys.exit(2)
    if a[0] == "extract": extract()
    elif a[0] == "swatches": swatches()
    elif a[0] == "lint":
        pal = a[a.index("--palette") + 1] if "--palette" in a else str(PAL_DIR / "pixel-polo.hex")
        files = [x for i, x in enumerate(a[1:], 1) if not x.startswith("--") and a[i - 1] != "--palette"]
        sys.exit(lint(files, pal, "--strict" in a))

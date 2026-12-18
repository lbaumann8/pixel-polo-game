# Asset pipeline

Where art, audio and third-party files live, how they are made, and how something gets from an idea
into the shipped game.

## Folders

| Path | What | Shipped? |
| --- | --- | --- |
| `game/assets/` | Production assets (audio, fonts, logos, icon) and the shader library `assets/shaders/` | Yes |
| `game/src/` | Code, including code-drawn art (`match/pool_art.gd`, `ui/player_art.gd`, …) | Yes |
| `game/sandbox/` | Work in progress and toolchain demos | **No** (excluded in every preset) |
| `art/palettes/` | Pixel Polo palette (generated from code) + reference Lospec palettes | No |
| `art/specs/` | SpriteKiln character specs (renders under `out/` are git-ignored) | No |
| `art/third_party/` | Curated third-party libraries (Kenney, OpenGameArt) with licences | No |
| `tools/art/`, `tools/godot/` | Generators and converters | No |
| `marketing/captures/` | Recorded footage (MP4s git-ignored, GIFs tracked) | No |
| `screenshots/` | Reference screenshots (`toolchain-demo/` for this setup) | No |

## Sprites and animation

**Scripted pixel art (Pillow).** Best for Pixel Polo's small, code-styled swimmers.
`tools/art/make_demo_athlete.py` is the pattern: a pixel plan per frame in Python, the game's palette
by name, an Aseprite-style JSON (frames, tags, durations) next to the sheet, and built-in checks
(palette, clipping). The script is the editable source.

**SpriteKiln.** For larger, many-direction characters: YAML spec → rendered frames, normal/emissive maps,
QA. `spritekiln new <name> --view side`, `validate`, `pose`, `render`, `export` (exports go to
`game/sandbox/spritekiln/` per `spritekiln.toml`). Record the art style first (`spritekiln style`).

**Sheet → Godot.** `tools/godot/sheet_to_spriteframes.gd` turns any Aseprite-style sheet JSON into a
`SpriteFrames` .tres (one animation per tag; `shoot*`, `hit*`, `die*`, `once_*` play once):

```bash
$GODOT_BIN --headless --path game --import
$GODOT_BIN --headless --path game -s $PWD/tools/godot/sheet_to_spriteframes.gd -- res://sandbox/athlete/athlete_sheet.json res://sandbox/athlete/athlete_frames.tres
```

**Checks.** `uv run --with pillow python3 tools/art/palette_tool.py lint <png>... --strict` (palette,
half-alpha, grid size); `tests/gut/integration/test_sandbox_assets.gd` loads results in Godot.

**Optimise** before shipping PNGs: `oxipng -o 4 --strip safe file.png` (lossless). Don't run pngquant
on pixel art unless the palette is already ≤ 256 colours (it is lossy).

## Cards

`game/sandbox/card/player_card.gd` draws a card at 1× (96×136) in the UI palette and fonts, renders it
into a `SubViewport` and shows that texture with `rarity_glow.gdshader`. Rendering to a texture keeps
effects pixel-exact and lets one card be reused (collection grid, pack reveal, share image).

## Effects

Shaders: `game/assets/shaders/` (see its README; all GL Compatibility, stepped, ≤ 9 texture taps).
Particles: `CPUParticles2D` with square, textureless particles in palette colours
(`sandbox/fx/splash_burst.gd`): the same on web and mobile. Trails: `sandbox/fx/motion_trail.gd`.

## Audio

1. **House sounds:** add a recipe to `tools/gen_audio.py` (deterministic chiptune synth that made
   every sound in `game/assets/audio/`), run `python3 tools/gen_audio.py <name>`.
2. **Quick exploration:** the sfxr port,
   `python3 ~/.claude/plugins/cache/godot-agent-kit/godot-agent-kit/0.2.0/skills/godot-gamedev/scripts/sfx.py coin --seed 3 --out x.wav`
   (presets: coin, jump, laser, explosion, powerup, hit, hurt, blip, select).
3. **Layer / shape with SoX:** `sox a.wav b.wav out.wav` (sequence), `sox -m` (mix), `pitch`, `echo`, `fade`.
4. **Match the house format:** `tools/audio_match.sh in.wav out.wav` → 22,050 Hz mono 16-bit, ~−14 dB RMS,
   peak ≤ −3 dBFS. Check by ear and with `sox out.wav -n spectrogram -o spec.png`.

Demo results: `game/sandbox/audio/pack_open.wav`, `rare_reveal.wav`.

## Third-party assets

- Allowed: **CC0**, or licences that allow commercial use with no share-alike on the game (MIT, OFL for
  fonts, CC-BY with attribution). Not allowed: CC-BY-SA/GPL art in the game, NC licences, anything
  ripped from commercial games, "free for personal use".
- Library, not game: download into `art/third_party/<source>/<item>/` with its licence or a `SOURCE.txt`
  (URL, author, licence, date). Kenney packs: `tools/fetch_kenney.sh <slug>` (git-ignored; see `MANIFEST.md`).
- To use a file in the game: copy only that file into `game/assets/`, **remap it to the palette**
  (`magick in.png -dither None -remap art/palettes/pixel-polo.png out.png`), lint it, and add a line to
  `docs/THIRD_PARTY_LICENSES.md` (section "Shipped").

## Promotion to production (needs approval)

1. Show the asset in context (screenshots, before/after with `tools/visual/compare.sh`).
2. Move it from `game/sandbox/` to `game/assets/…` (or code into `game/src/`), update references.
3. Run GUT, the browser tests and the relevant part of the headless suite; check the web export.
4. Record any third-party source in `docs/THIRD_PARTY_LICENSES.md`.

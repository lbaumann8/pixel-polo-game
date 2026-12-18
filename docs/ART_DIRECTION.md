# Art direction

This describes Pixel Polo's look **as it is built today**, so new art matches it. The code is the
source of truth; this file explains it. Changing any rule here (especially the palette) needs the
owner's approval.

## The canvas

- **480×270** logical pixels (`display/window/size/viewport_*`), scaled up with `stretch/mode="viewport"`
  and `aspect="expand"`: phones wider than 16:9 see more pool at the sides, never a stretched pixel.
- **Nearest-neighbour everywhere** (`default_texture_filter=0`). No smoothing, no sub-pixel motion in art.
  Whole-number scales only (cards and portraits draw players at 2× or 3×).
- **GL Compatibility renderer** on every platform (web, iOS, Android): effects must work there.

## Palette

The palette lives in code: `game/src/autoload/ui.gd` (UI, water, lanes, deck), `game/src/match/pool_art.gd`
(caps, ball, net, frame) and `PoloPlayer.SKIN` (six skin tones). `tools/art/palette_tool.py extract`
writes it to `art/palettes/pixel-polo.{gpl,hex,png}` (57 colours including the runtime skin shades
`skin.darkened(0.2)`) for art tools. **Do not edit those files by hand; do not add colours without approval.**

Character of the palette:
- **Saturated pool blues** carry the screen: `WATER 0869f5`, `WATER_DEEP 075ddc`, `WATER_LIGHT 1688ff`,
  `WATER_SHINE 8fd0f5`, with UI blues `BG 2a68f5`, `PANEL 1d4ab8` and deep `INK 06103a` for wells and text on gold.
- **Gold is the reward colour** (`GOLD ffd23f`, ball `ffd84a`): stars, coins, highlights, legendary.
- Status colours: `GOOD 7fe35f`, `BAD ff7a7a`, `WARN ffb13b`, `ACCENT 5cc8ff`, `PINK ff8cc0`.
- Deck/stands: warm greys `DECK e5e0d1`, `DECK_DARK c9c2ae`.

Lospec palettes in `art/palettes/lospec/` are **references** for exploring ramps (Apollo and Resurrect 64
sit closest to our blues). They are not approved for use in the game.

## Players

Swimmers are drawn by code (`PoolArt.draw_body`, `PlayerArt` for big versions), about 16 px wide in the pool:
- Seen from the side and above the waterline only: **cap with ear guards, face in profile, shoulders
  breaking the surface**, a darker band of water around the body, light ripples on the waterline.
- **No outlines** on swimmers; form comes from flat colour plus one shade (`skin.darkened(0.2)`).
- Light comes from the upper left.
- Caps: your team in its cap design (default `f2f2e9` with team trim), keepers always red (`CAP_KEEPER d9423b`).
- Looks vary by player (hair round the cap, facial hair, nose, brow, build) but are seeded from the
  player id, so a player always looks the same.

The demo athlete (`game/sandbox/athlete/`, made by `tools/art/make_demo_athlete.py`) follows these rules
at 24×24 and passes the palette lint. It is a toolchain demonstration, not approved production art.

## UI

- Fonts (all SIL OFL, in `game/assets/fonts/`): **Tiny5** for body text, **Jersey10** for big numbers and
  titles, **Silkscreen** for caps labels. Pixel sizes only (8, 16…).
- Chunky buttons: flat fill, 1 px white/light border, solid drop shadow (`SHADOW 123287`), no gradients.
- Cards and panels: dark `INK` frame, coloured inner border, name plates `PLATE 4b5068`.

## Motion and effects

- Animate in steps (hand-drawn frame timing, 8–12 fps feel), not smooth tweens on art. UI may tween
  position; it should land on whole pixels.
- Effects use the shared shader library (`game/sandbox/shaders/`): stepped, palette-coloured, cheap.
- Respect **Reduce Motion** (the game already has it): every new effect needs a still fallback.

## Rules for new art

1. Start in `game/sandbox/`, from the palette files, at 1× size.
2. Run `tools/art/palette_tool.py lint <png> --strict`: no off-palette colours, no half-transparent pixels.
3. Look at it in the game (agent bridge screenshot or `res://sandbox/showcase.tscn`) next to existing
   swimmers before calling it done.
4. Keep source: the script or spec that generates it, or an editable file (Aseprite/`.gpl`-based) once
   an editor is installed.

## Open decisions (need the owner)

- **Collectible player style**: keep the in-pool profile swimmer for cards, or add a larger card
  portrait style (e.g. 48×48 head-and-shoulders)? This decides how SpriteKiln or the Pillow pipeline is used.
- **Rarity language**: the sandbox card uses frame colour + `rarity_glow` (common silver, rare accent
  blue, epic pink, legendary gold), all existing palette colours. Approve or change.
- **Palette growth**: collectibles will likely want longer colour ramps (5–6 steps per material).
  Any new colour must be approved and added in code first.

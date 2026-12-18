# Third-party licences

Everything Pixel Polo uses or keeps that it did not create, with its licence and what it requires.
Policy: docs/ASSET_PIPELINE.md#third-party-assets.

## Shipped in the game

| Item | Licence | Requirement |
| --- | --- | --- |
| Godot Engine 4.7.2 | MIT (+ bundled third-party notices) | Include Godot's licence text in credits/about |
| Fonts: Tiny5, Jersey10, Silkscreen (`game/assets/fonts/`) | SIL Open Font License 1.1 | Keep the `*-OFL.txt` files with the fonts; don't sell the fonts alone |

No third-party art or audio ships today. Add a row here when any file moves from `art/third_party/` to `game/`.

## Development tools (not shipped)

| Tool | Licence | Where |
| --- | --- | --- |
| GUT 9.7.1 | MIT | `game/addons/gut/` (excluded from exports) |
| Godot Agent Kit 0.2.0 | MIT | Claude Code plugin; addon copy in `game/addons/agent_bridge/` (excluded from exports) |
| Playwright 1.66 / Playwright MCP 0.0.87 | Apache-2.0 | `tools/visual/node_modules/` |
| SpriteKiln 0.4.0 | MIT (examples CC0; showcase art all rights reserved, not used) | uv tool; files written by `spritekiln init` |
| ImageMagick, SoX, FFmpeg, pngquant, oxipng | Apache-2.0-style / GPL / LGPL-GPL / GPL-3 / MIT | Homebrew; used as programs only, nothing linked into the game |
| Tiled 1.12.2 | GPL-2 (maps you make are yours) | /Applications |
| Audacity 4.0.2 | GPL-3 (audio you make is yours) | /Applications |

Tool licences (including GPL) don't affect assets made with them.

## Asset library (`art/third_party/`, not shipped)

### Kenney (CC0 1.0, no attribution required)
Downloaded 2026-12-17 from kenney.nl; each pack's `License.txt` confirms CC0. List: `art/third_party/kenney/MANIFEST.md`
(pixel-ui-pack, input-prompts-pixel, particle-pack, interface-sounds, impact-sounds, casino-audio,
sports-pack, 1-bit-pack). Credit "Kenney (kenney.nl)" as a courtesy if used.

### OpenGameArt (CC0 1.0, no attribution required)
| Item | Author | Source |
| --- | --- | --- |
| 40 CC0 water / splash / slime SFX | rubberduck | https://opengameart.org/content/40-cc0-water-splash-slime-sfx |
| 6 Short water splashes | ezwa | https://opengameart.org/content/6-short-water-splashes |

Licence read from each item's page licence field on 2026-12-17; copies in each folder's `SOURCE.txt`.

### Palettes (`art/palettes/lospec/`, reference only)
Colour palettes are lists of colours and generally not copyrightable; credited to their creators:
Endesga 32 (ENDESGA), Resurrect 64 (Kerrie Lake), Apollo (AdamCYounis), Sweetie 16 (GrafxKid),
SLSO8 (Luis Miguel Maldonado), PICO-8 (palette of Lexaloffle's PICO-8, listed on Lospec; reference only).
Source: https://lospec.com/palette-list.

## Original work in this repo
The shader library (`game/sandbox/shaders/`), the demo athlete, card, effects and sounds in `game/sandbox/`,
and the scripts in `tools/` were written for Pixel Polo and are the project's own. No shader was copied
from godotshaders.com. Shaders from there may be adopted only if marked CC0 or MIT, and recorded here.

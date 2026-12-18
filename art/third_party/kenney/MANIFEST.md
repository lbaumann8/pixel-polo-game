# Kenney packs (CC0 1.0)

Downloaded with `tools/fetch_kenney.sh <slug>...` into `art/third_party/kenney/<slug>/` (git-ignored:
re-fetch on a new machine). Every pack's own `License.txt` was checked to say CC0 on 2026-12-17.
Nothing here is in the game yet: copy single files into `game/assets/` when a use is approved, and
remap them to the Pixel Polo palette first (docs/ASSET_PIPELINE.md#third-party-assets).

| Slug | Why we keep it | Size |
| --- | --- | --- |
| `pixel-ui-pack` | Pixel buttons, panels, 9-slices: reference for menu chrome | 324 KB |
| `input-prompts-pixel` | Touch / keyboard / gamepad prompt icons for tutorials | 3.3 MB |
| `particle-pack` | Spark, smoke, star, flare sprites for goals, reveals, celebrations | 15 MB |
| `interface-sounds` | Menu clicks, confirms, toggles | 1.1 MB |
| `impact-sounds` | Ball hits, posts, punches for blocks and saves | 1.2 MB |
| `casino-audio` | Card flips, chip stacks: pack opening and coin rewards | 1.0 MB |
| `sports-pack` | Balls, goals, field elements: arena reference | 2.6 MB |
| `1-bit-pack` | 16x16 1-bit icons and tiles: UI glyph reference | 712 KB |

Re-fetch all: `tools/fetch_kenney.sh pixel-ui-pack input-prompts-pixel particle-pack interface-sounds impact-sounds casino-audio sports-pack 1-bit-pack`
Kenney asks for nothing, but a donation (https://kenney.nl/donate) is a nice thank-you once any of it ships.

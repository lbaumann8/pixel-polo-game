# Pixel Polo shader library

Small, original canvas shaders written for this project (same licence as the game). Every one runs
on the **GL Compatibility** renderer (web + mobile), samples at most 8 texels, and steps its
animation in whole pixels or frames so it stays crisp at 480×270 with nearest filtering.

| Shader | Use | Cost |
| --- | --- | --- |
| `pixel_outline` | 1 px outline (4- or 8-neighbour) | 5–9 taps |
| `character_highlight` | Blinking rim + brighten on the selected player | 5 taps |
| `hit_flash` | Stepped flash to white on impacts | 1 tap |
| `ghost_trail` | Afterimage silhouettes for motion trails | 1 tap |
| `dissolve` | Pixel-grid dissolve with a burning edge | 1 tap + hash |
| `rarity_glow` | Card sheen sweep + shimmer, scaled per rarity | 1 tap |
| `water_surface` | Banded, stepped pool water for menus/cards | math only |
| `animated_bg` | Scrolling stripes + reveal pulse | math only |
| `env_light` | Floodlight gradient + vignette (multiply overlay) | math only |
| `crt_screen` | Optional scanlines + vignette | 1 screen read (keep optional) |

Demos: `res://sandbox/showcase.tscn`. Nothing in the shipped game uses these yet; adopting one in
production is a normal reviewed change. Third-party shaders (e.g. godotshaders.com) are reference
only unless their licence is CC0 or MIT and recorded in `docs/THIRD_PARTY_LICENSES.md`.

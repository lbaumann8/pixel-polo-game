---
name: pp-arena-design
description: Design a new Pixel Polo arena or pool environment (deck, stands, lighting, banners, night/outdoor variants). Use for arena, venue, pool layout or environment art requests.
---

# Arena design

1. Study the current arena: `game/src/match/arena_art.gd`, `pool_art.gd`, `water_art.gd`, `crowd_art.gd`
   (code-drawn) and screenshots of a match.
2. Block out the layout in Tiled with 16 px tiles in palette colours; render headlessly:
   `/Applications/Tiled.app/Contents/MacOS/tmxrasterizer arena.tmx arena.png` and view it at 3x.
3. Lighting/mood: try `env_light.gdshader` (floodlight gradient + vignette) and `water_surface.gdshader` in a
   sandbox scene; keep the pool readable: players and ball must out-contrast everything.
4. Reference props: `art/third_party/kenney/sports-pack` (CC0), remapped to the palette before any use.
5. Performance: every arena layer drawn per frame costs a lot on web (see VISUAL_TESTING.md perf
   findings). Prefer static layers baked to textures. Re-run `npx playwright test tests/perf.spec.ts`.
6. Deliver as a sandbox scene + screenshots; production integration only after approval.

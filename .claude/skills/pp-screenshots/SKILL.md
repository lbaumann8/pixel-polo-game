---
name: pp-screenshots
description: Capture Pixel Polo screenshots of the native game, a specific scene, or the web build on desktop and phone viewports. Use when asked for screenshots, captures or to look at a screen.
---

# Screenshots

- Native game / any scene: `godot` MCP → `game_launch {project: "game", resolution: "1440x810", scene?}` →
  navigate with `game.input` → `screenshot {target: "game", max_width: 1440}` (saved in Godot's user dir; copy
  into `screenshots/<topic>/` with a descriptive name) → `game_stop`.
- Web build, real devices' viewports: `cd tools/visual && npx playwright test -g "boots"` (shots in
  `out/test-results/*/`), or the `playwright` MCP: `browser_resize`, `browser_navigate http://127.0.0.1:8791/`
  (serve `build/web` with `python3 -m http.server 8791 --bind 127.0.0.1 --directory build/web`),
  `browser_mouse_click_xy`, `browser_take_screenshot {filename: "tools/visual/out/mcp/<name>.png"}`.
- Frame-exact stills of animated scenes: `tools/record.sh <scene> 2 <name>` then
  `ffmpeg -ss 1.0 -i marketing/captures/<name>.mp4 -frames:v 1 still.png`.
- Always open and look at each screenshot before describing it.

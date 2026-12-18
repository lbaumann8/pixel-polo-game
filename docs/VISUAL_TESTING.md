# Visual and gameplay testing

Four layers, from fastest to broadest. Run the first two on every change; the browser suite before
anything reaches the web build.

| Layer | Command | Time | Catches |
| --- | --- | --- | --- |
| GUT unit/integration | `$GODOT_BIN --headless --path game -s addons/gut/gut_cmdln.gd` | ~1 s | Logic (score, clock, coins), asset loading, dev-tool isolation |
| Existing headless suite | `$GODOT_BIN --headless --path game -- --test all` | 15+ min | The game's own broad checks (see "Current state" below) |
| Live game via agent bridge | `godot` MCP tools (`game_launch`, `game`, `screenshot`, `logs`) | seconds | Real input, runtime state, screenshots, runtime errors |
| Browser (Playwright) | `cd tools/visual && npx playwright test` | ~1 min | Web boot, console errors, taps, mobile viewports, pixel regressions, frame rate |

## GUT

Tests live in `game/tests/gut/` (`unit/`, `integration/`), named `test_*.gd`, extending `GutTest`.
Config: `game/.gutconfig.json` (writes JUnit XML to `user://gut_junit.xml`). Current: 23 tests, all pass.
Next suites to add: player movement (`Swimmer`), save round-trips (`Career`), pack opening and collectible
attributes when those systems exist. Keep randomness seeded.

## Driving the real game (agent bridge)

```text
tools/agent_bridge.sh on                    # once per machine; restart the editor if it's open
game_launch {project: game, resolution: "1440x810"}        # or scene: res://sandbox/showcase.tscn
game {command: "game.ui"}                                  # visible buttons, text, positions
game {command: "game.input", args: {events: [{click: [240, 226]}, {wait: 1}, {key: "Enter"}]}}
screenshot {target: "game", max_width: 1440}
game {command: "game.stats"}                               # fps, draw calls, nodes, orphans, memory
logs {source: "game", errors_only: true}
game_stop {}
```

Input coordinates are in the 480×270 viewport (the screenshot reply gives the scale). Route used for
gameplay captures: title → HOW TO PLAY `(240,226)` → PASSING `(310,56)` → `Enter` ×3 = in the pool.

## Browser suite (`tools/visual/`)

Projects: `desktop-chromium` (1440×810), `iphone-landscape-webkit` (iPhone 15), `android-landscape-chromium`
(Pixel 7). It serves `build/web` (override with `WEB_BUILD=…` or `BASE_URL=https://…`).

- `smoke.spec.ts`: boots, draws a real frame, **no console errors**, boot under 45 s; HOW TO PLAY opens on
  tap. The tap must change far more of the screen than the idle animation does on its own.
- `visual.spec.ts`: Learn WP screen vs `tests/__baselines__/<project>/learn-wp.png` with **zero pixel
  tolerance** (the screen is deterministic; checked: a 4-pixel change fails). After an approved visual
  change: `npm run test:update -- -g visual`, then look at the new baselines before committing.
- `perf.spec.ts`: 5 s of `requestAnimationFrame` on the title screen; fails if fps drops > 20% or the worst
  frame grows > 50% vs `tests/perf-baseline.json`.

Reports: `npx playwright show-report out/report`. Traces are kept for failures.

## Screenshots and comparisons

- Game: agent bridge `screenshot`, or the Playwright MCP / suite for the web build.
- Before/after: `tools/visual/compare.sh before.png after.png out_prefix` → side-by-side with changed pixels
  in red and an exact changed-pixel count. Compare **still** frames: animated scenes (water, crowd) change
  every frame, so diff the same moment (Movie Maker captures are frame-exact) or a static screen.
- Keep reference shots in `screenshots/` with a descriptive name.

## Visual audit checklist

1. Pixels: no blur (half-alpha), no non-integer scaling, no shimmer when moving.
2. Palette: `palette_tool.py lint --strict` on new art; nothing off-palette on screen.
3. Text: no clipping or overlap at 480×270 and on the widest phone aspect; readable over water.
4. Hierarchy: the one thing to tap is the brightest/goldest thing on screen.
5. Motion: stepped, readable, Reduce Motion fallback exists.
6. Mobile: notch-safe (viewport-fit=cover), touch targets ≥ 16 art px.
7. Errors: `logs errors_only` empty; browser console empty.

## Current state (2026-12-17)

### Known performance findings

The **web build runs at about 35 fps in Chromium and 53 fps in WebKit on an Apple M4 GPU, with 75–230 ms
hitches on the title screen**. The same screen runs at 500+ fps natively. Likely cause (not yet profiled):
per-frame code drawing (`_draw` with many `draw_rect` calls for swimmers, water and crowd) in GDScript,
which runs much slower as single-threaded WebAssembly. Worth profiling before adding more effects;
caching static layers (crowd, deck) into textures is the usual fix. The perf test's baseline records these
numbers so things don't silently get worse.

### Existing headless suite

Run with a 30-minute limit on both the pre-tooling checkpoint and this branch: **identical results**
(225 FAIL lines, 37 script errors, same FAIL set line for line). The suite never finishes: after
`tests/lead_pass_test.gd` fails to compile (missing `CounterDrill`), `test_runner.gd:799` calls `.new()`
on the failed script and the run stalls until the limit. Also failing: a script error in
`src/ui/screens/player.gd:121` (`team` called on null), save round-trip and store purchase checks,
balance targets, and `tests/hot_reveal_shots.gd:33` (duplicate variable `st`, doesn't compile).
These predate the toolchain work; fixing them is separate work. Until then, compare FAIL lines
before/after a change rather than expecting a clean run.

### Visual defects seen

- Learn WP screen: "0 / 17 TUTORIALS DONE" is clipped by the bottom edge of its panel (all three devices).

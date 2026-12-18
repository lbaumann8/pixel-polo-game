# Development toolchain

What is installed for building, testing and polishing Pixel Polo, how each piece is wired into
Claude Code, and how to check it still works. Set up and verified on 2026-12-17 on an Apple M4
MacBook Air (macOS 27.2.1, 16 GB) on the `tooling/dev-environment` branch (checkpoint tag
`checkpoint/pre-tooling-2026-12-17` marks the state before).

## At a glance

| Tool | Version | Status | Used for |
| --- | --- | --- | --- |
| Godot | 4.7.2 stable | Already installed (`~/Downloads/Godot.app`) | Engine, headless tests, exports, Movie Maker |
| Godot Agent Kit | 0.2.0 (`41b7392`) | Installed and verified | Claude ↔ Godot: run the game, input, screenshots, logs, scene edits |
| GUT | 9.7.1 | Installed and verified | GDScript unit/integration tests (`game/tests/gut/`) |
| Playwright | 1.66.0 (Chromium 160, WebKit 27.2) | Installed and verified | Web build tests, screenshots, mobile viewports, perf, visual regression |
| Playwright MCP | 0.0.87 | Installed, verified (awaits your one-time approval) | Claude drives the web build in a browser |
| SpriteKiln | 0.4.0 (+MCP) | Installed with limitations | Procedural 3D → pixel-art character sprites, Godot export |
| ImageMagick | 7.1.2-38 | Installed and verified | Sprite sheets, scaling, palette remaps, image diffs |
| Pillow | 13.0.0 (via `uv run --with pillow`) | Verified | Scripted pixel art (`tools/art/`) |
| pngquant / oxipng | 3.0.3 / 10.2.1 | Installed and verified | Lossy / lossless PNG optimisation |
| SoX | 14.4.2 | Installed and verified | Audio conversion, layering, loudness, spectrograms |
| FFmpeg | 9.1 | Upgraded and verified | Encoding captures to MP4/GIF |
| sfxr synth (Agent Kit `sfx.py`) | kit 0.2.0 | Verified | Replaces Bfxr: scripted retro SFX |
| Tiled | 1.12.2 | Installed and verified | Arena/tile layout; `tmxrasterizer` renders maps to PNG |
| Audacity | 4.0.2 | Installed (GUI only) | Manual audio editing |
| Aseprite + Claude plugin | n/a | **Requires approval** (paid) | Live pixel-art editing by Claude |
| LibreSprite 1.3 / Pixelorama 1.2.1 | n/a | Not installed (fail Gatekeeper) | Free GUI pixel editors |
| Blender | n/a | Skipped | SpriteKiln covers procedural characters without it |

## Claude Code integration

Project-scoped, committed with the repo:

- `.claude/settings.json`: enables the Godot Agent Kit plugin (marketplace `Godot4-Addons/godot-agent-kit`)
  and allows a small set of read-only / local tools without prompting (compare, record, palette lint,
  Playwright screenshots/navigation, SpriteKiln validate/preview). Nothing destructive is pre-allowed.
- `.mcp.json`: `playwright` (from `tools/visual/node_modules`, headless, isolated profile, no download
  at launch) and `spritekiln` (`uv tool run --offline`). Claude Code asks you once to approve each.
- `.claude/skills/pp-*`: Pixel Polo workflows (see CLAUDE.md). `.claude/skills/spritekiln*` and
  `.claude/agents/` were written by `spritekiln init`.
- `CLAUDE.md`: ground rules and commands.

Local only (git-ignored):

- `.claude/settings.local.json`: `GODOT_BIN` and `GODOT_PROJECT` for the Godot MCP server.
- `game/override.cfg`: switches the agent bridge on (`tools/agent_bridge.sh on|off|status`).

The Godot plugin runs Node and listens on `127.0.0.1:6550` (editor) / `6551` (game) only. The game-side
bridge only listens when the game is launched from the editor or with `--agent-bridge`; it is never in
exports (see "How dev tools are kept out of builds").

## How dev tools are kept out of builds

| Mechanism | Covers |
| --- | --- |
| Export presets exclude `tests/*`, `sandbox/*` (all) and `addons/*` (Web, Android) or `addons/gut/*`, `addons/agent_bridge/*` (iOS) | GUT, agent bridge, demos, tests |
| Agent bridge is enabled only by git-ignored `game/override.cfg`, never `project.godot` | Autoload can't reach an export |
| `tests/gut/unit/test_dev_tooling_isolation.gd` | Fails if `project.godot` ever references `agent_bridge`/GUT, or a preset loses an exclusion |

Verified: a Web export made with `override.cfg` present is byte-for-byte the size of the existing build
(19,413,844-byte `.pck`), contains no bridge or GUT files, and boots cleanly in the browser test.

## Verify everything (≈3 minutes)

```bash
G=~/Downloads/Godot.app/Contents/MacOS/Godot
$G --headless --path game -s addons/gut/gut_cmdln.gd             # GUT: 23 tests
(cd tools/visual && npx playwright test)                          # browser: 12 tests (needs build/web)
tools/agent_bridge.sh status                                      # bridge on/off, ports
claude mcp list                                                   # godot / playwright / spritekiln
uv run --quiet --with pillow python3 tools/art/palette_tool.py lint game/sandbox/athlete/athlete_sheet.png --strict
tools/record.sh res://sandbox/showcase.tscn 3 smoke               # Movie Maker → MP4 + GIF
spritekiln --version; magick --version | head -1; sox --version; ffmpeg -version | head -1
```

## Tool notes and limitations

**Godot Agent Kit.** Claude can launch the game or any scene, send taps/keys/actions, click nodes by
path, wait on conditions, read live state, take screenshots and read logs. Many UI nodes have
auto-generated names (`@Control@12`), so tests should click by coordinates or by names you add in code.
Kit says macOS is "untested"; everything used here worked on 4.7.2/macOS. The kit's Kenney downloader
is broken by a kenney.nl change; use `tools/fetch_kenney.sh`. Its AI-generation script needs paid API
keys: not configured.

**GUT** runs beside the existing headless suite (`-- --test all`), which is unchanged.

**Playwright.** Chromium projects render with the real GPU (`--use-angle=metal`); default headless
SwiftShader gives meaningless performance numbers. The perf test guards against regressions from a
recorded baseline, not an absolute target (see VISUAL_TESTING.md).

**SpriteKiln.** Works end to end (94-frame render in 10 s, Godot export imports cleanly). Limitations:
(1) the project's art style isn't recorded yet. Its first-run interview should be done with you, and its
default `gothic` palette and 3/4 top-down view don't match Pixel Polo. (2) Exported scenes use the
SpriteKiln addon script; Web/Android exclude `addons/*`, so production use needs plain SpriteFrames
or an export exception. (3) It builds characters from 3D primitives, which suits full-body views better
than Pixel Polo's half-submerged swimmers.

**Audio.** `tools/gen_audio.py` (already in the repo) stays the house synth. `sfx.py` (sfxr port) is for
quick exploration; `tools/audio_match.sh` converts anything to the house format (22,050 Hz mono 16-bit,
about −14 dB RMS, peak ≤ −3 dBFS). Bfxr itself needs Adobe AIR (discontinued) and has no CLI.

**Recording.** `tools/record.sh` uses Godot Movie Maker in lossless PNG-sequence mode (the default AVI
mode is MJPEG and blurs pixel art), then FFmpeg with nearest-neighbour upscaling.

**Tiled.** `tmxrasterizer arena.tmx out.png` (in `/Applications/Tiled.app/Contents/MacOS/`) renders
maps headlessly, so Claude can check a layout without opening the app.

**Disk.** The Mac had 7.4 GB free at the start; npm cache, Xcode DerivedData and iOS DeviceSupport were
cleared (≈33 GB) with your OK. Playwright's browser cache holds older builds from other projects (2 GB).

## Not installed, and why

- **Aseprite** costs about $20 (Steam / aseprite.org) and is needed by the OpenScaleOrg Claude plugin,
  which drives Aseprite's Lua API live. The plugin was reviewed (MIT, local-only websocket, standard deps)
  and is ready to install with `/plugin marketplace add OpenScaleOrg/Aseprite-Plugin` then
  `/plugin install aseprite@openscale` once Aseprite is on the machine. Building Aseprite from source is
  free for personal use but slow (Skia, ~2 GB).
- **LibreSprite 1.3** is a free fork, but its macOS build is ad-hoc signed and rejected by Gatekeeper,
  and its JavaScript scripting is incompatible with the Aseprite plugin. **Pixelorama** is disabled in
  Homebrew for the same Gatekeeper reason. Installing either means overriding Gatekeeper: your call.
- **Blender** (~1 GB+) duplicates what SpriteKiln and the scripted pipeline already do for 2D sprites.

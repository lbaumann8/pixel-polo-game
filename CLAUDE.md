# Pixel Polo: instructions for Claude

Retro college water polo game (Godot 4.7.2, GDScript, GL Compatibility, 480x270 canvas with nearest
filtering). Design notes: `docs/DESIGN.md`, spec: `docs/SPEC.md`. Tooling: `docs/DEVELOPMENT_TOOLCHAIN.md`.

## Ground rules
- Never push to `main` or deploy (every push to `main` publishes GitHub Pages). Work on a branch.
- Don't change core gameplay, balance or the colour palette (`game/src/autoload/ui.gd`,
  `game/src/match/pool_art.gd`) without the user's approval. Art direction: `docs/ART_DIRECTION.md`.
- New art, effects and audio start in `game/sandbox/` (never exported). Promote to `game/assets/` or
  `game/src/` only when the user approves. Third-party files live in `art/third_party/` until then.
- Only CC0 / MIT / OFL-style assets that allow commercial use; record each in `docs/THIRD_PARTY_LICENSES.md`.
  No assets from other commercial games.
- Never call a visual change good without looking at a screenshot of it.

## Paths and commands
- Godot: `~/Downloads/Godot.app/Contents/MacOS/Godot` (`$GODOT_BIN` in Claude sessions). Project: `game/`.
- Existing headless suite: `$GODOT_BIN --headless --path game -- --test all` (slow; see VISUAL_TESTING.md for its current failures).
- GUT unit tests: `$GODOT_BIN --headless --path game -s addons/gut/gut_cmdln.gd` (`game/tests/gut/`).
- Browser tests (web build in `build/web`, made by `tools/export_web.sh`): `cd tools/visual && npx playwright test`.
- Agent bridge for the `godot` MCP tools: `tools/agent_bridge.sh on|off|status` (writes the git-ignored
  `game/override.cfg`; project.godot must never reference `agent_bridge`).
- Art: `tools/art/` (Pillow scripts, run with `uv run --with pillow python3 ...`), palettes in `art/palettes/`.
- Audio: `tools/gen_audio.py` (house chiptune synth) and `tools/audio_match.sh` (house format/loudness).
- Footage: `tools/record.sh [scene] [seconds] [name]` -> `marketing/captures/`.
- Compare images: `tools/visual/compare.sh before.png after.png [out_prefix]`.

## MCP servers (project)
- `godot` (Godot Agent Kit plugin): launch the game, input, screenshots, logs, scene edits, GDScript exec.
  Screenshots land in Godot's user dir; the reply gives the path.
- `playwright`: drive the web build in a headless browser. Pass screenshot filenames under
  `tools/visual/out/mcp/` (relative names are written to the repo root).
- `spritekiln`: procedural 3D-to-pixel character sprites (`spritekiln.toml`, specs in `art/specs/`).

## Skills
`pp-new-player-character`, `pp-character-animation`, `pp-player-card`, `pp-arena-design`,
`pp-visual-effect`, `pp-sound-effect`, `pp-gameplay-tests`, `pp-screenshots`, `pp-visual-audit`,
`pp-before-after`, `pp-marketing-footage` (in `.claude/skills/`).

<!-- spritekiln:begin (generated from docs/agent by spritekiln; edit the sources, not this block) -->
## SpriteKiln assets
Sprites in this project are made with SpriteKiln: a YAML spec (skeleton, SDF primitives, materials, palette,
animations) is rendered into animated 8-direction pixel art (atlas + JSON + normal/emissive maps).

Read before working on an asset: `.spritekiln/agent/workflow.md` (commands and the working loop), `.spritekiln/agent/style.md` (the
project's art style) and `.spritekiln/agent/spec.md` (the spec format). Then, as needed: `.spritekiln/agent/modeling.md`,
`.spritekiln/agent/splash-to-model.md`, `.spritekiln/agent/animation.md`, `.spritekiln/agent/art-direction.md` and `.spritekiln/agent/recipe.md` (the modeler → art
director → animator recipe).

Rules that matter:
- Art style first: run `spritekiln style` before the first asset of a session. If no style is recorded,
  interview the user with the questions of `.spritekiln/agent/style.md` and record the answers before generating
  anything. Follow the recorded style in every asset; change it only when the user explicitly asks.
- Run `spritekiln validate <spec>` after every edit; problems come with file:line:column.
- Iterate with `spritekiln pose <spec> --dirs all` (about 1 s per direction); `spritekiln render` only at the end.
  After an edit to a model you have already seen whole, `--changes` shows only the directions that changed.
- Tie each `must_keep` trait of the `brief` to its parts in `review.keep`: QA then says where it stops reading.
- Judge a clip's motion on `spritekiln arcs <spec> --anim <clip>` before its contact sheet.
- A character's head and hair are decided in its `brief.head` and judged up close with
  `spritekiln pose <spec> --focus head --dirs all`: on a normal preview a face is a few pixels.
- Never call something visual good without looking at the PNG. If you cannot see images, use the numbers of
  `spritekiln review` (value, contrast, pixels per material, IoU) and `qa.json`.
- Keep the camera pitch, light and `camera.scale` shared by every asset of the game.
- Outputs under `out/` are generated: never edit them.
- `spritekiln export <spec>` hands a render to the engine configured in `spritekiln.toml`.
- With an MCP client, `spritekiln mcp` serves these operations as tools that return images and JSON.

Claude Code: skills `spritekiln`, `spritekiln-splash-to-model`, `spritekiln-animation`; agents `character-modeler`, `animator`, `pixel-art-director` (see `recipe.md` for the order; send an art director's fixes to the agent that made the model or the clips, with SendMessage, instead of starting a new one).
<!-- spritekiln:end -->

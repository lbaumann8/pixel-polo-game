---
name: pp-gameplay-tests
description: Run and write Pixel Polo gameplay tests: GUT unit tests, the existing headless suite, live agent-bridge play-tests and browser tests. Use when asked to test, verify, or check for regressions.
---

# Gameplay tests

Fast loop:
```bash
G=$GODOT_BIN
$G --headless --path game -s addons/gut/gut_cmdln.gd                       # GUT (seconds)
$G --headless --path game -s addons/gut/gut_cmdln.gd -gselect=test_match_state.gd
(cd tools/visual && npx playwright test)                                    # browser (needs build/web)
```
Broad: `$G --headless --path game -- --test all` (15+ min; it already has known failures, listed in
`docs/VISUAL_TESTING.md`; compare FAIL lines before/after instead of expecting zero).

Writing GUT tests: `game/tests/gut/unit/test_<system>.gd`, `extends GutTest`, pure objects where possible
(`MatchState.new()`, `CoinVault.new()`), seeded randomness, no writes to real saves (use fresh objects or
`user://` test paths and clean up).

Live play-test: `tools/agent_bridge.sh on`, then `game_launch`, `game.ui`, `game.input` sequences with
`until`/`assert`, `screenshot`, `logs errors_only`, `game_stop`. Report what you saw with screenshots.

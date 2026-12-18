# GUT tests

Unit tests written with [GUT 9.7.1](https://github.com/bitwes/Gut) (MIT, `addons/gut/`).
They sit beside the existing headless suite (`tests/test_runner.gd`, run with `-- --test all`),
which is unchanged. Neither runner picks up the other's files.

```bash
GODOT=~/Downloads/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path game -s addons/gut/gut_cmdln.gd          # all GUT tests (uses .gutconfig.json)
$GODOT --headless --path game -s addons/gut/gut_cmdln.gd -gselect=test_match_state.gd
```

Layout (`test_*.gd`, one file per system):

| Folder | For |
| --- | --- |
| `unit/` | Pure logic: scoring, match clock, currency, save round-trips, player attributes |
| `integration/` (add when needed) | Systems working together: a simulated match, a season, a save/load cycle |

Planned suites: player movement, save data, pack opening, collectible player attributes.
`tests/*` is excluded from every export preset, so none of this ships.

---
name: pp-player-card
description: Create or restyle a Pixel Polo collectible player card (rarity, stats, portrait, frame) and render it for review. Use for card design, rarity tiers, pack-reveal visuals or card art.
---

# Player card

- Component: `game/sandbox/card/player_card.gd` (96x136 at 1x, UI palette + fonts). Render via
  `SandboxPlayerCard.make_glowing(parent, pos, setup)` → SubViewport texture + `rarity_glow.gdshader`.
- Rarity tiers today: common/rare/epic/legendary = frame colour + glow strength (palette colours only).
  New tiers or colours need approval (`docs/ART_DIRECTION.md` open decisions).
- Layout rules: everything on whole pixels; text in Tiny5 8 px / Jersey10 16 px; leave 2 px between rows;
  the overall number is the brightest element after the rarity frame.
- Review: launch `res://sandbox/showcase.tscn` (or a card-only scene) with `game_launch`, screenshot, look for
  overlaps and clipping, fix, re-shoot, and show before/after with `tools/visual/compare.sh`.
- Add or extend `tests/gut/integration/test_sandbox_assets.gd` for new card behaviour.

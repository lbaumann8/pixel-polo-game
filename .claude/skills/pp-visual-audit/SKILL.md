---
name: pp-visual-audit
description: Perform a visual quality audit of Pixel Polo screens: find graphical defects, clipping, off-palette colours, blur, readability and mobile layout problems, and performance hitches. Use for polish passes or 'does this look right' questions.
---

# Visual quality audit

1. Capture the screens in scope on desktop and both phone projects (`pp-screenshots`).
2. Walk the checklist in `docs/VISUAL_TESTING.md#visual-audit-checklist` for each shot; zoom (crop and
   scale 3x nearest with `magick in.png -crop WxH+X+Y -filter point -resize 300% out.png`) on anything doubtful.
3. Lint new or changed art: `palette_tool.py lint --strict`.
4. Performance: `game {command: "game.stats"}` natively; `npx playwright test tests/perf.spec.ts` for web.
5. Errors: agent bridge `logs errors_only`, browser console (smoke test).
6. Report: a table of defects (screen, what, where with a cropped screenshot, severity, suggested fix).
   Don't fix gameplay or palette issues without approval; known ones are listed in VISUAL_TESTING.md.

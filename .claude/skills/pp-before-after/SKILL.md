---
name: pp-before-after
description: Compare Pixel Polo graphics before and after a change: side-by-side images, exact changed-pixel counts, and visual-regression baselines. Use when showing the effect of a visual change or checking nothing else moved.
---

# Before/after comparison

1. Capture "before" first, at the same moment/state you will capture "after" (static screen, same
   resolution; for animated scenes use Movie Maker frames at the same timestamp).
2. Make the change, capture "after" the same way.
3. `tools/visual/compare.sh before.png after.png screenshots/<topic>/<name>` → side-by-side
   (before | after | changes in red) + exact count. Open the image and look.
4. Unexpected red outside the intended area = a regression: investigate before continuing.
5. Web screens with baselines: `cd tools/visual && npx playwright test -g visual`. If the change is approved,
   update baselines (`npm run test:update -- -g visual`) and look at the new PNGs before committing.

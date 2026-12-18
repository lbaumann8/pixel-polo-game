import { test, expect } from '@playwright/test';
import { bootGame } from './helpers';

// Visual regression: the HOW TO PLAY (Learn WP) screen is static, so it is compared pixel for pixel
// against a stored baseline (tests/__baselines__/<project>/). Update deliberately after an approved
// visual change: npm run test:update -- -g "visual"
test('visual: Learn WP screen matches its baseline', async ({ page }, info) => {
  const canvas = await bootGame(page);
  await page.waitForTimeout(1500);
  const box = (await canvas.boundingBox())!;
  const x = box.x + box.width * 0.5, y = box.y + box.height * 0.873;
  if (info.project.use.hasTouch) await page.touchscreen.tap(x, y); else await page.mouse.click(x, y);
  await page.waitForTimeout(4000);   // touch taps leave a short settle (Android): wait it out
  // Zero tolerance: this screen renders identically run to run; any changed pixel is a real change.
  await expect(page).toHaveScreenshot('learn-wp.png', { maxDiffPixels: 0 });
});

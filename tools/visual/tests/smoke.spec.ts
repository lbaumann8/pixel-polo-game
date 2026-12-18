import { test, expect } from '@playwright/test';
import { bootGame, captureConsole, diffRatio, imageStats } from './helpers';

// Errors the Godot web shell or browsers emit that are not game defects.
const IGNORED = [/AudioContext was not allowed to start/i, /favicon/i];

test('boots, draws a real frame and logs no errors', async ({ page }, info) => {
  const log = captureConsole(page);
  const t0 = Date.now();
  await bootGame(page);
  const bootMs = Date.now() - t0;
  const shot = await page.screenshot({ path: info.outputPath('boot.png') });
  const stats = imageStats(shot);
  await info.attach('boot-metrics', { body: JSON.stringify({ bootMs, ...stats }, null, 2), contentType: 'application/json' });
  await info.attach('console', { body: log.all.join('\n'), contentType: 'text/plain' });
  console.log(`[${info.project.name}] boot ${bootMs} ms, ${stats.colours} colours, ${stats.width}x${stats.height}`);

  expect(stats.colours, 'frame should not be a flat fill').toBeGreaterThan(8);
  const real = log.errors.filter((e) => !IGNORED.some((re) => re.test(e)));
  expect(real, 'console errors').toEqual([]);
  expect(bootMs, 'boot time budget').toBeLessThan(45_000);
});

test('HOW TO PLAY opens on tap (beyond background animation noise)', async ({ page }, info) => {
  const canvas = await bootGame(page);
  await page.waitForTimeout(1500); // let intro tweens settle
  // Baseline: how much the animated title background changes by itself.
  const a = await page.screenshot();
  await page.waitForTimeout(1500);
  const before = await page.screenshot({ path: info.outputPath('before-tap.png') });
  const noise = diffRatio(a, before);

  // HOW TO PLAY sits at the horizontal centre, ~87% down the canvas on every aspect ratio we ship.
  const box = (await canvas.boundingBox())!;
  const x = box.x + box.width * 0.5, y = box.y + box.height * 0.873;
  if (info.project.use.hasTouch) await page.touchscreen.tap(x, y);
  else await page.mouse.click(x, y);
  await page.waitForTimeout(1500);
  const after = await page.screenshot({ path: info.outputPath('after-tap.png') });
  const ratio = diffRatio(before, after);
  console.log(`[${info.project.name}] idle noise ${(noise * 100).toFixed(1)}%, after tap ${(ratio * 100).toFixed(1)}%`);
  expect(ratio, 'tapping HOW TO PLAY should change far more than idle animation').toBeGreaterThan(noise + 0.15);
});

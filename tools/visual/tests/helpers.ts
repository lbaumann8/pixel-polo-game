import { Page, expect } from '@playwright/test';
import { PNG } from 'pngjs';

/** Collects console errors and uncaught page errors for later assertions. */
export function captureConsole(page: Page) {
  const errors: string[] = [];
  const all: string[] = [];
  page.on('console', (m) => {
    all.push(`[${m.type()}] ${m.text()}`);
    if (m.type() === 'error') errors.push(m.text());
  });
  page.on('pageerror', (e) => errors.push(`pageerror: ${e.message}`));
  return { errors, all };
}

/** Loads the game and waits until Godot has hidden its loading overlay and the canvas is drawing. */
export async function bootGame(page: Page) {
  await page.goto('/');
  const canvas = page.locator('canvas#canvas');
  await expect(canvas).toBeVisible();
  // Godot's web shell hides #status once the engine has started.
  await expect(page.locator('#status')).toBeHidden({ timeout: 60_000 });
  await waitForNonBlank(page);
  return canvas;
}

/** Stats for a PNG buffer: distinct colours and the share of the most common colour. */
export function imageStats(buf: Buffer) {
  const png = PNG.sync.read(buf);
  const counts = new Map<number, number>();
  for (let i = 0; i < png.data.length; i += 4) {
    const key = (png.data[i] << 16) | (png.data[i + 1] << 8) | png.data[i + 2];
    counts.set(key, (counts.get(key) ?? 0) + 1);
  }
  const total = png.width * png.height;
  const top = Math.max(...counts.values());
  return { width: png.width, height: png.height, colours: counts.size, dominantShare: top / total };
}

/** Polls the screen until it shows a real frame (not a flat fill). */
export async function waitForNonBlank(page: Page, timeoutMs = 45_000) {
  const end = Date.now() + timeoutMs;
  let last = { colours: 0, dominantShare: 1 };
  while (Date.now() < end) {
    last = imageStats(await page.screenshot());
    if (last.colours > 8 && last.dominantShare < 0.95) return last;
    await page.waitForTimeout(500);
  }
  throw new Error(`Screen still blank after ${timeoutMs}ms: ${JSON.stringify(last)}`);
}

/** Fraction of pixels that differ between two same-sized PNG buffers. */
export function diffRatio(a: Buffer, b: Buffer) {
  const pa = PNG.sync.read(a), pb = PNG.sync.read(b);
  if (pa.width !== pb.width || pa.height !== pb.height) return 1;
  let diff = 0;
  for (let i = 0; i < pa.data.length; i += 4) {
    if (pa.data[i] !== pb.data[i] || pa.data[i + 1] !== pb.data[i + 1] || pa.data[i + 2] !== pb.data[i + 2]) diff++;
  }
  return diff / (pa.width * pa.height);
}

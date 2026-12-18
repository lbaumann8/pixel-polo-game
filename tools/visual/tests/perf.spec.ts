import { test, expect } from '@playwright/test';
import { bootGame } from './helpers';
import baseline from './perf-baseline.json';

// Frame pacing in the browser: counts requestAnimationFrame callbacks for 5 s on the title screen
// (animated swimmers + water) and records the worst frame gap. Results are attached to the report
// so runs can be compared over time (docs/VISUAL_TESTING.md#performance).
// It fails on a REGRESSION against tests/perf-baseline.json (fps down >20%, worst frame up >50%),
// not on an absolute target: today's web build is below 60 fps and that is tracked separately.
test('title screen holds its frame rate', async ({ page }, info) => {
  await bootGame(page);
  await page.waitForTimeout(1000);
  const m = await page.evaluate(() => new Promise<{ fps: number; worstMs: number; over33: number; heapMb: number }>((done) => {
    const gaps: number[] = [];
    let last = performance.now();
    const start = last;
    const tick = (t: number) => {
      gaps.push(t - last); last = t;
      if (t - start < 5000) requestAnimationFrame(tick);
      else {
        const mem = (performance as any).memory?.usedJSHeapSize ?? 0;
        done({ fps: gaps.length / ((t - start) / 1000), worstMs: Math.max(...gaps.slice(1)), over33: gaps.filter((g) => g > 33.4).length, heapMb: mem / 1048576 });
      }
    };
    requestAnimationFrame(tick);
  }));
  console.log(`[${info.project.name}] ${m.fps.toFixed(1)} fps, worst frame ${m.worstMs.toFixed(1)} ms, ${m.over33} frames over 33 ms, JS heap ${m.heapMb.toFixed(0)} MB`);
  await info.attach('perf', { body: JSON.stringify(m, null, 2), contentType: 'application/json' });
  const base = (baseline as Record<string, { fps: number; worstMs: number }>)[info.project.name];
  test.skip(!base, `no perf baseline for ${info.project.name}`);
  expect(m.fps, `fps vs baseline ${base.fps}`).toBeGreaterThan(base.fps * 0.8);
  expect(m.worstMs, `worst frame vs baseline ${base.worstMs} ms`).toBeLessThan(base.worstMs * 1.5 + 20);
});

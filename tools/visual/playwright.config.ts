import { defineConfig, devices } from '@playwright/test';
import path from 'node:path';

// Serves an existing web export (default ../../build/web, made by tools/export_web.sh).
// Override with WEB_BUILD=/path/to/export or BASE_URL=https://... to test a deployed build.
const WEB_BUILD = path.resolve(__dirname, process.env.WEB_BUILD ?? '../../build/web');
const PORT = Number(process.env.PORT ?? 8791);
// Render WebGL on the real GPU (Metal on Apple silicon) instead of SwiftShader, so perf numbers mean something.
const GPU_ARGS = ['--use-angle=metal', '--enable-gpu', '--ignore-gpu-blocklist'];
const BASE_URL = process.env.BASE_URL ?? `http://127.0.0.1:${PORT}`;

export default defineConfig({
  testDir: './tests',
  outputDir: './out/test-results',
  snapshotPathTemplate: '{testDir}/__baselines__/{projectName}/{arg}{ext}',
  timeout: 90_000,
  expect: { timeout: 30_000, toHaveScreenshot: { maxDiffPixelRatio: 0.01 } },
  fullyParallel: false,
  workers: 1,
  reporter: [['list'], ['html', { outputFolder: './out/report', open: 'never' }]],
  use: { baseURL: BASE_URL, trace: 'retain-on-failure', screenshot: 'only-on-failure' },
  webServer: process.env.BASE_URL
    ? undefined
    : {
        command: `python3 -m http.server ${PORT} --bind 127.0.0.1 --directory "${WEB_BUILD}"`,
        url: BASE_URL,
        reuseExistingServer: false,
        stdout: 'ignore',
        stderr: 'pipe',
      },
  projects: [
    { name: 'desktop-chromium', use: { ...devices['Desktop Chrome'], viewport: { width: 1440, height: 810 }, launchOptions: { args: GPU_ARGS } } },
    { name: 'iphone-landscape-webkit', use: { ...devices['iPhone 15 landscape'] } },
    { name: 'android-landscape-chromium', use: { ...devices['Pixel 7 landscape'], launchOptions: { args: GPU_ARGS } } },
  ],
});

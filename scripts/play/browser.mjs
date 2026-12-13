// Starts the headless browser the play check and drive.mjs use.
//
// playwright-core brings no browser of its own, so one already on the machine is used: the one CHROME names,
// else Chrome or Chromium from the PATH (GitHub's runners have Chrome), else a Chromium that
// `npx playwright install chromium` left in ~/.cache/ms-playwright, whatever Playwright version put it there.
import { execFileSync } from 'node:child_process';
import { existsSync, readdirSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { chromium } from 'playwright-core';

const onPath = (name) => {
  try {
    return execFileSync('which', [name], { encoding: 'utf8' }).trim() || null;
  } catch {
    return null;
  }
};

const fromPlaywrightCache = () => {
  const cache = process.env.PLAYWRIGHT_BROWSERS_PATH || join(homedir(), '.cache', 'ms-playwright');
  if (!existsSync(cache)) return null;
  const builds = readdirSync(cache)
    .filter((name) => /^chromium-\d+$/.test(name))
    .sort((a, b) => Number(b.split('-')[1]) - Number(a.split('-')[1]));
  for (const build of builds) {
    for (const folder of ['chrome-linux64', 'chrome-linux']) {
      const binary = join(cache, build, folder, 'chrome');
      if (existsSync(binary)) return binary;
    }
  }
  return null;
};

export const browserPath = () =>
  process.env.CHROME ||
  ['google-chrome', 'google-chrome-stable', 'chromium', 'chromium-browser'].map(onPath).find(Boolean) ||
  fromPlaywrightCache();

export const launch = async () => {
  const executablePath = browserPath();
  if (!executablePath) {
    throw new Error('No Chrome or Chromium found. Install one, or point CHROME at its binary.');
  }
  return chromium.launch({
    executablePath,
    headless: true,
    // The page is on localhost or behind the container's own certificate, and no person is there to press play.
    args: ['--ignore-certificate-errors', '--autoplay-policy=no-user-gesture-required'],
  });
};

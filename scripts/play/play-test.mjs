// The play check of scripts/test.sh: does what a player does, in a headless browser, and tells whether the
// game took it.
//
//   node scripts/play/play-test.mjs <url>
//
// It opens the page, waits for the "Click to play" card and for the game's picture, clicks the card, and
// checks that the pointer is now locked to the stream (which is what lets a player aim). Then it presses 1,
// the key that picks Alpha in the team menu, until JOINED_CMD succeeds: a shell command the caller gives,
// true once the server's log says the player joined the team. A key press that reaches the server's log has
// gone through the whole path: browser, stream, virtual screen, game, network.
//
// Prints one "  PASS  ..." or "  FAIL  ..." line per check, like test.sh, and exits 1 when any failed.
import { execSync } from 'node:child_process';
import { launch } from './browser.mjs';

const url = process.argv[2] || 'http://localhost:3000/';
const joinedCommand = process.env.JOINED_CMD || '';
const startSeconds = Number(process.env.PLAY_START_TIMEOUT || 90);
const joinSeconds = Number(process.env.PLAY_JOIN_TIMEOUT || 90);

let failed = false;
const pass = (what) => console.log(`  PASS  ${what}`);
const fail = (what) => {
  console.log(`  FAIL  ${what}`);
  failed = true;
};

const browser = await launch();
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 }, ignoreHTTPSErrors: true });
  const pageErrors = [];
  page.on('pageerror', (error) => pageErrors.push(String(error).slice(0, 200)));
  await page.goto(url, { waitUntil: 'load' });

  try {
    await page.waitForSelector('.soldat-gate:not([hidden]) .soldat-gate__play', { timeout: 30000 });
    pass('a browser gets the "Click to play" card');
  } catch {
    fail('a browser gets the "Click to play" card (not shown within 30s)');
  }

  // The picture: the stream's video element has the game's size and keeps receiving frames.
  const frames = () =>
    page.evaluate(() => {
      const video = document.getElementById('videoStream');
      if (!video || !video.videoWidth) return -1;
      const quality = video.getVideoPlaybackQuality ? video.getVideoPlaybackQuality().totalVideoFrames : 0;
      return quality || Math.round(video.currentTime * 1000);
    });
  let moving = false;
  for (let waited = 0; waited < startSeconds && !moving; waited += 2) {
    const before = await frames();
    await page.waitForTimeout(2000);
    moving = before >= 0 && (await frames()) > before;
  }
  if (moving) pass("the game's picture reaches the browser");
  else fail(`the game's picture reaches the browser (no moving picture within ${startSeconds}s)`);

  await page.click('.soldat-gate__play').catch(() => {});
  await page.waitForTimeout(1000);
  const state = await page.evaluate(() => ({
    locked: document.pointerLockElement ? document.pointerLockElement.id : null,
    gateHidden: document.querySelector('.soldat-gate')?.hidden ?? null,
  }));
  if (state.locked === 'overlayInput' && state.gateHidden === true) {
    pass('clicking the card hands the mouse to the game (pointer locked, card gone)');
  } else {
    fail(`clicking the card hands the mouse to the game (pointer lock: ${state.locked}, card hidden: ${state.gateHidden})`);
  }

  if (joinedCommand) {
    const joined = () => {
      try {
        execSync(joinedCommand, { stdio: 'ignore', shell: '/bin/bash' });
        return true;
      } catch {
        return false;
      }
    };
    let done = false;
    for (let waited = 0; waited < joinSeconds && !done; waited += 2) {
      await page.keyboard.press('1');
      await page.waitForTimeout(2000);
      done = joined();
    }
    if (done) pass('pressing 1 in the browser puts the player on Alpha (the server logged it)');
    else fail(`pressing 1 in the browser puts the player on Alpha (not in the server's log within ${joinSeconds}s)`);
  }

  if (pageErrors.length) fail(`the page runs without script errors (${pageErrors[0]})`);
  else pass('the page runs without script errors');
} finally {
  await browser.close();
}
process.exit(failed ? 1 : 0);

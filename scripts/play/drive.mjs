// Drives the game page in a headless browser, one step at a time: for looking at a change, taking a
// screenshot, or trying something the play check (play-test.mjs) does not cover.
//
//   npm ci --prefix scripts/play        (once)
//   STEPS='play;wait:600;key:1;wait:2500;key:3;wait:3000;shot:spawned' \
//     node scripts/play/drive.mjs [url] [output-dir]
//
// The browser is the one browser.mjs finds (CHROME=/path/to/chrome to choose).
//
// Steps, separated by `;`:
//   play                 click the "Click to play" button (locks the pointer)
//   wait:<ms>            shot:<name>           info (pointer lock, video size, gate)
//   click:<x>:<y>[:button]   move:<x>:<y>[:steps]   down[:button]   up[:button]
//   key:<Key>            kdown:<Key>           kup:<Key>
import { launch } from './browser.mjs';

const url = process.argv[2] || 'http://localhost:3000/';
const outDir = process.argv[3] || '.';
const width = Number(process.env.VW || 1280);
const height = Number(process.env.VH || 720);

const browser = await launch();
const page = await browser.newPage({ viewport: { width, height }, ignoreHTTPSErrors: true });
page.on('pageerror', (error) => console.log('[pageerror]', String(error).slice(0, 300)));
await page.goto(url, { waitUntil: 'load' });
// The game starts when the page connects and needs a few seconds to load and join.
await page.waitForTimeout(Number(process.env.SETTLE || 10000));

const info = () =>
  page.evaluate(() => {
    const video = document.getElementById('videoStream');
    const gate = document.querySelector('.soldat-gate');
    return {
      pointerLock: document.pointerLockElement ? document.pointerLockElement.id : null,
      video: video ? [video.videoWidth, video.videoHeight] : null,
      gateShown: gate ? !gate.hidden : null,
    };
  });

for (const step of (process.env.STEPS || 'shot:page;info').split(';').filter(Boolean)) {
  const [command, ...args] = step.split(':');
  if (command === 'play') await page.click('.soldat-gate__play');
  else if (command === 'wait') await page.waitForTimeout(Number(args[0]));
  else if (command === 'shot') await page.screenshot({ path: `${outDir}/${args[0]}.png` });
  else if (command === 'info') console.log(JSON.stringify(await info()));
  else if (command === 'click') await page.mouse.click(Number(args[0]), Number(args[1]), { button: args[2] || 'left' });
  else if (command === 'move') await page.mouse.move(Number(args[0]), Number(args[1]), { steps: Number(args[2] || 10) });
  else if (command === 'down') await page.mouse.down({ button: args[0] || 'left' });
  else if (command === 'up') await page.mouse.up({ button: args[0] || 'left' });
  else if (command === 'key') await page.keyboard.press(args[0]);
  else if (command === 'kdown') await page.keyboard.down(args[0]);
  else if (command === 'kup') await page.keyboard.up(args[0]);
  else console.log('unknown step:', step);
}
await browser.close();

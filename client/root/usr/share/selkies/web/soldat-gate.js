// "Click to play" gate for the streamed game.
//
// Soldat aims with relative mouse movement, which a browser only delivers while
// the pointer is locked, and a browser only locks the pointer on a user
// gesture. The stream client hides that behind a keyboard shortcut; this gate
// turns it into one click, and covers the stream whenever the pointer is free so
// stray absolute mouse positions never reach the game as wild aim jumps.
(() => {
  'use strict';

  // Shared view-only links and touch screens use the stream client's own input
  // modes; the gate would only be in their way.
  const isViewer = /^#(shared|player)/.test(window.location.hash);
  const hasMouse = window.matchMedia('(any-pointer: fine)').matches;
  if (isViewer || !hasMouse) return;

  const CONTROLS = [
    ['A', 'D', 'Move'],
    ['W', 'Jump'],
    ['S', 'Crouch'],
    ['X', 'Prone'],
    ['Mouse', 'Aim'],
    ['Left click', 'Fire'],
    ['Right click', 'Jet boots'],
    ['E', 'Grenade'],
    ['Q', 'Switch weapon'],
    ['R', 'Reload'],
    ['F', 'Drop weapon'],
    ['Space', 'Throw flag'],
    ['Tab', 'Weapons menu'],
    ['F1', 'Scoreboard'],
    ['T', 'Chat'],
  ];

  const el = (tag, className, text) => {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text) node.textContent = text;
    return node;
  };

  const gate = el('div', 'soldat-gate');
  gate.setAttribute('role', 'dialog');
  gate.setAttribute('aria-label', 'Soldat');

  const card = el('div', 'soldat-gate__card');
  card.append(el('h1', 'soldat-gate__title', 'Soldat'));

  const play = el('button', 'soldat-gate__play', 'Click to play');
  play.type = 'button';
  const fullscreen = el('button', 'soldat-gate__fullscreen', 'Play fullscreen');
  fullscreen.type = 'button';
  const actions = el('div', 'soldat-gate__actions');
  actions.append(play, fullscreen);
  card.append(actions);

  const notice = el('p', 'soldat-gate__notice');
  notice.setAttribute('aria-live', 'polite');
  card.append(notice);

  const controls = el('dl', 'soldat-gate__controls');
  for (const row of CONTROLS) {
    const action = row[row.length - 1];
    const keys = el('dt');
    for (const key of row.slice(0, -1)) keys.append(el('kbd', null, key));
    controls.append(keys, el('dd', null, action));
  }
  card.append(controls);
  card.append(
    el('p', 'soldat-gate__hint', 'Esc frees the mouse. In fullscreen, hold Esc to leave.'),
  );
  gate.append(card);

  // The element the stream client reads input from; locking the pointer to it
  // is what switches the client to relative mouse movement.
  const streamInput = () => document.getElementById('overlayInput');

  const setNotice = (text) => {
    notice.textContent = text;
  };

  const lockPointer = () => {
    const target = streamInput();
    if (!target) {
      setNotice('The game is still loading. Try again in a moment.');
      return;
    }
    setNotice('');
    const onRefused = () => {
      // Browsers refuse a new lock for about a second after Esc released one.
      setNotice('The browser was not ready to capture the mouse. Click again.');
    };
    let request;
    try {
      // Unaccelerated movement where the browser offers it, plain lock otherwise.
      request = target.requestPointerLock({ unadjustedMovement: true });
    } catch {
      onRefused();
      return;
    }
    if (request && typeof request.catch === 'function') {
      request.catch((error) => {
        if (error && error.name === 'NotSupportedError') {
          const retry = target.requestPointerLock();
          if (retry && typeof retry.catch === 'function') retry.catch(onRefused);
        } else {
          onRefused();
        }
      });
    }
  };

  const sync = () => {
    const locked = document.pointerLockElement !== null;
    gate.hidden = locked;
    if (locked) setNotice('');
  };

  gate.addEventListener('click', (event) => {
    if (fullscreen.contains(event.target)) {
      // The stream client's own gaming mode: fullscreen with the pointer and
      // the keyboard locked, so Esc reaches the game instead of the browser.
      window.postMessage({ type: 'requestGamingMode' }, window.location.origin);
      return;
    }
    lockPointer();
  });
  gate.addEventListener('contextmenu', (event) => event.preventDefault());

  document.addEventListener('pointerlockchange', sync);
  document.addEventListener('pointerlockerror', () => {
    setNotice('The browser was not ready to capture the mouse. Click again.');
  });

  const mount = () => {
    document.body.append(gate);
    sync();
  };
  if (document.body) mount();
  else document.addEventListener('DOMContentLoaded', mount);
})();

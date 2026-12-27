// <div class="ln" data-scene="fleet"></div>. Scenes: closed-working, closed-needs, fleet, ask, done, refused, day, music, screens, rewrite.
// Set data-scene to move it. It fires "ln:scene" (detail = the scene) when a click changes it.
(() => {
  const base = new URL('.', document.currentScript.src).href;
  const ic = { // our own drawings of the panel's icons
    bell: '<path d="M10 3.2c-2.9 0-4.7 2.1-4.7 4.9 0 3.4-1.6 4.4-1.6 5.5 0 .6.4.9 1 .9h10.6c.6 0 1-.3 1-.9 0-1.1-1.6-2.1-1.6-5.5 0-2.8-1.8-4.9-4.7-4.9Z"/><path d="M8.2 14.7a1.9 1.9 0 0 0 3.6 0M10 3.2V2.4"/>',
    back: '<path d="M12.4 3.8 6.2 10l6.2 6.2"/>',
    pin: '<path class="f" d="M7 2.8h6l-.6 5c1.7.8 2.6 2 2.6 3.4H5c0-1.4.9-2.6 2.6-3.4Z"/><path d="M10 11.4v6"/>',
    pinOff: '<path d="M7 2.8h6l-.6 5c1.7.8 2.6 2 2.6 3.4H5c0-1.4.9-2.6 2.6-3.4ZM10 11.4v6"/>',
    float: '<rect x="3" y="3" width="14" height="14" rx="2.6"/><path d="m7.4 12.6 5-5M8.6 7.4h4v4"/>',
    gear: '<circle cx="10" cy="10" r="2.5"/><path d="M8.7 2.6h2.6l.5 2 1.5.7 1.9-1 1.7 1.8-1 1.8.6 1.5 2 .6v2.4l-2 .6-.6 1.5 1 1.8-1.8 1.8-1.8-1-1.5.6-.5 2H8.7l-.6-2-1.4-.6-1.9 1L3 16.3l1-1.8-.6-1.5-2-.6V10l2-.6L4 7.9l-1-1.8 1.8-1.8 1.8 1 1.5-.7Z" transform="translate(.6 -.1) scale(.95)"/>',
    x: '<path d="m4.6 4.6 10.8 10.8M15.4 4.6 4.6 15.4"/>',
  };
  const icon = (n) => `<svg class="ic" viewBox="0 0 20 20" aria-hidden="true">${ic[n]}</svg>`;
  const pet = (m, s) => `<span class="pet ${m}" style="--s:${s}">${m === 'needs' ? '<u></u>' : ''}</span>`;
  const tabs = [['fleet', 'Fleet'], ['day', 'Day'], ['music', 'Music'], ['screens', 'Screens'], ['rewrite', 'Rewrite']];
  const alt = { day: 'The Day tab: today’s events and reminders on a timeline.', music: 'The Music tab: cover art, a scrubber, controls and lyrics.', screens: 'The Screens tab: recent screenshots to copy or drag onto an agent.', rewrite: 'The Rewrite tab: chips that rewrite the text on the clipboard.' };
  const still = 'tabindex="-1" aria-hidden="true"';   // a picture of a control: it looks like the app's and does nothing here
  function draw(el) {
    const s = el.dataset.scene || 'fleet', ask = s === 'ask' || s === 'refused', tab = tabs.some(([k]) => k === s) ? s : 'fleet';
    const waits = !['done', 'refused', 'closed-working'].includes(s), lead = waits ? 'needs' : 'work', pinned = el.dataset.pinned === 'yes';
    const list = !ask && tab === 'fleet';
    el.innerHTML = `<div class="shell"><button class="ears" data-go="${waits ? 'ask' : 'fleet-calm'}" aria-label="${waits ? 'Open the notch: 1 agent needs you' : 'Open the notch'}"><span><i></i>${pet(lead, 15)}</span><span><svg class="ring" viewBox="0 0 20 20" aria-hidden="true"><circle cx="10" cy="10" r="7"/><path d="M10 3a7 7 0 0 1 6.9 5.8"/></svg>27%</span></button>
<div class="open"><div class="bar">
<button ${ask ? 'data-go="fleet" aria-label="Back"' : still}>${icon(ask ? 'back' : 'bell')}</button><button class="${pinned ? 'on' : ''}" data-pin aria-pressed="${pinned}" aria-label="Pin panel">${icon(pinned ? 'pin' : 'pinOff')}</button>${pinned ? `<button ${still}>${icon('float')}</button>` : ''}<span class="gap"></span><button ${still}>${icon('gear')}</button><button data-go="closed-${waits ? 'needs' : 'working'}" aria-label="Close">${icon('x')}</button></div>
<div class="tabs">${tabs.map(([k, n]) => `<button data-go="${k}" aria-pressed="${k === tab}">${n}</button>`).join('')}${waits && !list ? '<span class="sum">1 needs you</span>' : ''}</div>
<div class="pg ${list ? 'show' : ''}"><p class="hd ${waits ? 'am' : ''}">${waits ? '1 agent needs you' : '2 agents at work'}</p>
<div class="flock"><button data-go="ask" class="${waits ? 'am' : ''}"><span class="st">${pet(lead, waits ? 40 : 28)}</span><b>photo-sorter</b><small>${waits ? 'now' : 'busy'}</small></button><span class="m"><span class="st">${pet('work', 28)}</span><b>lighthouse</b><small>busy</small></span><span class="m"><span class="st">${pet('rest', 28)}</span><b>trail-maps</b><small>resting</small></span></div>
<div class="rows"><button data-go="ask">${pet(lead, 12)}<div><p><b>photo-sorter</b>tighten the header spacing</p><p class="${waits ? 'am' : ''}">${waits ? '<span class="k">Needs you</span> ' : 'Running '}<code>npm test</code></p></div></button>
<div>${pet('work', 12)}<div><p><b>lighthouse</b>fix the login redirect</p><p>Editing <code>src/App.swift</code></p></div></div><div>${pet('rest', 12)}<div><p><b>trail-maps</b>write the release notes</p><p>Last: <code>Read</code></p></div></div></div></div>
<div class="pg ${ask ? 'show' : ''}"><p class="ttl">photo-sorter<span class="k">Claude · <i style="font-style:normal;text-transform:none">0m</i></span></p>${s === 'refused' ? '<div class="said"><p>Refused <code>npm test</code></p><p>The agent is told and carries on.</p></div>' : `<div class="card"><p class="k am">Permission request · Bash</p><p class="cmd mono">npm test</p><div class="acts"><button class="am" data-go="done">Yes<kbd>⌘↩</kbd></button><button data-go="refused">No<kbd>⌘⌫</kbd></button><span class="q">Open terminal<kbd>⌘J</kbd></span></div><div class="acts"><span class="q">Deny with reason</span></div></div>`}</div>
${tabs.slice(1).map(([k]) => `<div class="pg pic ${k === s ? 'show' : ''}">${k === s ? `<img src="${base}art/${k}.webp" alt="${alt[k]}">` : ''}</div>`).join('')}
${list || ask ? '<p class="use"><span>Session resets in 2h 35m</span><b>38%</b></p>' : ''}</div></div>`;
  }
  const set = (el, s) => { el.dataset.scene = s === 'fleet-calm' ? 'done' : s; };
  document.querySelectorAll('.ln').forEach((el) => {
    let was = el.dataset.scene; draw(el);
    new MutationObserver(() => {
      const key = document.activeElement && el.contains(document.activeElement) && document.activeElement.matches(':focus-visible');
      if (el.dataset.scene === was) return; was = el.dataset.scene;
      // Keep the shell so its size animates; swap only what is inside.
      const old = el.querySelector('.shell'), box = document.createElement('div'); box.className = 'ln'; box.dataset.scene = was; if (el.dataset.pinned) box.dataset.pinned = el.dataset.pinned; draw(box);
      old.replaceChildren(...box.querySelector('.shell').childNodes);
      if (key) [...el.querySelectorAll('.acts button,.tabs [aria-pressed=true],.ears')].find((b) => getComputedStyle(b).visibility === 'visible' && b.getClientRects().length)?.focus({ preventScroll: true });
    }).observe(el, { attributes: true, attributeFilter: ['data-scene'] });
    el.addEventListener('click', (e) => {
      if (e.target.closest('[data-pin]')) { el.dataset.pinned = el.dataset.pinned === 'yes' ? 'no' : 'yes'; draw(el); el.querySelector('[data-pin]').focus({ preventScroll: true }); return; }
      const b = e.target.closest('[data-go]'); if (!b || !b.dataset.go) return;
      set(el, b.dataset.go); el.dispatchEvent(new CustomEvent('ln:scene', { bubbles: true, detail: el.dataset.scene }));
    });
  });
})();

// Visit counting for this website: PostHog Cloud EU, no cookies, nothing kept in the browser.
// With no token, or anywhere but the live host, nothing is sent. No query string or hash leaves the page, apart from utm_* tags.
(() => {
  const TOKEN = ''; // PostHog project token (phc_...). It is public by design.
  const SITE = 'lazynotch';
  const LIVE_HOST = 'harshaannihal.github.io';
  const IS_DOCS = (path) => /^\/lazynotch\/docs(\/|$|\.html)/.test(path);
  const INSTALL = /lazynotch\/install\.sh/; // the install command, where the site has one
  const COPIES = (button) => (button.matches('[data-copy]') ? document.querySelector('.shell-cmd code').textContent : ''); // what a button with no data-code copies
  const OPTED_OUT = () => false;

  try {
    // __ANALYTICS_TEST__ is a dummy token that lets a check run off the live host. Nothing sets it on the published site.
    const test = typeof window.__ANALYTICS_TEST__ === 'string' && window.__ANALYTICS_TEST__;
    const token = test || TOKEN;
    const off = () => navigator.doNotTrack === '1' || navigator.globalPrivacyControl || OPTED_OUT();
    if (!token || (!test && location.hostname !== LIVE_HOST) || off()) return;

    // An address without its query and hash, apart from campaign tags.
    const clean = (address) => {
      const url = new URL(address);
      url.search = new URLSearchParams([...url.searchParams].filter(([key]) => key.startsWith('utm_')));
      url.hash = url.username = url.password = '';
      return url;
    };
    const here = clean(location.href);
    const from = document.referrer ? clean(document.referrer) : null;
    const ua = navigator.userAgent;
    const first = (list) => (list.find(([pattern]) => pattern.test(ua)) || [])[1];

    const send = (event, more) => {
      if (off()) return;
      fetch('https://eu.i.posthog.com/i/v0/e/', {
        method: 'POST',
        keepalive: true,
        credentials: 'omit',
        referrerPolicy: 'no-referrer',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          api_key: token,
          event,
          // PostHog's cookieless mode: its server makes a visitor number that lasts one day, then drops the IP address.
          distinct_id: '$posthog_cookieless',
          timestamp: new Date().toISOString(),
          properties: {
            $cookieless_mode: true,
            $process_person_profile: false,
            $raw_user_agent: ua,
            $host: location.hostname,
            $timezone: Intl.DateTimeFormat().resolvedOptions().timeZone,
            $current_url: here.href,
            $pathname: here.pathname,
            $referrer: from ? from.href : '$direct',
            $referring_domain: from ? from.host : '$direct',
            $device_type: first([[/iPad|Tablet|Android(?!.*Mobile)/, 'Tablet'], [/Mobi|iPhone|Android/, 'Mobile']]) || 'Desktop',
            $browser: first([[/Edg/, 'Microsoft Edge'], [/OPR\//, 'Opera'], [/Firefox|FxiOS/, 'Firefox'], [/Chrome|CriOS/, 'Chrome'], [/Safari/, 'Safari']]),
            $os: first([[/Windows/, 'Windows'], [/iPhone|iPad/, 'iOS'], [/Android/, 'Android'], [/Mac OS X/, 'Mac OS X'], [/Linux/, 'Linux']]),
            ...Object.fromEntries(here.searchParams),
            ...more,
            site: SITE,
          },
        }),
      }).catch(() => {});
    };

    const done = new Set();
    const once = (event) => {
      if (done.has(event)) return;
      done.add(event);
      send(event);
    };

    const onLink = (event) => {
      const link = event.target.closest?.('a[href]');
      if (!link || (event.type === 'auxclick' && event.button !== 1)) return;
      const url = new URL(link.href);
      // A link out of a project's own card opens that project.
      const card = link.closest('article[id^="case-"]');
      if (card) send('project_opened', { project: card.id.slice('case-'.length) });
      const profile = (host, path) => url.host.replace(/^www\./, '') === host && path.test(url.pathname);
      const kind = url.protocol === 'mailto:' ? 'email'
        : profile('linkedin.com', /^\/in\//) ? 'linkedin'
        : profile('github.com', /^\/harshaanNihal\/?$/) ? 'github'
        : profile('medium.com', /^\/@[^/]+\/?$/) ? 'medium'
        : profile('x.com', /^\/[^/]+\/?$/) || profile('twitter.com', /^\/[^/]+\/?$/) ? 'twitter'
        : null;
      if (kind) send('contact_clicked', { kind });
      else if (/^https?:$/.test(url.protocol) && url.host !== location.host) send('outbound_clicked', { host: url.host });
      else if (IS_DOCS(url.pathname) && !IS_DOCS(location.pathname)) send('docs_opened');
    };
    document.addEventListener('click', onLink, true);
    document.addEventListener('auxclick', onLink, true);
    // Copying an email address is getting in touch too. Which address is never read.
    document.addEventListener('click', (event) => {
      if (event.target.closest?.('button[data-copy*="@"]')) send('contact_clicked', { kind: 'email' });
    }, true);

    if (INSTALL) {
      // The copy button, or the command selected and copied by hand.
      document.addEventListener('click', (event) => {
        const button = event.target.closest?.('button');
        if (button && INSTALL.test(button.dataset.code || COPIES(button))) once('install_copied');
      }, true);
      document.addEventListener('copy', () => {
        const node = getSelection().anchorNode;
        const block = (node?.nodeType === 1 ? node : node?.parentElement)?.closest('pre, code');
        if (block && INSTALL.test(block.textContent)) once('install_copied');
      }, true);
    }

    // Starlight's search box. Only the fact that it was typed in, never what.
    document.addEventListener('input', (event) => {
      if (event.target.closest?.('site-search')) once('search_used');
    }, true);

    // A case study opened. `toggle` doesn't bubble, so it is caught on the way down.
    document.addEventListener('toggle', (event) => {
      const project = event.target.open && event.target.dataset?.case;
      if (project) send('project_opened', { project });
    }, true);

    send('$pageview');
  } catch {
    // Counting never breaks a page.
  }
})();

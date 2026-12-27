import 'bootstrap/dist/css/bootstrap.css';
import './css/highlight-mojo-dark.css';
import './css/site.css';
import 'bootstrap/js/dist/collapse';
import 'bootstrap/js/dist/dropdown';
import hljs from 'highlight.js/lib/core';
import bash from 'highlight.js/lib/languages/bash';
import css from 'highlight.js/lib/languages/css';
import diff from 'highlight.js/lib/languages/diff';
import javascript from 'highlight.js/lib/languages/javascript';
import json from 'highlight.js/lib/languages/json';
import mojolicious from 'highlight.js/lib/languages/mojolicious';
import perl from 'highlight.js/lib/languages/perl';
import plaintext from 'highlight.js/lib/languages/plaintext';
import python from 'highlight.js/lib/languages/python';
import sql from 'highlight.js/lib/languages/sql';
import xml from 'highlight.js/lib/languages/xml';

// Quotes around template tags belong to nobody, or the JavaScript highlighter sees strings that never end
function mojoliciousQuotes(hljs) {
  const language = mojolicious(hljs);
  language.contains.push({scope: 'string', match: /'(?=<%)|(?<=%>)'/});
  return language;
}

// Method calls, signatures and async/await should look the same as in JavaScript and Python
function modernPerl(hljs) {
  const language = perl(hljs);
  language.contains.unshift(
    {scope: 'property', match: /(?<=->)[a-zA-Z_]\w*(?=\s*->)/},
    {scope: 'title.function', match: /(?<=->)[a-zA-Z_]\w*/},
    {scope: 'attr', match: /-?\b\w+(?=\s*=>)/, relevance: 0},
    {begin: [/\bsub/, /\s+/, /[a-zA-Z_][\w:]*/], beginScope: {1: 'keyword', 3: 'title.function'}, relevance: 5},
    {scope: 'keyword', match: /\b(?:async|await|sub)\b/, relevance: 5}
  );

  // Has to be last, or quote-like operators such as "qw(...)" would be mistaken for function calls
  language.contains.push({
    scope: 'title.function',
    match: /\b[a-z_]\w*(?=\(|\s+(?:['"]|\w+\s*=>))/,
    relevance: 0
  });
  return language;
}

// Decorators are method calls too, and not comments
function friendlyPython(hljs) {
  const language = python(hljs);
  language.contains.unshift(
    {begin: [/^[\t ]*@(?:\w+\.)*/, /\w+/], beginScope: {2: 'title.function'}},
    {scope: 'title.class', match: /\b[A-Z]\w*(?=\()/}
  );
  return language;
}

const languages = {
  bash,
  css,
  diff,
  javascript,
  json,
  mojolicious: mojoliciousQuotes,
  perl: modernPerl,
  plaintext,
  sql,
  xml
};
for (const [name, language] of Object.entries(languages)) {
  hljs.registerLanguage(name, language);
}

// Perldoc relies on language detection, and there is no Python to be found in there
hljs.registerLanguage('python', friendlyPython);
hljs.configure({languages: Object.keys(languages)});
hljs.highlightAll();

const root = document.documentElement;

// The frontpage and documentation are on different domains, but share preferences
function setCookie(name, value) {
  const domain = /(^|\.)mojolicious\.org$/.test(location.hostname) ? '; domain=mojolicious.org' : '';
  document.cookie = `${name}=${value}; path=/; max-age=31536000; samesite=lax${domain}`;
}

// Theme (the initial value is set in the layout to avoid a flash)
const toggle = document.querySelector('.theme-toggle');
toggle.setAttribute('aria-checked', root.dataset.bsTheme === 'dark');
toggle.addEventListener('click', () => {
  const isDark = root.dataset.bsTheme !== 'dark';
  root.dataset.bsTheme = isDark ? 'dark' : 'light';
  toggle.setAttribute('aria-checked', isDark);
  setCookie('mojo_theme', root.dataset.bsTheme);
});

// Language (the initial value is set in the layout too)
const tabs = [...document.querySelectorAll('[data-set-lang]')];
function setLang(lang) {
  root.dataset.lang = lang;
  for (const tab of tabs) tab.setAttribute('aria-pressed', tab.dataset.setLang === lang);
}
setLang(root.dataset.lang);
for (const tab of tabs) {
  tab.addEventListener('click', () => {
    const lang = tab.dataset.setLang;
    const {top} = tab.getBoundingClientRect();
    setLang(lang);

    // Examples above might be longer or shorter now
    window.scrollBy({top: tab.getBoundingClientRect().top - top, behavior: 'instant'});

    setCookie('mojo_lang', lang);
    history.replaceState(null, '', `#${lang}`);
  });
}
window.addEventListener('hashchange', () => {
  const lang = location.hash.slice(1);
  if (tabs.some(tab => tab.dataset.setLang === lang)) setLang(lang);
});

// Copy the command without the prompt
for (const button of document.querySelectorAll('.copy')) {
  button.addEventListener('click', async () => {
    await navigator.clipboard.writeText(button.dataset.copy);
    button.classList.add('copied');
    setTimeout(() => button.classList.remove('copied'), 1500);
  });
}

// A cursor passing close to a balloon makes a little wind, a soft spring brings it back to its own path
const balloons = [...document.querySelectorAll('.balloon')].map(el => ({el, lean: 0, x: 0, y: 0, vx: 0, vy: 0}));
if (balloons.length > 0 && !matchMedia('(prefers-reduced-motion: reduce)').matches) {
  let last = null;
  let frame = null;
  let moved = 0;

  const blow = now => {
    const dt = Math.min(now - (last ?? now), 32) / 1000;
    last = now;
    let calm = true;
    for (const balloon of balloons) {
      balloon.vx += (-3 * balloon.x - 1.8 * balloon.vx) * dt;
      balloon.vy += (-3 * balloon.y - 1.8 * balloon.vy) * dt;
      balloon.x += balloon.vx * dt;
      balloon.y += balloon.vy * dt;
      if (Math.hypot(balloon.x, balloon.y) < 0.1 && Math.hypot(balloon.vx, balloon.vy) < 0.5) {
        Object.assign(balloon, {x: 0, y: 0, vx: 0, vy: 0});
      } else {
        calm = false;
      }
      // The basket is heavy and lags behind
      balloon.el.style.translate = `${balloon.x.toFixed(2)}px ${balloon.y.toFixed(2)}px`;
      balloon.el.style.rotate = `${(balloon.vx * balloon.lean).toFixed(2)}deg`;
    }
    frame = calm ? null : requestAnimationFrame(blow);
    if (calm) last = null;
  };

  window.addEventListener('mousemove', event => {
    // Only fast movement makes wind, otherwise a slow cursor would shove the balloon along
    const travel = Math.hypot(event.movementX, event.movementY);
    const gust = Math.min(1, travel / Math.max(event.timeStamp - moved, 1) / 1.2);
    moved = event.timeStamp;

    for (const balloon of balloons) {
      const rect = balloon.el.firstElementChild.getBoundingClientRect();
      if (rect.width === 0) continue;

      // Small balloons are further away, everything about them is smaller
      const scale = rect.height / 109;
      const dx = rect.x + rect.width / 2 - event.clientX;
      const dy = rect.y + rect.height / 2 - event.clientY;
      const distance = Math.hypot(dx, dy) || 1;
      const reach = 60 + 90 * scale;
      if (distance > reach) continue;

      // Mostly along with the cursor, and a little out of its way
      const strength = 1.6 * gust * (1 - distance / reach);
      const push = 0.4 * travel;
      const vx = balloon.vx + strength * (event.movementX + (push * dx) / distance);
      const vy = balloon.vy + strength * (event.movementY + (push * dy) / distance);
      const limit = Math.min(1, (150 * scale) / (Math.hypot(vx, vy) || 1));
      Object.assign(balloon, {vx: vx * limit, vy: vy * limit, lean: 0.07 / scale});
      frame ??= requestAnimationFrame(blow);
    }
  });
}

// Highlight the current section in the perldoc sidebar
const links = [...document.querySelectorAll('.mojo-sidebar ul a[href^="#"]')];
if (links.length > 0) {
  const sections = links
    .map(link => ({link, target: document.getElementById(link.getAttribute('href').slice(1))}))
    .filter(section => section.target !== null)
    .reverse();

  let current;
  const update = () => {
    const section = sections.find(section => section.target.getBoundingClientRect().top <= 63);
    if (section === undefined || section === current) return;
    current?.link.classList.remove('active');
    section.link.classList.add('active');
    current = section;
  };
  window.addEventListener('scroll', update, {passive: true});
  update();
}

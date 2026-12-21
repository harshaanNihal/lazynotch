// Narrow-screen nav toggle and the "On this page" rail. Pages work without this file.
document.documentElement.classList.add('js');
var b = document.querySelector('.nav-toggle'), n = document.getElementById('site-nav');
if (b && n) b.addEventListener('click', function () {
  b.setAttribute('aria-expanded', n.classList.toggle('open'));
});
var t = document.querySelector('details.toc'), mq = window.matchMedia('(min-width:1200px)');
function sync() { if (t) t.open = mq.matches; }
sync(); mq.addEventListener('change', sync);
// Keep the current page's link in view when the sidebar is taller than the window.
var cur = n && n.querySelector('[aria-current="page"]');
if (cur && n.scrollHeight > n.clientHeight) n.scrollTop = cur.offsetTop - n.clientHeight / 2;

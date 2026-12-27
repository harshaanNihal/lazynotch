// lazyNotch, direction D. The page is complete without this file. With it, evening is sewn in as you scroll.
(() => {
  const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const root = document.documentElement; root.classList.add('js');
  let live = root.classList.contains('live');
  const calm = matchMedia('(prefers-reduced-motion: reduce)'), dark = matchMedia('(prefers-color-scheme: dark)');
  const night = () => root.dataset.theme ? root.dataset.theme === 'night' : dark.matches;
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t, ease = (t) => t * t * (3 - 2 * t);
  const notch = $('#notch'), shot = $('.shot'), cast = $('.cast'), grass = $('.grass'), lead = $('.lead'), hint = $('.hint'), steps = $$('.steps li'), ext = $('.ext'), V = window.VALLEY;

  // ================= what the visitor did: the only memory on the page =================
  let quietUntil = 0, answered = false, answeredYes = false, held = false, heldAt = 0, chapter = 'hero', pick = null, autoYes = 0, intro = false, prev = notch.dataset.scene;
  const waiting = () => !answered, shutScene = () => (waiting() && !intro ? 'closed-needs' : 'closed-working');
  const set = (s) => { prev = s; if (notch.dataset.scene !== s) notch.dataset.scene = s; };
  const pet = (el, m) => { const c = ['work', 'needs', 'rest', 'sleep'].find((k) => el.classList.contains(k)); if (c === m) return; el.classList.replace(c, m); el.innerHTML = m === 'needs' ? '<u></u>' : ''; };
  const leadNeeds = () => !intro && (waiting() || ((chapter === 's2' || chapter === 's3') && !answeredTwice)); let answeredTwice = false;
  function mood() {   // the picture says what the notch says
    const n = leadNeeds(); pet(lead, n ? 'needs' : 'work'); grass.style.setProperty('--g1', n ? '#ffb454' : '#e9f7a1'); glow.to[0] = n ? 1 : 0;
    const aw = $('.awake'); pet(aw, waiting() ? 'needs' : 'work');
    const s = notch.dataset.scene; hint.textContent = s === 'ask' ? '' : 'Click the notch'; hint.style.opacity = chapter === 'hero' && s === 'closed-needs' && waiting() ? 1 : 0;
    root.classList.toggle('answered', answered); wake();
  }
  const glow = { to: [1], v: [1] };
  function want() {
    if (chapter === 's1') return answered ? 'done' : 'fleet';
    if (chapter === 's2') return leadNeeds() ? 'closed-needs' : shutScene();
    if (chapter === 's3') return leadNeeds() ? 'ask' : answeredYes ? 'done' : 'refused';
    if (chapter === 'ext') { const e = ext.dataset.ext; return e === 'shelf' || e === 'voice' ? shutScene() : e; }
    if (chapter === 'hero' && waiting() && !intro && innerWidth > 1110) return 'fleet';   // the product shows itself
    return shutScene();
  }
  function enter(c) {
    if (c === chapter) return; if (chapter === 'ext' && view.phone && performance.now() < quietUntil) return; chapter = c; held = false; clearTimeout(autoYes);
    if (c === 's2' && answered) answeredTwice = false;
    set(want()); mood();
    if (c === 's3' && answered && !answeredTwice) autoYes = setTimeout(() => { if (chapter === 's3' && !held) { answeredTwice = true; set(answeredYes ? 'done' : 'refused'); mood(); runLight(answeredYes); } }, 2600);
  }
  function answer(yes) { answeredYes = yes; clearTimeout(autoYes); answered = true; if (chapter === 's3') answeredTwice = true; mood(); runLight(yes); }
  notch.addEventListener('ln:scene', (e) => {
    const early = intro, was = prev; let s = e.detail; held = true; heldAt = scrollY; intro = false;
    if (early && s === 'done') { s = 'fleet'; set(s); }   // opened before anyone needed you: show the one that does now
    prev = s;
    if (was === 'ask' && (s === 'done' || s === 'refused')) return answer(s === 'done');
    if (chapter === 'ext' && s in { day: 1, music: 1, screens: 1, rewrite: 1 }) choose(s, true);
    mood();
  });
  const open = () => { held = true; heldAt = scrollY; set('ask'); mood(); };
  lead.addEventListener('click', () => { if (leadNeeds()) open(); });
  $('[data-answer]').addEventListener('click', () => { open(); setTimeout(() => $('.acts [data-go=done]', notch)?.focus({ preventScroll: true }), 60); });
  addEventListener('keydown', (e) => {   // the panel prints these keys, so they work
    if (e.key === 'Escape') { const m = $('.menu'); if (m.open) { m.open = false; $('summary', m).focus(); } else if (!notch.dataset.scene.startsWith('closed')) {
      // Focus inside the panel would fall to the top of the page: hand it on first. Off the footer and past the picture the closed notch is hidden, so the bar takes it.
      if (notch.contains(document.activeElement)) (chapter === 'foot' ? $(answered ? '.last .shut a' : '[data-answer]') : root.classList.contains('docked') ? $$('.band .btn, .menu summary').find((b) => b.offsetParent) : null)?.focus({ preventScroll: true });
      held = true; heldAt = scrollY; set(leadNeeds() ? 'closed-needs' : 'closed-working'); mood(); } }
    if (notch.dataset.scene === 'ask' && e.metaKey && (e.key === 'Enter' || e.key === 'Backspace')) { e.preventDefault(); $(e.key === 'Enter' ? '[data-go=done]' : '[data-go=refused]', notch).click(); }
  });
  addEventListener('pointerdown', (e) => { if (held && !notch.contains(e.target) && !e.target.closest('[data-answer],.lead') && !notch.dataset.scene.startsWith('closed') && chapter !== 'ext' && chapter !== 's1' && chapter !== 's3') { held = false; set(want()); mood(); } });
  $('.menu').addEventListener('click', (e) => { if (e.target.closest('a')) $('.menu').open = false; });

  // ================= the valley =================
  // hours[i] is the cloth that is there, hours[i+1] the cloth the needle brings. Seams run right to left, back, and right to left again.
  const PASS = [[.22, 1.02, -1, 'far'], [1.62, 2.2, 1, 'near'], [2.78, 3.36, -1, 'mid']];
  const STEP = [[1.0, 1.66], [2.16, 2.82], [3.34, 9]];
  const LX = 1296, LY = 1212, OX = 1290, OY = 1200;
  let view = {}, gl = null, dirty = true, P = 0, onScreen = true;
  function size() {
    const w = root.clientWidth, h = shot.clientHeight, st = $('.still'), k = st.offsetWidth / 2200, l = st.offsetLeft;
    view = { w, h, k, l, top: h + 16 - 1400 * k, small: w <= 1180, phone: w <= 900 }; root.style.setProperty('--svh', h / 100 + 'px'); dirty = true;
  }
  function camera(p) {
    const a = ease(clamp((p - .45) / .6)), b = ease(clamp((p - 1.6) / .55)), c = ease(clamp((p - 2.75) / .55));
    const { w, h, k, l, top, small } = view; let z = 1, x = 0, y = 0;
    const oy = top + OY * k, near = clamp((oy - 24) / (934 * k), (w / 2 + 220) / (OX * k), 1.2), dy = small ? 0 : clamp(64 - oy + 934 * k * near, 0, 40);   // the sun stays under the bar, the peak clear of the panel
    const lift = small ? h * .62 - (top + 1246 * k) : -h * .012;   // on a phone the bank rises and becomes the page the words stand on
    z = mix(mix(mix(small ? 1 : near, small ? 1.12 : near, a), small ? 1.5 : 1.27, b), small ? 1.12 : near, c); y = lift * a + dy;
    const sx = l + OX * k; x = small ? (w * (view.phone ? .5 : .84) - (l + LX * k)) * a + (w < 600 ? 24 * (1 - a) : 0) : mix(mix(w, w * .035, b), w, c);
    x = clamp(x, w - sx - (2200 - OX) * k * z, OX * k * z - sx);
    return { x, y, z, sx: sx + x, sy: top + OY * k + y };
  }
  const passAt = (p) => PASS.map(([a, b]) => clamp((p - a) / (b - a)));
  const yAt = (name, x) => { const f = V[name], i = clamp(x / 20, 0, f.length - 1.001), j = i | 0; return mix(f[j], f[j + 1], i - j); };
  const seamY = { far: (x) => Math.min(yAt('far', x) + 17, yAt('mid', x) + 38), near: (x) => yAt('bankY', x) + 38, mid: (x) => yAt('mid', x) + 25 };   // where each pass is tacked down
  const frontX = (i, t) => PASS[i][2] < 0 ? mix(2330, -140, t) : mix(-140, 2330, t);

  // --- thread drawn in the picture's own units
  const dash = (d, on, off, cls = '') => `<path class="sh" d="${d}" stroke-dasharray="${on} ${off}"/><path class="th ${cls}" d="${d}" stroke-dasharray="${on} ${off}"/><path class="hi" d="${d}" stroke-dasharray="${on} ${off}"/>`;
  const BEAM = 'M1296 1238C1300 1196 1392 1196 1384 1160S1212 1138 1206 1108S1330 1080 1322 1056S1262 1036 1254 1012L985 1009M1254 1012L1420 1009C1560 1010 1700 1012 1846 1012';
  const seams = $('.seams'), pin = $('.cast .pin'); let clips = [], veil;
  if (live) {
    const line = (f) => { let d = ''; for (let x = -30; x <= 2230; x += 20) d += (d ? 'L' : 'M') + x + ' ' + seamY[f](x).toFixed(1); return d; };
    seams.innerHTML = '<defs>' + PASS.map((_, i) => `<clipPath id="c${i}"><rect x="2300" y="0" width="2400" height="1500"/></clipPath>`).join('') + `<mask id="run" maskUnits="userSpaceOnUse" x="0" y="900" width="2200" height="500"><path class="veil" d="${BEAM}" pathLength="1" fill="none" stroke="#fff" stroke-width="40" stroke-dasharray="1" stroke-dashoffset="1"/></mask></defs>`
      + PASS.map(([, , , f], i) => `<g clip-path="url(#c${i})">${dash(line(f), 17, 11)}</g>`).join('') + `<g class="beam" mask="url(#run)"><path class="halo" d="${BEAM}"/>${dash(BEAM, 20, 11)}</g>`;
    clips = $$('clipPath rect', seams); veil = $('.veil', seams);
  }

  // --- the cloth itself
  const FS = `#version 300 es
precision highp float; precision highp int;
uniform sampler2D uIds,uDet,uLut,uWeave; uniform vec2 uRes,uO,uPulseO; uniform float uK,uK0,uFront,uDir,uT,uPulse,uFar; uniform int uA,uB; uniform ivec4 uWave; uniform ivec4 uKind; uniform vec4 uL[6]; uniform vec3 uC[6]; uniform vec4 uCalm; uniform float uLamp,uDip;
out vec4 o;
float h1(float n){return fract(sin(n*127.1+11.7)*43758.5453);}
vec3 dye(int id,int h,float g){return mix(texelFetch(uLut,ivec2(id,h*2),0).rgb,texelFetch(uLut,ivec2(id,h*2+1),0).rgb,g);}
float ahead(int id,vec2 w){ // how far the needle has passed this spot; every piece is laid at its own moment
  float j=texelFetch(uLut,ivec2(id,12),0).r*2.-1.; float t=w.x+j*105.+7.*sin(w.y*.023+j*9.)+2.6*sin(w.y*.09+j*20.); return (uFront-t)*uDir;}
void main(){
  vec2 px=vec2(gl_FragCoord.x,uRes.y-gl_FragCoord.y),w=uO+px/uK,q=clamp(w,vec2(1.),vec2(2198.,1398.));
  float g=smoothstep(0.,1000.,w.y); vec2 f=q-.5; ivec2 b=ivec2(floor(f)); f-=vec2(b); vec3 col=vec3(0.); int id=0; float best=-1.;
  bool calm=w.x>uCalm.x&&w.x<uCalm.z&&w.y>uCalm.y&&w.y<uCalm.w;
  for(int k=0;k<4;k++){ ivec2 d=ivec2(k&1,k>>1); int i=int(texelFetch(uIds,b+d,0).r*255.+.5); float m=(d.x==1?f.x:1.-f.x)*(d.y==1?f.y:1.-f.y);
    if(calm&&i>=uKind.x&&i<=uKind.y)i=3;
    float e=ahead(i,w); vec3 c=mix(dye(i,uA,g),dye(i,uB,g),smoothstep(-.8,.8,e));
    if(uDip>0.&&((i>=uWave.x&&i<=uWave.y)||(i>=uWave.z&&i<=uWave.w))){ float D=length((w-uPulseO)*vec2(.72,1.5)); c=mix(c,dye(i,max(uB,2),g),smoothstep(uDip,uDip-26.,D)); }  // the lake takes the answer first: its water turns to evening
    if(i>=uKind.x&&i<=uKind.y&&uB>1){float s=h1(floor(w.x/24.)+floor(w.y/24.)*57.); c*=.82+.3*sin(uT*(.5+s)+s*40.);}
    col+=c*m; if(m>best){best=m;id=i;} }
  bool wave=id>=uWave.x&&id<=uWave.y,water=wave||(id>=uWave.z&&id<=uWave.w);
  float det=texture(uDet,q/vec2(2200.,1400.)).r*2.; if(calm&&id==3)det=mix(det,1.,.8);
  // the weave: each piece was cut at its own angle
  float a=(h1(float(id))-.5)*.22,s=sin(a),c=cos(a); vec2 wuv=mat2(c,-s,s,c)*w*uK0/330.+h1(float(id)+3.);
  float weave=texture(uWeave,wuv).r*2.,grain=wave?.14:mix(.42,.6,smoothstep(1000.,1300.,w.y)); float cloth=mix(1.,weave,grain);
  // the edge of the cloth being laid: it lifts, throws a shadow and is tacked at once
  float e=ahead(id,w); if(uDir!=0.&&e>-60.&&e<60.){ if(e<0.)det*=1.-.5*exp(e/15.); else {det*=1.+.34*exp(-e/4.)-.12*exp(-abs(e-9.)/4.);
    float st=step(fract(w.y/15.),.62)*smoothstep(2.1,1.2,abs(e-15.)); col=mix(col,dye(0,uB,g)*1.04,st*.95); cloth=mix(cloth,1.,st);} }
  vec3 lit=col*det*cloth;
  float n=(texture(uDet,(q+vec2(1.6,1.6))/vec2(2200.,1400.)).r-texture(uDet,(q-vec2(1.6,1.6))/vec2(2200.,1400.)).r)*2.;
  // the creatures are the lamps: threads that face them catch it
  for(int i=0;i<6;i++){ vec2 v=w-uL[i].xy; v.y*=1.18; float d=length(v),r=uL[i].z; float fall=1./(1.+pow(d/r,2.4)*2.2)*smoothstep(r*3.4,r*.6,d); float face=dot(v/max(d,1.),vec2(.707))*n;
    float gw=wave?1.9:.95; lit+=(col*1.1+.045)*uC[i]*fall*uL[i].w*max(0.,.35+.65*cloth*det*gw-face*.9); }
  if(wave){ float s=h1(floor(w.y/9.)*13.+floor((w.x+uT*3.)/70.)); lit*=1.+.16*sin(uT*.8+s*31.)*(.4+uLamp*.6); }
  // the answer travels: a ring through the running stitch
  if(uPulse>0.){ vec2 v=w-uPulseO; float d=length(v*vec2(.72,1.5)),R=uPulse*uFar; float ring=exp(-pow((d-R)/(46.+R*.10),2.)),tail=smoothstep(R,R*.35,d)*step(d,R); float on=(ring*1.5+tail*.32)*smoothstep(1.,.66,uPulse);
    lit+=vec3(.91,.97,.63)*on*(wave?.95:water?.13:.05)*det; }
  o=vec4(clamp(lit,0.,1.),1.);
}`;
  async function dyeCloth() {
    const canvas = $('canvas', shot), g = canvas.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'high-performance' }); if (!g) return false;
    const img = async (n) => { const i = new Image(); i.src = `art/${n}.webp`; await i.decode(); return i; };
    const [ids, det, weave] = await Promise.all(['ids', 'detail', 'weave'].map(img));
    const pr = g.createProgram(); for (const [t, s] of [[g.VERTEX_SHADER, '#version 300 es\nin vec2 p;void main(){gl_Position=vec4(p,0.,1.);}'], [g.FRAGMENT_SHADER, FS]]) { const sh = g.createShader(t); g.shaderSource(sh, s); g.compileShader(sh); if (!g.getShaderParameter(sh, g.COMPILE_STATUS)) { console.error(g.getShaderInfoLog(sh)); return false; } g.attachShader(pr, sh); }
    g.linkProgram(pr); if (!g.getProgramParameter(pr, g.LINK_STATUS)) return false; g.useProgram(pr);
    g.bindBuffer(g.ARRAY_BUFFER, g.createBuffer()); g.bufferData(g.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), g.STATIC_DRAW); g.enableVertexAttribArray(0); g.bindAttribLocation(pr, 0, 'p'); const lp = g.getAttribLocation(pr, 'p'); g.enableVertexAttribArray(lp); g.vertexAttribPointer(lp, 2, g.FLOAT, false, 0, 0);
    g.pixelStorei(g.UNPACK_COLORSPACE_CONVERSION_WEBGL, g.NONE);
    const lut = new Uint8Array(256 * 13 * 4).fill(255); V.dye.forEach((r, i) => { lut[(12 * 256 + i) * 4] = r[0]; for (let h = 0; h < 12; h++) for (let c = 0; c < 3; c++) lut[(h * 256 + i) * 4 + c] = r[1 + h * 3 + c]; });
    [[ids, g.NEAREST], [det, g.LINEAR], [null, g.NEAREST], [weave, g.LINEAR_MIPMAP_LINEAR]].forEach(([src, f], i) => {
      g.activeTexture(g.TEXTURE0 + i); g.bindTexture(g.TEXTURE_2D, g.createTexture());
      if (src) g.texImage2D(g.TEXTURE_2D, 0, g.R8, g.RED, g.UNSIGNED_BYTE, src); else g.texImage2D(g.TEXTURE_2D, 0, g.RGBA8, 256, 13, 0, g.RGBA, g.UNSIGNED_BYTE, lut);
      g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MIN_FILTER, f); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_MAG_FILTER, f === g.NEAREST ? f : g.LINEAR); const wr = i === 3 ? g.REPEAT : g.CLAMP_TO_EDGE; g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_S, wr); g.texParameteri(g.TEXTURE_2D, g.TEXTURE_WRAP_T, wr); if (i === 3) g.generateMipmap(g.TEXTURE_2D);
      g.uniform1i(g.getUniformLocation(pr, ['uIds', 'uDet', 'uLut', 'uWeave'][i]), i);
    });
    const u = new Proxy({}, { get: (o, n) => o[n] ??= g.getUniformLocation(pr, n) });
    g.uniform4i(u.uWave, V.wave[0], V.wave[1], V.lake[0], V.lake[1]); g.uniform4i(u.uKind, V.star[0], V.star[1], 0, 0);
    canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); gl = null; shot.classList.remove('sewn'); });
    gl = { g, u, canvas }; return true;
  }
  const lamps = () => $$('.cast .pet').map((el) => ({ el, x: +el.style.getPropertyValue('--x'), y: +el.style.getPropertyValue('--y'), s: +el.style.getPropertyValue('--s'), on: el.classList.contains('work') ? 1 : 0 }));
  let L = [], dip = 0, pulse = 0, pulseStart = 0, pulseFar = 0, wokenAt = 0;
  function draw(now) {
    const { g, u, canvas } = gl, r = Math.min(1.5, devicePixelRatio || 1), W = Math.round(view.w * r), H = Math.round(view.h * r); if (canvas.width !== W || canvas.height !== H) { canvas.width = W; canvas.height = H; g.viewport(0, 0, W, H); }
    const c = camera(P), k = view.k * c.z, t = passAt(P), hrs = night() ? [2, 3, 4, 5] : [0, 1, 2, 3];
    let i = t.findIndex((v) => v > 0 && v < 1); const done = t.filter((v) => v >= 1).length, A = i < 0 ? hrs[done] : hrs[i], B = i < 0 ? A : hrs[i + 1];
    g.uniform2f(u.uRes, W, H); g.uniform1f(u.uK, k * r); g.uniform1f(u.uK0, view.k); g.uniform2f(u.uO, OX - c.sx / k, OY - c.sy / k);
    g.uniform1i(u.uA, A); g.uniform1i(u.uB, B); g.uniform1f(u.uDir, i < 0 ? 0 : PASS[i][2]); g.uniform1f(u.uFront, i < 0 ? 0 : frontX(i, t[i])); g.uniform1f(u.uT, now / 1000);
    const hr = $('.hero').getBoundingClientRect(), box = $('.hero h1').getBoundingClientRect(), low = $('.hero .acts').getBoundingClientRect(); const X = (x) => OX + (x - c.sx) / k, Y = (y) => OY + (y - c.sy) / k;
    if (hr.bottom > 0) g.uniform4f(u.uCalm, X(box.left - 12), Y(box.top - 10), X($('.hero .lede').getBoundingClientRect().right + 12), Y(low.bottom + 40)); else g.uniform4f(u.uCalm, 0, 0, 0, 0);
    const dusk = [0, .42, .8, 1, 1.08, 1.1], lamp = .30 + .78 * (i < 0 ? dusk[A] : mix(dusk[A], dusk[B], t[i])); g.uniform1f(u.uLamp, lamp);
    glow.v[0] += (glow.to[0] - glow.v[0]) * .12; const a = glow.v[0], breath = 1 + .10 * Math.sin(now / 380);
    L.slice().sort((p, q) => q.s * (q.on || q.el === lead) - p.s * (p.on || p.el === lead)).slice(0, 6).forEach((l, n) => {
      const isL = l.el === lead, on = isL ? 1 : l.on; g.uniform4f(u[`uL[${n}]`], l.x, l.y - l.s * .4, l.s * (isL ? 2.1 : 1.7), on * lamp * (isL ? 1.15 * breath : .85));
      if (isL) g.uniform3f(u[`uC[${n}]`], mix(.80, 1.0, a), mix(.95, .60, a), mix(.42, .20, a)); else g.uniform3f(u[`uC[${n}]`], .80, .95, .42);
    });
    pulse = pulseStart ? (now - pulseStart) / (pulseFar > 400 ? 2700 : 900) : 0; if (pulse >= 1) { pulse = 0; pulseStart = 0; } g.uniform1f(u.uPulse, pulse ? 1 - Math.pow(1 - pulse, 1.7) : 0); g.uniform1f(u.uFar, pulseFar); dip = A > 1 || !answeredYes ? 0 : pulse && pulseFar > 400 ? 1500 * (1 - Math.pow(1 - pulse, 1.7)) : 1e5; g.uniform1f(u.uDip, dip); g.uniform2f(u.uPulseO, LX, LY + 20);
    g.drawArrays(g.TRIANGLES, 0, 3);
  }

  // --- the answer
  let beam;
  function wake() { const up = answeredYes; $$('.cast .pet:not(.lead)').forEach((el) => { const always = +el.style.getPropertyValue('--x') === 1482; if (always) return; pet(el, up ? 'work' : 'rest'); if (!up) el.classList.remove('woke'); }); if (!wokenAt) L = lamps(); dirty = true; }
  function runLight(yes) {
    if (!live || calm.matches) return; const now = performance.now(); pulseStart = now; pulseFar = yes ? 1500 : 210; lead.classList.remove('yes', 'shake'); void lead.offsetWidth; lead.classList.add(yes ? 'yes' : 'shake');
    beam?.cancel(); beam = null;
    if (yes) {
      beam = veil.animate({ strokeDashoffset: [1, 0] }, { duration: 1900, easing: 'cubic-bezier(.45,.05,.3,1)', fill: 'forwards' });
      // each one lights when the thread gets to it
      wokenAt = now; $$('.cast .pet:not(.lead)').forEach((el) => { const x = +el.style.getPropertyValue('--x'); if (x === 1482) return; const d = parseFloat(el.style.getPropertyValue('--d')) * 1000, m = 'rest'; el.classList.replace('work', m); el.classList.remove('woke'); L = lamps(); setTimeout(() => { pet(el, 'work'); el.style.setProperty('--d', '0s'); el.classList.add('woke'); L = lamps(); setTimeout(() => el.style.setProperty('--d', d / 1000 + 's'), 1500); }, d); }); setTimeout(() => { wokenAt = 0; L = lamps(); }, 1800);
    }
  }

  // --- one frame
  function place() {
    const c = camera(P), t = passAt(P), k = view.k; cast.style.transform = `translate3d(${c.x}px,${c.y}px,0) scale(${c.z})`;
    t.forEach((v, i) => { const x = frontX(i, v); clips[i].setAttribute('x', PASS[i][2] < 0 ? x : x - 2400); });
    let i = t.findIndex((v) => v > 0 && v < 1); pin.style.visibility = i < 0 ? 'hidden' : 'visible';
    if (i >= 0) { const d = PASS[i][2], f = seamY[PASS[i][3]], n = (x) => f(x) + 5 * Math.sin(x / 28 * Math.PI), x = frontX(i, t[i]), y = n(x), a = Math.atan2(n(x + d * 9) - n(x - d * 9), d * 18); pin.style.transform = `translate(${(x - 12) * k}px,${(y - 8.7) * k}px) rotate(${a}rad)`; }
    const hour = night() ? [2, 3, 4, 5] : [0, 1, 2, 3], at = hour[t.filter((v) => v > .5).length]; grass.style.setProperty('--gt', ['#2f5a66', '#33406f', '#1b2852', '#151f47', '#0d1534', '#0a1029'][at]);
    steps.forEach((li, n) => li.classList.toggle('on', P >= STEP[n][0] && P < STEP[n][1]));
  }
  const parts = { agents: $('.agents'), privacy: $('.privacy'), install: $('.install'), foot: $('.foot') }, rail = $$('.rail a');
  function where() {
    P = scrollY / view.h; let c = 'hero';
    const mid = innerHeight * .5;
    if (live) { if (P >= STEP[0][0]) c = P < STEP[0][1] ? 's1' : P < STEP[1][0] ? 'gap1' : P < STEP[1][1] ? 's2' : P < STEP[2][0] ? 'gap2' : 's3'; if (P > 4.62) c = 'gap3'; }
    else steps.forEach((li, n) => { if (li.getBoundingClientRect().top < mid) c = 's' + (n + 1); });
    for (const n in parts) { const r = parts[n].getBoundingClientRect(); if (r.top < (n === 'ext' ? innerHeight * .14 : mid)) c = n; }
    if (c === 'ext' && ext.getBoundingClientRect().bottom < innerHeight * .8) c = 'after';
    if (c === 'ext' && view.phone) { if (chapter === 'ext' && held && Math.abs(scrollY - heldAt) < innerHeight * .3) return; c = 'after'; }
    if (c.startsWith('gap') && held && Math.abs(scrollY - heldAt) < innerHeight * .3) return;
    if (c === 'hero' && held && !notch.dataset.scene.startsWith('closed') && Math.abs(scrollY - heldAt) > innerHeight * .28) { held = false; set(want()); mood(); }
    enter(c); if (c === 'ext' && !pick && !view.phone) { const r = ext.getBoundingClientRect(), n = r.height - innerHeight; if (n > 200) choose(EXT[clamp(Math.floor(-r.top / n * 6), 0, 5)], false); }
    let cur = 0; rail.forEach((a, i) => { if ($(a.hash).getBoundingClientRect().top < mid) cur = i; }); rail.forEach((a, i) => a.toggleAttribute('aria-current', i === cur));
    onScreen = shot.getBoundingClientRect().bottom > 0;
    root.classList.toggle('docked', !onScreen || shot.getBoundingClientRect().bottom < innerHeight * .5);   // past the picture the notch sits in the bar, off the words
  }
  let last = 0, ask = 0;
  function frame(now) {
    ask = 0; if (live && gl && onScreen && !document.hidden) { if (dirty || pulseStart || now - last > 40) { if (dirty) place(); draw(now); last = now; dirty = false; } ask = requestAnimationFrame(frame); }
    else if (live && dirty && onScreen) { place(); dirty = false; }
  }
  const kick = () => { if (!ask) ask = requestAnimationFrame(frame); };
  function onScroll() { where(); dirty = true; kick(); }

  const choose = () => {}, sewDown = () => {}, pull = () => {}; let S = [], raf = 0;
  $('.awake').addEventListener('click', () => { if (waiting()) open(); }); $('.awake').style.cursor = 'pointer';
  // ================= extensions: a second panel, inside the page =================
  const stage = $('.stage .ln'), pics = $$('#extensions .stage>img');
  $$('.pick input').forEach((i) => i.addEventListener('change', () => { const v = i.value, own = v === 'shelf' || v === 'voice'; stage.hidden = own; pics.forEach((p) => { p.hidden = p.dataset.for !== v; }); if (!own) stage.dataset.scene = v; }));
  stage.addEventListener('ln:scene', (e) => { const i = $(`.pick [value=${e.detail}]`); if (i) i.checked = true; });
  const CMD = $('.shell-cmd code').textContent.trim();
  $$('[data-copy]').forEach((b) => { const t = $('b', b), was = t.textContent; let back; b.style.minWidth = b.offsetWidth + 'px'; b.addEventListener('click', async () => { let ok = true; try { await navigator.clipboard.writeText(CMD); } catch { ok = false; getSelection().selectAllChildren($('.shell-cmd code')); } clearTimeout(back); t.textContent = ok ? 'Copied' : 'Press ⌘C'; back = setTimeout(() => { t.textContent = was; }, 2000); }); });

  // ================= start =================
  size(); L = lamps(); where(); mood(); if (live) place();
  addEventListener('scroll', () => { onScroll(); if (!raf) raf = requestAnimationFrame(() => { raf = 0; pull(); }); }, { passive: true });
  let wait; new ResizeObserver(() => { clearTimeout(wait); wait = setTimeout(() => { size(); onScroll(); sewDown(); }, S.length ? 140 : 0); }).observe(main);
  addEventListener('resize', () => { size(); onScroll(); }); document.addEventListener('visibilitychange', () => { dirty = true; kick(); });
  new MutationObserver(() => { dirty = true; kick(); }).observe(root, { attributes: true, attributeFilter: ['data-theme'] }); dark.addEventListener('change', () => { dirty = true; kick(); });
  if (live) {
    // three quiet seconds: everything works, then one of them needs you, in the picture and in the notch at once
    if (scrollY < innerHeight * .15) { intro = true; set('closed-working'); mood(); setTimeout(() => { if (intro) { intro = false; if (!held) set(want()); mood(); } }, 1700); }
    dyeCloth().then((ok) => { if (ok) { L = lamps(); dirty = true; draw(performance.now()); shot.classList.add('sewn'); kick(); } else { live = false; root.classList.remove('live'); size(); sewDown(); } });
  }
})();

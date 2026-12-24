/* The hero's "needs you." as glossy letters that lean and dent under the pointer. WebGL, no library.
   Each letter is drawn once, measured (how far each point is from the edge) and inflated by relaxing a membrane over
   its shape; the shader lights the result. The heading's real text stays in the page under the canvas, and shows
   whenever this can't run. The colours are the CSS variables --needs and --needs-light, as six-digit hex. */
(() => {
  const PAD = 22, EM = 150;
  const VS = `#version 300 es
  in vec2 q; uniform vec4 box; uniform vec2 view, shift, pivot; uniform float turn; uniform vec2 sq; out vec2 uv;
  void main(){ uv=q; vec2 p=box.xy+q*box.zw-pivot; p*=sq; float c=cos(turn),s=sin(turn); p=mat2(c,s,-s,c)*p+pivot+shift;
    gl_Position=vec4(p/view*2.-1.,0.,1.); gl_Position.y*=-1.; }`;
  const FS = `#version 300 es
  precision highp float; in vec2 uv; out vec4 o;
  uniform sampler2D map; uniform vec2 tile; uniform float px, fill; uniform vec3 tint, tint2; uniform vec3 dent; uniform vec2 tilt;
  float box(vec3 r, vec3 c, vec2 s, float k){ c=normalize(c); vec3 x=normalize(cross(vec3(0,1,0),c)),y=cross(c,x); float d=dot(r,c); if(d<.05) return 0.; vec2 e=abs(vec2(dot(r,x),dot(r,y))/d)-s; return 1.-smoothstep(-k,k,length(max(e,0.))+min(max(e.x,e.y),0.)); }
  vec3 room(vec3 r){ float up=r.y*.5+.5; vec3 c=mix(vec3(.10,.09,.12),vec3(.62,.64,.70),smoothstep(.25,.95,up));
    c+=box(r,vec3(-.5,.75,.6),vec2(.34,.2),.05)*2.4; c+=box(r,vec3(.95,.15,.35),vec2(.14,.9),.12)*.9; c+=box(r,vec3(-1.,-.1,.3),vec2(.12,.8),.14)*.55; c+=smoothstep(-.4,-.95,r.y)*.22; return c; }
  void main(){
    vec2 p=uv*tile; vec4 t=texture(map,uv); float d=t.y;
    float a=clamp(.5+d*px,0.,1.); if(a<=0.) discard;
    vec2 s=t.zw*fill;
    vec2 v=p-dent.xy; float k=exp(-dot(v,v)/520.)*dent.z; s*=1.-k*.75; s+=v*k*.055;
    vec3 N=normalize(vec3(-s.x,s.y,1.)); N=normalize(N+vec3(tilt,0.)*.35); vec3 R=reflect(vec3(0,0,-1),N); vec3 c;
    float fres=pow(1.-clamp(N.z,0.,1.),3.);
    vec3 e=room(R); c=tint*(.55+.55*N.y*.5+.35*N.z); c+=tint2*pow(clamp(t.x*.02,0.,1.),1.4)*.35; c+=max(e-1.,0.)*.9+fres*.25;
    c=pow(max(c,0.),vec3(.92)); o=vec4(clamp(c,0.,1.)*a,a);
  }`;
  /* Squared distance to the nearest `on` cell, one line at a time (Felzenszwalb and Huttenlocher). */
  function edt(on, w, h) {
    const f = new Float64Array(w * h); for (let i = 0; i < f.length; i++) f[i] = on(i) ? 0 : 1e9;
    const line = (n, get, set) => { const v = new Int32Array(n), z = new Float64Array(n + 1), a = new Float64Array(n); for (let i = 0; i < n; i++) a[i] = get(i); let k = 0; z[0] = -1e18; z[1] = 1e18;
      for (let q = 1; q < n; q++) { let s; do { const r = v[k]; s = (a[q] + q * q - a[r] - r * r) / (2 * q - 2 * r); } while (s <= z[k] && --k > -1); k++; v[k] = q; z[k] = s; z[k + 1] = 1e18; }
      k = 0; for (let q = 0; q < n; q++) { while (z[k + 1] < q) k++; set(q, (q - v[k]) ** 2 + a[v[k]]); } };
    for (let x = 0; x < w; x++) line(h, (y) => f[y * w + x], (y, d) => (f[y * w + x] = d));
    for (let y = 0; y < h; y++) line(w, (x) => f[y * w + x], (x, d) => (f[y * w + x] = d));
    return f;
  }
  function inflate(ch, font, grow) {
    const c = document.createElement('canvas'), x = c.getContext('2d', { willReadFrequently: true }); x.font = font; const m = x.measureText(ch);
    const L = Math.ceil(m.actualBoundingBoxLeft) + PAD, U = Math.ceil(m.actualBoundingBoxAscent) + PAD, w = (c.width = Math.max(4, L + Math.ceil(m.actualBoundingBoxRight) + PAD)), h = (c.height = Math.max(4, U + Math.ceil(m.actualBoundingBoxDescent) + PAD));
    x.font = font; x.lineJoin = 'round'; x.lineWidth = grow * 2; x.fillText(ch, L, U); if (grow) x.strokeText(ch, L, U);
    const px = x.getImageData(0, 0, w, h).data, on = (i) => px[i * 4 + 3] > 127, out = edt(on, w, h), inn = edt((i) => !on(i), w, h);
    const sd = new Float32Array(w * h); for (let i = 0; i < sd.length; i++) sd[i] = on(i) ? Math.sqrt(inn[i]) - .5 : .5 - Math.sqrt(out[i]);
    /* The membrane: every inside point settles a little above the mean of its neighbours; over-relaxed, so it settles fast. */
    const u = new Float32Array(w * h); for (let i = 0; i < u.length; i++) u[i] = sd[i] > 0 ? sd[i] * 14 : 0;
    for (let k = 0; k < 130; k++) for (let y = 1; y < h - 1; y++) for (let X = 1 + ((y + k) & 1), i = y * w + X; X < w - 1; X += 2, i += 2) if (sd[i] > 0) u[i] += 1.86 * ((u[i - 1] + u[i + 1] + u[i - w] + u[i + w] + 2.2) / 4 - u[i]);
    const H = new Float32Array(w * h); for (let i = 0; i < H.length; i++) H[i] = Math.sqrt(Math.max(u[i], 0)) * 1.25;
    const t = new Float32Array(w * h * 4); for (let y = 1; y < h - 1; y++) for (let X = 1; X < w - 1; X++) { const i = y * w + X; t.set([H[i], sd[i], Math.max(-3, Math.min(3, (H[i + 1] - H[i - 1]) / 2)), Math.max(-3, Math.min(3, (H[i + w] - H[i - w]) / 2))], i * 4); }
    for (let i = 0; i < w * h; i++) if (t[i * 4 + 1] === 0) t[i * 4 + 1] = sd[i] || -PAD;
    return { w, h, L, U, adv: m.width, t };
  }
  const hex = (s) => [1, 3, 5].map((i) => (parseInt(s.slice(i, i + 2), 16) / 255) ** 1.15);
  function blowUp(host) {
    const css = getComputedStyle(host), text = host.textContent.trim(), face = `800 ${EM}px ${css.fontFamily}`, GROW = 5, GAP = 6;
    const tint = hex(css.getPropertyValue('--needs').trim()), tint2 = hex(css.getPropertyValue('--needs-light').trim());
    const cv = document.createElement('canvas'), gl = cv.getContext('webgl2', { alpha: true, premultipliedAlpha: true, antialias: false }); if (!gl) return;
    cv.setAttribute('aria-hidden', 'true');
    const prog = gl.createProgram(); for (const [k, s] of [[gl.VERTEX_SHADER, VS], [gl.FRAGMENT_SHADER, FS]]) { const o = gl.createShader(k); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(o)); gl.attachShader(prog, o); }
    gl.linkProgram(prog); gl.useProgram(prog); const U = new Proxy({}, { get: (c, n) => (c[n] ??= gl.getUniformLocation(prog, n)) });
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([0, 0, 1, 0, 0, 1, 1, 1]), gl.STATIC_DRAW); const loc = gl.getAttribLocation(prog, 'q'); gl.enableVertexAttribArray(loc); gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
    gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    let pen = 0, up = 0, down = 0; const L = [];
    for (const ch of text) { if (!ch.trim()) { pen += EM * .3; continue; } const g = inflate(ch, face, GROW), tex = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, tex); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, g.w, g.h, 0, gl.RGBA, gl.FLOAT, g.t); for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v);
      L.push({ g, tex, x: pen - g.L, i: L.length, s: { x: 0, y: 0, r: 0, q: 0, d: 0 }, v: { x: 0, y: 0, r: 0, q: 0, d: 0 }, at: [g.w / 2, g.h / 2] }); g.t = null; pen += g.adv + GAP; up = Math.max(up, g.U); down = Math.max(down, g.h - g.U); }
    /* Sized in em, so it follows the heading; its baseline sits on the hidden text's. */
    const M = 46, W = pen + M * 2, H = up + down + M * 2, size = parseFloat(css.fontSize), dpr = Math.min(2, devicePixelRatio || 1);
    cv.width = Math.ceil(W * size / EM * dpr); cv.height = Math.ceil(H * size / EM * dpr);
    const mark = document.createElement('i'); mark.style.cssText = 'display:inline-block'; host.append(mark);
    const base = (mark.getBoundingClientRect().bottom - host.getBoundingClientRect().top) / size; mark.remove();
    cv.style.cssText = `width:${W / EM}em;height:${H / EM}em;left:${-M / EM}em;top:${base - (M + up) / EM}em`;
    host.append(cv); host.classList.add('is-popped');
    cv.addEventListener('webglcontextlost', () => { cv.remove(); host.classList.remove('is-popped'); });
    const still = matchMedia('(prefers-reduced-motion: reduce)'), ptr = { x: -9e3, y: -9e3, vx: 0, vy: 0, down: 0 }; let vis = true, raf = 0, last = 0, t0 = performance.now();
    const move = (e) => { const r = cv.getBoundingClientRect(), k = r.width / W, x = (e.clientX - r.left) / k, y = (e.clientY - r.top) / k; if (ptr.x > -9e2) { ptr.vx += (x - ptr.x) * .5; ptr.vy += (y - ptr.y) * .5; } ptr.x = x; ptr.y = y; wake(); };
    const doc = document; doc.addEventListener('pointermove', move); doc.addEventListener('pointerdown', (e) => { ptr.x = -9e3; move(e); ptr.down = 1; }); for (const n of ['pointerup', 'pointercancel']) doc.addEventListener(n, () => (ptr.down = 0));
    function frame(now) {
      raf = 0; const dt = Math.min(.033, (now - last) / 1000 || .016); last = now; const T = still.matches ? 3 : (now - t0) / 1000; let busy = 0;
      gl.viewport(0, 0, cv.width, cv.height); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.uniform2f(U.view, W, H); gl.uniform1f(U.px, size / EM * dpr); gl.uniform3fv(U.tint, tint); gl.uniform3fv(U.tint2, tint2);
      for (const l of L) { const { g, s, v } = l, X = M + l.x, Y = M + up - g.U, cx = X + g.w / 2, cy = Y + g.h / 2, dx = ptr.x - cx, dy = ptr.y - cy, near = Math.exp(-(dx * dx / (g.w * g.w * .32) + dy * dy / (g.h * g.h * .32)));
        const birth = still.matches ? 1 : Math.min(1, Math.max(0, (T - l.i * .11) / .55)), full = birth * birth * (3 - 2 * birth);
        const to = { x: 0, y: 0, r: 0, q: 0, d: near * (ptr.down ? 1.25 : .62) };
        if (!still.matches) { v.x += ptr.vx * near * 9; v.y += ptr.vy * near * 7; v.r += (ptr.vx * -Math.sign(dy || 1) * .05 + ptr.vy * .02 * Math.sign(dx)) * near; v.q += (Math.hypot(ptr.vx, ptr.vy) * .035 + ptr.down * .12) * near; }
        for (const n in s) { const K = n === 'd' ? 190 : 150, D = n === 'd' ? 17 : 8.5; v[n] += ((to[n] - s[n]) * K - v[n] * D) * dt; s[n] += v[n] * dt; if (Math.abs(v[n]) > .004 || Math.abs(s[n] - to[n]) > .004) busy = 1; }
        s.x = Math.max(-26, Math.min(26, s.x)); s.y = Math.max(-26, Math.min(26, s.y)); s.r = Math.max(-.32, Math.min(.32, s.r)); s.q = Math.max(-.2, Math.min(.2, s.q));
        if (near > .02) { l.at[0] = ptr.x - X; l.at[1] = ptr.y - Y; }
        const bob = still.matches ? 0 : .5; gl.bindTexture(gl.TEXTURE_2D, l.tex); gl.uniform4f(U.box, X, Y, g.w, g.h); gl.uniform2f(U.tile, g.w, g.h); gl.uniform2f(U.pivot, cx, cy + g.h * .3);
        gl.uniform2f(U.shift, s.x + Math.sin(T * .9 + l.i * 1.7) * 1.2 * bob, s.y + Math.sin(T * 1.25 + l.i * 1.1) * 2.6 * bob + (1 - full) * 16); gl.uniform1f(U.turn, s.r + Math.sin(T * .8 + l.i * 2.3) * .018 * bob); const pop = .72 + .28 * full + Math.sin(birth * Math.PI) * .07; gl.uniform2f(U.sq, (1 + s.q) * pop, (1 - s.q) * pop);
        gl.uniform1f(U.fill, .15 + .85 * full); gl.uniform3f(U.dent, l.at[0], l.at[1], s.d); gl.uniform2f(U.tilt, s.x * .03, -s.y * .03); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); if (birth < 1) busy = 1; }
      ptr.vx *= .6; ptr.vy *= .6; if (vis && (busy || !still.matches)) wake();
    }
    const wake = () => { if (!raf && vis) raf = requestAnimationFrame(frame); };
    new IntersectionObserver(([e]) => { vis = e.isIntersecting; wake(); }).observe(cv); wake();
  }

  const host = document.querySelector('[data-pop]');
  if (host) (window.requestIdleCallback ?? setTimeout)(() => { try { blowUp(host); } catch { /* the plain text stays */ } });
})();

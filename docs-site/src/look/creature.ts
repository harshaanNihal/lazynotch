// A furry creature made of hand-laid strokes. The same seed always draws the same one.
export type Mood = 'asleep' | 'idle' | 'working' | 'needs';

function rng(s: number) {
  return () => ((s = Math.imul(s ^ (s >>> 15), 1 | s)), (s ^= s + Math.imul(s ^ (s >>> 7), 61 | s)), ((s ^ (s >>> 14)) >>> 0) / 4294967296);
}
const POSE = {
  asleep: { w: 62, h: 34, eye: 'shut' },
  idle: { w: 52, h: 44, eye: 'half' },
  working: { w: 50, h: 56, eye: 'open' },
  needs: { w: 48, h: 66, eye: 'wide' },
};

export function creature(state: Mood = 'working', seed = 3) {
  const p = POSE[state], r = rng(seed * 7919 + 11), cx = 80, base = 118, ry = p.h, rx = p.w;
  const f = (v: number) => v.toFixed(1);
  const edge = (t: number) => {
    const a = t * Math.PI * 2, c = Math.cos(a), s = Math.sin(a);
    return [cx + rx * Math.sign(c) * Math.abs(c) ** 0.86 * 0.92, base - ry + -s * ry * (s > 0 ? 1 : 0.96)];
  };
  let hair = '';
  for (let i = 0; i < 230; i++) {
    const t = (i + r() * 0.8) / 230, [x, y] = edge(t), a = t * Math.PI * 2, dx = Math.cos(a), dy = -Math.sin(a);
    let l = 5 + r() * 6;
    const b = (r() - 0.5) * 7 + dx * 2, low = dy > 0.75;
    if (low) l *= 0.4;
    hair += `M${f(x - dx * 7)} ${f(y - dy * 7)}Q${f(x + dx * l * 0.4)} ${f(y + dy * l * 0.4)} ${f(x + dx * l + b * 0.5)} ${f(y + dy * l + (low ? 0 : 2.4) + b * 0.3)}`;
  }
  let fur = '';
  for (let i = 0; i < 150; i++) {
    const a = r() * 6.283, q = Math.sqrt(r()) * 0.86, x = cx + Math.cos(a) * rx * 0.92 * q, y = base - ry + Math.sin(a) * ry * 0.92 * q;
    const l = 5 + r() * 5, k = ((x - cx) / rx) * 3;
    fur += `M${f(x)} ${f(y)}q${f(k * 0.4)} ${f(l * 0.5)} ${f(k)} ${f(l)}`;
  }
  let pts = '';
  for (let i = 0; i <= 60; i++) {
    const [x, y] = edge(i / 60);
    pts += (i ? 'L' : 'M') + f(x) + ' ' + f(y);
  }
  const ey = base - ry * 1.12;
  let eyes = '';
  for (const s of [-1, 1]) {
    const x = cx + s * 15;
    eyes += p.eye === 'shut' ? `<path d="M${x - 7} ${ey + 4}q7 5.5 14 0" class="ln"/>`
      : p.eye === 'half' ? `<path d="M${x - 6.5} ${ey}h13a6.5 7.5 0 0 1-13 0Z" class="ey"/>`
      : `<g class="bl" style="transform-origin:${x}px ${ey}px"><ellipse cx="${x}" cy="${ey}" rx="${p.eye === 'wide' ? 7.4 : 6}" ry="${p.eye === 'wide' ? 10.5 : 9}" class="ey"/><circle cx="${x + 2}" cy="${ey - 3.6}" r="2" class="gl"/></g>`;
  }
  const mouth = state === 'needs' ? `<ellipse cx="${cx}" cy="${ey + 20}" rx="4.4" ry="5.6" class="ey"/>`
    : state === 'working' ? `<path d="M${cx - 5} ${ey + 15}q5 4.5 10 0" class="ln"/>` : '';
  const feet = state === 'asleep' ? '' : [-1, 1].map((s) => `<path class="ft" d="M${cx + s * rx * 0.42 - 8} ${base + 2}q0-9 8-9t8 9q-8 3.4-16 0Z"/>`).join('');
  const arm = state === 'needs' ? `<path class="arm" d="M${cx + rx * 0.8} ${base - ry * 1.1}q14-12 17-34"/><circle class="arm2" cx="${cx + rx * 0.8 + 17}" cy="${base - ry * 1.1 - 37}" r="4.6"/>` : '';
  const ant = state === 'asleep'
    ? `<path class="ln an" d="M${cx + rx * 0.5} ${base - ry * 1.7}q14-6 22 6"/><circle class="tip" cx="${cx + rx * 0.5 + 23}" cy="${base - ry * 1.7 + 8}" r="4"/>`
    : `<path class="ln an" d="M${cx} ${base - ry * 1.92}q-2-10 6-17"/><circle class="tip" cx="${cx + 7}" cy="${base - ry * 1.92 - 20}" r="4.6"/>`;
  return `<svg class="cr ${state}" viewBox="0 0 160 140" aria-hidden="true"><g class="bd">${arm}${ant}${feet}<path class="sk" d="${pts}Z"/><path class="hr" d="${hair}"/><path class="fu" d="${fur}"/>${eyes}${mouth}</g></svg>`;
}

// The stitched drawing of the app. Labels follow the app's own strings.
import { PARTS } from './parts';

// The app's round creature, standing on (x, y).
const pet = (x: number, y: number, s: number, m: 'needs' | 'working' | 'asleep') => {
  const w = 48 * s, h = 40 * s, top = y - h, asleep = m === 'asleep';
  const eyes = [-1, 1].map((d) => `<rect x="${x + d * w * 0.17 - w * 0.06}" y="${top + h * (asleep ? 0.5 : 0.34)}" width="${w * 0.12}" height="${h * (asleep ? 0.07 : 0.26)}" rx="${w * 0.05}" fill="#141a33"/>`);
  const fill = { needs: '#ffb454', working: '#e9f7a1', asleep: '#8d95bb' }[m];
  return `<rect x="${x - w / 2}" y="${top}" width="${w}" height="${h}" rx="${w * 0.38}" fill="${fill}"/>${eyes.join('')}`;
};

// Drawn first, so it runs behind the labels.
const WIRE = '<path class="L D" d="M330 560C400 560 366 420 372 330S420 184 516 180"/>';

const extension = ([name, c, r]: [string, number, number]) => {
  const x = 960 + c * 132, y = 214 + r * 108;
  return `<path class="F hit" d="M${x} ${y + 8}q0-8 8-8h28v-9q0-6 6-6h14q6 0 6 6v9h42q8 0 8 8v64q0 8-8 8h-96q-8 0-8-8Z"/><text x="${x + 16}" y="${y + 64}">${name}</text>`;
};

const SHAPES = [
  `<path class="F hit" d="M400 128H880V160H770Q760 160 760 170V176Q760 194 742 194H538Q520 194 520 176V170Q520 160 510 160H400Z"/>${pet(545, 184, 0.5, 'working')}<circle class="L" cx="735" cy="176" r="7"/><path class="L" d="M735 169a7 7 0 0 1 7 7" stroke-width="3"/>`,
  `<path class="L th" d="M363 280H446"/><rect class="F hit" x="446" y="262" width="54" height="180" rx="12"/>${pet(474, 306, 0.8, 'needs')}${pet(474, 366, 0.8, 'working')}${pet(474, 426, 0.8, 'asleep')}`,
  `<rect class="F hit" x="504" y="262" width="330" height="180" rx="12"/><text x="518" y="286">my-project</text><text class="t2" x="518" y="304">needs you · npm test</text><path class="L th" d="M518 322H820M518 382H820"/><text x="518" y="348">website</text><text class="t2" x="518" y="366">Editing App.swift</text><text x="518" y="408">notes</text><text class="t2" x="518" y="426">Last: Read</text>`,
  `<rect class="F hit" x="446" y="456" width="388" height="136" rx="12"/><text class="t2" x="464" y="482">Permission Request · Bash</text><rect class="L th" x="464" y="494" width="352" height="34" rx="7"/><text class="mo" x="476" y="516">npm test</text><text x="466" y="558" style="font-weight:700">Yes</text><text x="522" y="558">No</text><text class="t2" x="580" y="558">Open terminal</text><text class="t2" x="466" y="581">Deny with reason</text>`,
  `<rect class="F hit" x="292" y="372" width="152" height="74" rx="10"/><path class="L" d="M314 398l9 8-9 8M330 416h13"/><text class="mo" style="font-size:11px;paint-order:stroke;stroke:#2b3764;stroke-width:5px" x="304" y="434">lazynotch-hook.sh</text><path class="L th" d="M426 372v14h18"/>`,
  `<rect class="F hit" x="84" y="470" width="264" height="216" rx="12"/><path class="L" d="M84 498H348"/><circle class="L" cx="102" cy="484" r="4"/><circle class="L" cx="116" cy="484" r="4"/><circle class="L" cx="130" cy="484" r="4"/><text class="mo" x="102" y="528">$ claude</text><text class="mo" x="102" y="550">&gt; Run the tests</text><text class="mo" x="102" y="572">Allow npm test?</text><rect class="K" x="102" y="584" width="8" height="15"/>`,
  ([['Day', 0, 0], ['Music', 1, 0], ['Screens', 0, 1], ['Spend', 1, 1]] as [string, number, number][]).map(extension).join('') +
    `<g class="L"><g transform="translate(0 -70)"><rect x="976" y="302" width="26" height="22" rx="4"/><path d="M976 309h26M1108 322v-18l16-4v18"/><circle cx="1104" cy="322" r="4"/><circle cx="1120" cy="318" r="4"/><rect x="976" y="410" width="30" height="20" rx="3"/><path d="M1108 430v-8M1116 430v-14M1124 430v-20"/></g></g><path class="L th" d="M850 330H944" stroke-dasharray="5 5"/>`,
  `<path class="F hit" d="M960 700V622q0-10 10-10h230q10 0 10 10v78Z"/><path class="L" d="M960 700H1210M1040 700v-46q0-10 10-10h50q10 0 10 10v46M1068 700v-26h14v26"/><circle class="L" cx="1075" cy="667" r="7"/><path class="L th" d="M980 634h40M980 648h40M1132 634h58M1132 648h40"/><path class="L" d="M1226 654h30m-9-8l9 8-9 8"/>`,
];

// Number badge, then label: [x, y, label x, label y, label ends at x].
const AT = [
  [640, 108, 660, 114], [350, 280, 330, 286, 1], [850, 270, 870, 276], [850, 470, 870, 476],
  [276, 360, 256, 366, 1], [84, 452, 104, 458], [960, 178, 980, 184], [960, 594, 980, 600],
];

const frame = `<path class="L" d="M400 128H396Q380 128 380 144V240M880 128H884Q900 128 900 144V230"/><path class="F" d="M430 202H850V600q0 20-20 20H450q-20 0-20-20Z"/><text x="450" y="240" style="font-size:19px">Fleet</text><g class="L"><circle cx="792" cy="233" r="6" style="stroke-dasharray:none"/><circle cx="792" cy="233" r="9.5" style="stroke-dasharray:3.5 3.96;stroke-width:4;stroke-linecap:butt"/><path d="M820 227l12 12M832 227l-12 12"/></g>`;

export const VIEW = '50 80 1230 672';
/** What the drawing zooms to for each part. */
export const VIEWS = [[400, 96, 480, 300], [330, 230, 250, 260], [420, 220, 470, 330], [430, 440, 450, 220], [250, 330, 330, 300], [50, 430, 360, 330], [890, 150, 350, 300], [880, 560, 370, 230]];

// The small words inside a shape are picture, not label: drawn over their link, outside it, so its name stays short.
const WORDS = /<text\b[^>]*>[^<]*<\/text>/g;

/** Each part is a link to its own address. */
export function drawing() {
  const parts = PARTS.map((p, i) => {
    const [x, y, lx, ly, end] = AT[i];
    return `<a class="part" href="#part-${i + 1}" data-n="${i + 1}" aria-label="${i + 1}. ${p.title}">${SHAPES[i].replace(WORDS, '')}<g class="num"><circle cx="${x}" cy="${y}" r="13"/><text x="${x}" y="${y + 5}">${i + 1}</text></g> <text class="lbl" x="${lx}" y="${ly}"${end ? ' text-anchor="end"' : ''}>${p.title}</text></a><g class="ink" aria-hidden="true">${SHAPES[i].match(WORDS)?.join('') ?? ''}</g>`;
  }).join('');
  return `${WIRE}${frame}${parts}`;
}

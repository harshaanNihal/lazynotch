// A table scrolls inside a box of its own, so it stays a table to a screen reader.
// A path in a cell or a long one in a sentence breaks after a slash, never inside a part of it.
const el = (tagName, properties, children = []) => ({ type: 'element', tagName, properties, children });
// Space, or the point after "name/". A leading slash, as in /hooks, stays with its word.
const BREAKS = /(\s+|(?<=[^\s/]\/)(?=\S))/;

const split = (code, inCell) => {
  const classes = code.properties.className ?? [];
  const slashed = code.children.some((t) => t.value?.includes('/'));
  // A short command already stays on one line; only a path in a narrow cell has to give.
  if (classes.includes('short') && !(inCell && slashed)) return;
  // In a sentence, one without a slash keeps breaking anywhere: it has no better place.
  if (!inCell && !slashed) return;
  code.properties.className = classes.filter((c) => c !== 'short');
  code.children = code.children.flatMap((t) => {
    if (t.type !== 'text') return [t];
    const parts = t.value.split(BREAKS).filter(Boolean);
    return parts.flatMap((part, i) => {
      if (/^\s+$/.test(part)) return [{ type: 'text', value: part }];
      // In a sentence, the break points alone: nowrap parts under the page's text-wrap: pretty crash Chrome.
      const seg = inCell ? el('span', { className: ['seg'] }, [{ type: 'text', value: part }]) : { type: 'text', value: part };
      return part.endsWith('/') && i < parts.length - 1 ? [seg, el('wbr', {})] : [seg];
    });
  });
};

export default () => (tree) => {
  const walk = (n, inCell) => {
    if (!n.children) return;
    if (n.tagName === 'pre') return;
    if (n.tagName === 'code') return split(n, inCell);
    n.children.forEach((c) => walk(c, inCell || n.tagName === 'td' || n.tagName === 'th'));
    n.children = n.children.map((c) =>
      c.tagName === 'table' ? el('div', { className: ['tablewrap'] }, [c]) : c,
    );
  };
  walk(tree);
};

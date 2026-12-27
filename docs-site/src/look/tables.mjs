// A table scrolls inside a box of its own, so it stays a table to a screen reader.
// A path or name in a cell breaks after a slash, never inside a part of it.
const el = (tagName, properties, children = []) => ({ type: 'element', tagName, properties, children });
// Space, or the point after "name/". A leading slash, as in /hooks, stays with its word.
const BREAKS = /(\s+|(?<=[^\s/]\/)(?=\S))/;

const split = (code) => {
  const classes = code.properties.className ?? [];
  // A short command without a slash already stays on one line.
  if (classes.includes('short') && !code.children.some((t) => t.value?.includes('/'))) return;
  code.properties.className = classes.filter((c) => c !== 'short');
  code.children = code.children.flatMap((t) => {
    if (t.type !== 'text') return [t];
    const parts = t.value.split(BREAKS).filter(Boolean);
    return parts.flatMap((part, i) => {
      if (/^\s+$/.test(part)) return [{ type: 'text', value: part }];
      const seg = el('span', { className: ['seg'] }, [{ type: 'text', value: part }]);
      return part.endsWith('/') && i < parts.length - 1 ? [seg, el('wbr', {})] : [seg];
    });
  });
};

export default () => (tree) => {
  const walk = (n, inCell) => {
    if (!n.children) return;
    if (inCell && n.tagName === 'code') return split(n);
    n.children.forEach((c) => walk(c, inCell || n.tagName === 'td' || n.tagName === 'th'));
    n.children = n.children.map((c) =>
      c.tagName === 'table' ? el('div', { className: ['tablewrap'] }, [c]) : c,
    );
  };
  walk(tree);
};

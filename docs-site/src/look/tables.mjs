// A table scrolls inside a box of its own, so it stays a table to a screen reader.
export default () => (tree) => {
  const walk = (n) => {
    if (!n.children) return;
    n.children.forEach(walk);
    n.children = n.children.map((c) =>
      c.tagName === 'table' ? { type: 'element', tagName: 'div', properties: { className: ['tablewrap'] }, children: [c] } : c,
    );
  };
  walk(tree);
};

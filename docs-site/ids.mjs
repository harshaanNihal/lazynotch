// "## Title {#old-id}" keeps an address that older links point to.
const text = (n) => n.value ?? (n.children ?? []).map(text).join('');
export default () => (tree, file) => {
  // The page header already shows the description, so a first paragraph that only repeats it goes.
  const first = tree.children.find((n) => n.type === 'element');
  if (first?.tagName === 'p' && text(first).trim() === file.data.astro?.frontmatter.description) {
    tree.children.splice(tree.children.indexOf(first), 1);
  }
  const walk = (n) => {
    if (/^h[1-6]$/.test(n.tagName ?? '')) {
      const last = n.children.at(-1), m = last?.type === 'text' && last.value.match(/\s*\{#([\w-]+)\}\s*$/);
      if (m) { last.value = last.value.slice(0, m.index); (n.properties ??= {}).id = m[1]; }
    }
    // A short command stays on one line.
    if (n.tagName === 'code' && text(n).length <= 26) (n.properties ??= {}).className = [...(n.properties.className ?? []), 'short'];
    (n.children ?? []).forEach(walk);
  };
  walk(tree);
};

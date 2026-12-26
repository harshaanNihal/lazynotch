// "## Title {#old-id}" keeps an address that older links point to.
const text = (n) => n.value ?? (n.children ?? []).map(text).join('');
export default () => (tree) => {
  const walk = (n) => {
    if (/^h[1-6]$/.test(n.tagName ?? '')) {
      const last = n.children.at(-1), m = last?.type === 'text' && last.value.match(/\s*\{#([\w-]+)\}\s*$/);
      if (m) { last.value = last.value.slice(0, m.index); (n.properties ??= {}).id = m[1]; }
    }
    (n.children ?? []).forEach(walk);
  };
  walk(tree);
};

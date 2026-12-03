// Renders ```mermaid code blocks as diagrams, as GitHub does. mdBook has no
// Mermaid support of its own; Mermaid is loaded only on pages that use it.
(function () {
  const blocks = document.querySelectorAll('code.language-mermaid');
  if (blocks.length === 0) return;
  blocks.forEach(function (code) {
    const diagram = document.createElement('pre');
    diagram.className = 'mermaid';
    diagram.textContent = code.textContent;
    diagram.style.cssText = 'background:none;text-align:center;';
    code.parentElement.replaceWith(diagram);
  });
  const dark = /\b(coal|navy|ayu)\b/.test(document.documentElement.className);
  import('https://cdn.jsdelivr.net/npm/mermaid@11.4.1/dist/mermaid.esm.min.mjs')
    .then(function (module) {
      module.default.initialize({
        startOnLoad: false,
        theme: dark ? 'dark' : 'default',
        sequence: { mirrorActors: false },
      });
      return module.default.run({ querySelector: 'pre.mermaid' });
    });
})();

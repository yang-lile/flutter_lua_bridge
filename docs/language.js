// Adds an English / 中文 link to the menu bar of both books. The Chinese book
// is served under zh/ of the English one, with the same page paths; a page
// that exists in one language only links to the other book's front page.
(function () {
  const here = new URL(window.location.href);
  const root = new URL(path_to_root || './', here);   // this book's root
  const chinese = /\/zh\/$/.test(root.pathname);
  const page = here.pathname.slice(root.pathname.length) || 'index.html';
  const otherRoot = new URL(chinese ? '../' : 'zh/', root);
  const target = new URL(page, otherRoot);

  const link = document.createElement('a');
  link.href = target.href; // anchors differ between the languages
  link.textContent = chinese ? 'English' : '中文';
  link.title = chinese ? 'Read this page in English' : '阅读本页中文版';
  link.setAttribute('aria-label', link.title);
  link.className = 'language-switch';
  link.style.cssText = 'font-size:1.4rem;margin:0 0.6rem;text-decoration:none;';

  const buttons = document.querySelector('#mdbook-menu-bar .right-buttons');
  if (!buttons) return;
  buttons.prepend(link);

  fetch(target.href, { method: 'HEAD' }).then(function (response) {
    if (!response.ok) link.href = otherRoot.href;
  }).catch(function () {});
})();

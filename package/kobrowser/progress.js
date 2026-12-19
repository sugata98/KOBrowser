// Only inserted into the local library working copy. Leave page styling,
// motion, form state and the author's event handlers untouched.
(function () {
  const source = document.currentScript.dataset.article;
  const key = "kobrowser:reading:" + source;
  let ready = false, timeout;
  const range = () => Math.max(0, document.documentElement.scrollHeight - innerHeight);
  function save() {
    if (!ready || !range()) return;
    try {
      localStorage.setItem(key, JSON.stringify({
        ratio: Math.min(1, Math.max(0, scrollY / range())), y: scrollY, height: range()
      }));
    } catch (_) { /* A read-only profile should still allow reading. */ }
  }
  addEventListener("load", function () {
    let last;
    try { last = JSON.parse(localStorage.getItem(key)); } catch (_) {}
    if (last && !location.hash && scrollY === 0 && range()) {
      scrollTo(0, last.height === range() ? last.y : Math.round(range() * last.ratio));
    }
    ready = true;
  });
  addEventListener("scroll", function () {
    clearTimeout(timeout);
    timeout = setTimeout(save, 400);
  }, {passive:true});
  addEventListener("pagehide", save);
  document.addEventListener("visibilitychange", () => { if (document.hidden) save(); });
  // Restore same-document anchors even with a base URL for relative media.
  document.addEventListener("click", function (e) {
    const a = e.target.closest && e.target.closest("a[href^='#']");
    if (!a || e.defaultPrevented || a.hasAttribute("target")) return;
    e.preventDefault();
    location.hash = a.getAttribute("href");
  });
})();

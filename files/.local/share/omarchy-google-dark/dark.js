// Follows prefers-color-scheme live; skips pages that already draw dark (a site theme set to Dark).
const media = matchMedia("(prefers-color-scheme: dark)");
const lightPage = () => {
  const m = getComputedStyle(document.body || document.documentElement).backgroundColor.match(/\d+/g);
  return !m || (m.length > 3 && +m[3] === 0) || (m[0] * 0.299 + m[1] * 0.587 + m[2] * 0.114) > 128;
};
const on = () => document.documentElement.classList.contains("og-dark");

// Photos set as a CSS background through a class (avatars, attachment previews, mail images)
// have no inline style to match: tag them, checking only new elements, when the page is idle.
const pending = new Set();
const isPhoto = el => /url\(/.test(getComputedStyle(el).backgroundImage) && !/\.svg|data:image\/svg/.test(getComputedStyle(el).backgroundImage);
const scan = () => {
  for (const root of pending) {
    if (!root.isConnected) continue;
    for (const el of [root, ...root.querySelectorAll("*")]) if (!el.classList.contains("og-media") && isPhoto(el)) el.classList.add("og-media");
  }
  pending.clear();
};
let queued = false;
const queue = node => {
  if (node.nodeType !== 1) return;
  pending.add(node);
  if (!queued) { queued = true; requestIdleCallback(() => { queued = false; if (on()) scan(); else pending.clear(); }, { timeout: 500 }); }
};
new MutationObserver(list => {
  if (!on()) return;
  for (const m of list) {
    if (m.type === "attributes") queue(m.target);
    else m.addedNodes.forEach(queue);
  }
}).observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ["class", "style"] });

const apply = () => {
  document.documentElement.classList.toggle("og-dark", media.matches && lightPage());
  if (on() && document.body) queue(document.body);
};
media.addEventListener("change", apply);
document.documentElement.classList.toggle("og-dark", media.matches); // no white flash before body exists
addEventListener("DOMContentLoaded", apply);
addEventListener("load", apply);

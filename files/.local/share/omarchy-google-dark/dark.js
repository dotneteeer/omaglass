// Follows prefers-color-scheme live; skips pages that already draw dark (a site theme set to Dark).
const media = matchMedia("(prefers-color-scheme: dark)");
const lightPage = () => {
  const m = getComputedStyle(document.body || document.documentElement).backgroundColor.match(/\d+/g);
  return !m || (m.length > 3 && +m[3] === 0) || (m[0] * 0.299 + m[1] * 0.587 + m[2] * 0.114) > 128;
};
const maps = location.pathname.startsWith("/maps") || location.hostname === "maps.google.com";
const on = () => document.documentElement.classList.contains("og-dark");

// Photos set as a CSS background through a class (avatars, attachment previews, mail images)
// have no inline style to match: tag them, checking only new elements, when the page is idle.
const pending = new Set();
// Translucent black panels (Street View captions, Gmail's attachment viewer, tooltips) are already dark: tag them too.
const tag = el => {
  if (el.classList.contains("og-media") || el.classList.contains("og-scrim")) return;
  const cs = getComputedStyle(el), bg = cs.backgroundImage;
  if (/url\(/.test(bg) && !/\.svg|data:image\/svg/.test(bg)) el.classList.add("og-media");
  else {
    const c = cs.backgroundColor.match(/[\d.]+/g), alpha = (c?.[3] ?? 1) * cs.opacity; // "color(srgb …)" has 0–1 channels: still < 80
    if (c && alpha > 0.2 && alpha < 1 && Math.max(c[0], c[1], c[2]) < 80) el.classList.add("og-scrim");
  }
};
const scan = () => {
  for (const root of pending) {
    if (!root.isConnected) continue;
    for (const el of [root, ...root.querySelectorAll("*")]) tag(el);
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
  const root = m => m.target === document.body || m.target === document.documentElement;
  // A site theme switched live (Translate's light/dark button sets a class on <body>): check the page again.
  if (list.some(m => m.type === "attributes" && root(m))) apply();
  if (!on()) return;
  for (const m of list) {
    if (m.type === "childList") m.addedNodes.forEach(queue);
    else if (!root(m)) queue(m.target); // a class on <html>/<body> would rescan the whole page
  }
}).observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ["class", "style"] });

// The whole page is scanned once per switch-on; while on, the observer sees each new element.
let scanned = false;
// Embedded Google frames (frame.js) ask whether this page is inverted; tell them, and again on a switch.
const tellFrames = target => {
  const msg = { ogDark: on() };
  if (target) target.postMessage(msg, "*");
  else for (let i = 0; i < frames.length; i++) frames[i].postMessage(msg, "*");
};
addEventListener("message", e => { if (e.data && e.data.ogAsk && e.source) tellFrames(e.source); });
const apply = () => {
  const was = on();
  document.documentElement.classList.toggle("og-dark", media.matches && lightPage());
  if (on() !== was) tellFrames();
  if (!on()) scanned = false;
  else if (!scanned && document.body) { scanned = true; queue(document.body); }
};
media.addEventListener("change", apply);

// Maps: the canvas is a photo when the URL's "@lat,lng,…" part is "3a" (Street View, photos) or "1500m" (satellite);
// "15z" is the plain map.
if (maps) {
  const mapMode = () => document.documentElement.classList.toggle("og-canvas-photo", /@[-\d.]+,[-\d.]+,[\d.]+[am]\b/.test(location.pathname));
  mapMode();
  navigation.addEventListener("currententrychange", mapMode); // Maps updates the URL with replaceState
}
document.documentElement.classList.toggle("og-dark", media.matches); // no white flash before body exists
addEventListener("DOMContentLoaded", apply);
addEventListener("load", apply);

// Google's widgets that Gmail and Maps embed as iframes (the account menu, the apps grid) are
// other origins: dark.js never runs in them, yet the inverted page around them inverts them too.
// Here only flip their pictures back (account photos), when the frame draws light as the page did.
if (window !== top) {
  const media = matchMedia("(prefers-color-scheme: dark)");
  const lightPage = () => {
    const m = getComputedStyle(document.body || document.documentElement).backgroundColor.match(/\d+/g);
    return !m || (m.length > 3 && +m[3] === 0) || (m[0] * 0.299 + m[1] * 0.587 + m[2] * 0.114) > 128;
  };
  const apply = () => document.documentElement.classList.toggle("og-frame", media.matches && lightPage());
  media.addEventListener("change", apply);
  addEventListener("DOMContentLoaded", apply);
  addEventListener("load", apply);
}

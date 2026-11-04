// Follows prefers-color-scheme live; skips pages that already draw dark (a site theme set to Dark).
const media = matchMedia("(prefers-color-scheme: dark)");
const lightPage = () => {
  const m = getComputedStyle(document.body || document.documentElement).backgroundColor.match(/\d+/g);
  return !m || (m.length > 3 && +m[3] === 0) || (m[0] * 0.299 + m[1] * 0.587 + m[2] * 0.114) > 128;
};
const apply = () => document.documentElement.classList.toggle("og-dark", media.matches && lightPage());
media.addEventListener("change", apply);
document.documentElement.classList.toggle("og-dark", media.matches); // no white flash before body exists
addEventListener("DOMContentLoaded", apply);
addEventListener("load", apply);

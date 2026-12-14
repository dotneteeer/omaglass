// Google widgets embedded as iframes (Gmail's account menu, the apps grid, contact cards) are other
// origins or navigated about:blank frames: dark.js never runs in them, yet the inverted page around
// them inverts them too. Here only flip their pictures back (account photos), and only while the
// top page says it is inverted (dark.js answers), so a Google frame on any other site is left alone.
if (window !== top) {
  const set = on => document.documentElement.classList.toggle("og-frame", !!on);
  addEventListener("message", e => {
    if (e.source === top && e.data && typeof e.data.ogDark === "boolean") set(e.data.ogDark);
  });
  top.postMessage({ ogAsk: true }, "*");
}

/* Shared motion helpers for the fact Short. Every effect is a set of plain
 * timeline tweens, so it is a pure function of timeline time. */
(function () {
  function rnd(seed) { let s = seed >>> 0 || 1; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }
  // A camera shake: n quick jolts that decay to rest.
  function shake(tl, target, at, dur, amp, seed) {
    const r = rnd(seed || 3), n = Math.max(4, Math.round(dur / 0.04));
    for (let i = 0; i < n; i++) {
      const k = 1 - i / n;
      tl.to(target, { x: (r() * 2 - 1) * amp * k, y: (r() * 2 - 1) * amp * k, rotation: (r() * 2 - 1) * amp * 0.04 * k, duration: dur / n, ease: "none" }, at + (i * dur) / n);
    }
    tl.to(target, { x: 0, y: 0, rotation: 0, duration: 0.05, ease: "none" }, at + dur);
  }
  // A punch-in: a quick scale bump that settles.
  function punch(tl, target, at, amt, origin) {
    tl.fromTo(target, { scale: 1 + amt, transformOrigin: origin || "540px 960px" }, { scale: 1, duration: 0.45, ease: "expo.out", immediateRender: false }, at);
  }
  // A white (or coloured) flash frame on an overlay rect.
  function flash(tl, target, at, peak, len) {
    tl.fromTo(target, { opacity: peak == null ? 0.9 : peak }, { opacity: 0, duration: len || 0.22, ease: "power2.out", immediateRender: false }, at);
  }
  window.FX = { shake, punch, flash, rnd };
})();

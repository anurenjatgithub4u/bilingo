/* A phone and a thumb as SVG, shared by the scenes.
 *
 * Phone.mount(g, {id}) draws a 440 x 860 phone centred on (0,0) into <g> and
 * returns a handle: {screen, lock, home, glow, dark, shackle, clock}.
 *   lock  = the lock screen layer (wallpaper, clock, padlock), slides up to unlock
 *   home  = the home screen under it
 * Phone.unlock(handle, p) draws the unlock at progress p (0 locked .. 1 open):
 * the shackle springs open, the lock screen slides away, the home screen
 * settles in. Phone.setClock(handle, "9:41") changes the lock screen time.
 * Phone.thumb(g) draws a thumb tip (pointing up) centred on (0,0). */
(function () {
  const NS = "http://www.w3.org/2000/svg";
  function el(t, a, p) { const n = document.createElementNS(NS, t); for (const k in a) n.setAttribute(k, a[k]); if (p) p.appendChild(n); return n; }
  const W = 440, H = 860, R = 60;
  const ease = (x) => (x < 0 ? 0 : x > 1 ? 1 : x * x * (3 - 2 * x));

  function mount(g, o) {
    const id = o.id;
    const d = el("defs", {}, g);
    const cp = el("clipPath", { id: id + "-clip" }, d);
    el("rect", { x: -W / 2 + 16, y: -H / 2 + 16, width: W - 32, height: H - 32, rx: R - 14 }, cp);
    const lg = el("linearGradient", { id: id + "-wall", x1: 0, y1: 0, x2: 0.4, y2: 1 }, d);
    el("stop", { offset: 0, "stop-color": o.wallTop || "#3B2A6E" }, lg);
    el("stop", { offset: 1, "stop-color": o.wallBottom || "#E0565B" }, lg);
    const hg = el("linearGradient", { id: id + "-home", x1: 0, y1: 0, x2: 0, y2: 1 }, d);
    el("stop", { offset: 0, "stop-color": "#1B2550" }, hg);
    el("stop", { offset: 1, "stop-color": "#3A2E6E" }, hg);
    const glow = el("rect", { x: -W / 2 - 60, y: -H / 2 - 60, width: W + 120, height: H + 120, rx: R + 50, fill: o.glow || "#5C8CFF", opacity: 0 }, g);
    el("rect", { x: -W / 2, y: -H / 2, width: W, height: H, rx: R, fill: "#14131B", stroke: "#34323F", "stroke-width": 4 }, g);
    const screen = el("g", { "clip-path": `url(#${id}-clip)` }, g);

    // Home screen: app grid on a dark wallpaper.
    const home = el("g", {}, screen);
    el("rect", { x: -W / 2, y: -H / 2, width: W, height: H, fill: `url(#${id}-home)` }, home);
    const grid = el("g", {}, home);
    const cols = ["#E1306C", "#25D366", "#FF3B30", "#4C6EF5", "#FF9500", "#9B5CFF", "#1DB954", "#5AC8FA", "#FFD60A", "#34A0A4", "#FF5C8A", "#7FB2FF"];
    for (let i = 0; i < 12; i++) {
      const x = -140 + (i % 3) * 140, y = -250 + Math.floor(i / 3) * 150;
      el("rect", { x: x - 46, y: y - 46, width: 92, height: 92, rx: 26, fill: cols[i] }, grid);
    }
    for (let i = 0; i < 4; i++) el("rect", { x: -165 + i * 95, y: 300, width: 76, height: 76, rx: 22, fill: "#FFFFFF", opacity: 0.25 }, home);

    // Lock screen on top: wallpaper, date, big clock, padlock, swipe bar.
    const lock = el("g", {}, screen);
    el("rect", { x: -W / 2, y: -H / 2, width: W, height: H, fill: `url(#${id}-wall)` }, lock);
    el("circle", { cx: 120, cy: 220, r: 170, fill: "#FFFFFF", opacity: 0.07 }, lock);
    const pad = el("g", { transform: "translate(0 -300)" }, lock);
    el("rect", { x: -20, y: 0, width: 40, height: 32, rx: 8, fill: "#FFFFFF" }, pad);
    const shackle = el("path", { d: "M-12,0 L-12,-10 C-12,-26 12,-26 12,-10 L12,0", fill: "none", stroke: "#FFFFFF", "stroke-width": 6, "stroke-linecap": "round" }, pad);
    el("text", { x: 0, y: -200, "text-anchor": "middle", "font-size": 30, "font-weight": 800, fill: "#FFFFFF", opacity: 0.85, "font-family": "Nunito Local, sans-serif" }, lock).textContent = "Monday, 1 December";
    const clock = el("text", { x: 0, y: -100, "text-anchor": "middle", "font-size": 118, "font-weight": 900, fill: "#FFFFFF", "font-family": "Nunito Local, sans-serif" }, lock);
    clock.textContent = o.time || "9:41";
    el("rect", { x: -70, y: H / 2 - 48, width: 140, height: 8, rx: 4, fill: "#FFFFFF", opacity: 0.85 }, lock);
    const dark = el("rect", { x: -W / 2, y: -H / 2, width: W, height: H, fill: "#000000", opacity: 0 }, screen);
    const handle = { screen, lock, home, grid, glow, dark, shackle, clock };
    unlock(handle, 0);
    return handle;
  }

  /** p: 0 locked, 1 unlocked. The shackle opens first, then the lock screen slides up. */
  function unlock(h, p) {
    const open = ease(p / 0.3);
    h.shackle.setAttribute("transform", `translate(${(open * 14).toFixed(1)} ${(-open * 10).toFixed(1)})`);
    const slide = ease((p - 0.25) / 0.75);
    h.lock.setAttribute("transform", `translate(0 ${(-H * slide).toFixed(1)})`);
    h.lock.setAttribute("opacity", (1 - slide * 0.6).toFixed(2));
    const s = 1.12 - 0.12 * slide;
    h.grid.setAttribute("transform", `scale(${s.toFixed(3)})`);
    h.grid.setAttribute("opacity", (0.3 + 0.7 * slide).toFixed(2));
  }

  function setClock(h, text) { if (h.clock.textContent !== text) h.clock.textContent = text; }

  function thumb(g) {
    el("path", { d: "M-70,40 C-74,-60 -50,-120 0,-120 C50,-120 74,-60 70,40 L70,260 L-70,260 Z", fill: "#C98E66", stroke: "#97593A", "stroke-width": 5 }, g);
    el("path", { d: "M-40,-60 C-40,-96 40,-96 40,-60 C40,-34 -40,-34 -40,-60 Z", fill: "#E8B89A", opacity: 0.9 }, g);
  }
  window.Phone = { mount, unlock, setClock, thumb, el, W, H };
})();

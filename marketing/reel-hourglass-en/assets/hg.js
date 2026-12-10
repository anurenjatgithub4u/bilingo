/* The hourglass of the film, as a parametric SVG drawing.
 * HG.mount(g, {id, sand, sand2, glass, frame}) draws it centred on (0,0) into <g>
 * and returns {set(state), crack, glowG}. state: top 0..1 (sand left above),
 * bot 0..1 (sand below), flow 0..1 (stream opacity), t (seconds, moves the stream),
 * speed (stream px/s). Half-size: HG.W x HG.H. */
(function () {
  const NS = "http://www.w3.org/2000/svg";
  function el(t, a, p) { const n = document.createElementNS(NS, t); for (const k in a) n.setAttribute(k, a[k]); if (p) p.appendChild(n); return n; }
  const W = 250, H = 400, N = 16;
  const TOP = `M${-W},${-H} C${-W},${-H * 0.35} ${-N},${-H * 0.15} ${-N},0 L${N},0 C${N},${-H * 0.15} ${W},${-H * 0.35} ${W},${-H} Z`;
  const BOT = `M${-W},${H} C${-W},${H * 0.35} ${-N},${H * 0.15} ${-N},0 L${N},0 C${N},${H * 0.15} ${W},${H * 0.35} ${W},${H} Z`;
  function mount(g, o) {
    const id = o.id, sand = o.sand || "#FFB938", sand2 = o.sand2 || "#FF7A1A", glass = o.glass || "#D8E8FF", frame = o.frame || "#C9A15A";
    const d = el("defs", {}, g);
    const lg = el("linearGradient", { id: id + "-s", x1: 0, y1: 0, x2: 0, y2: 1 }, d);
    el("stop", { offset: 0, "stop-color": sand }, lg); el("stop", { offset: 1, "stop-color": sand2 }, lg);
    const fl = el("filter", { id: id + "-gl", x: "-60%", y: "-60%", width: "220%", height: "220%" }, d);
    el("feGaussianBlur", { stdDeviation: 26 }, fl);
    const ct = el("clipPath", { id: id + "-ct" }, d); el("path", { d: TOP }, ct);
    const cb = el("clipPath", { id: id + "-cb" }, d); el("path", { d: BOT }, cb);
    const glowG = el("g", { filter: `url(#${id}-gl)`, opacity: 0.75 }, g);
    const gTop = el("rect", { x: -W, width: 2 * W, fill: sand, "clip-path": `url(#${id}-ct)` }, glowG);
    const gBot = el("rect", { x: -W, width: 2 * W, fill: sand, "clip-path": `url(#${id}-cb)` }, glowG);
    el("path", { d: TOP, fill: glass, opacity: 0.07 }, g);
    el("path", { d: BOT, fill: glass, opacity: 0.07 }, g);
    const sTop = el("rect", { x: -W, width: 2 * W, fill: `url(#${id}-s)`, "clip-path": `url(#${id}-ct)` }, g);
    const dip = el("ellipse", { cx: 0, rx: W * 0.7, ry: 26, fill: "#000000", opacity: 0.22, "clip-path": `url(#${id}-ct)` }, g);
    const sBot = el("rect", { x: -W, width: 2 * W, fill: `url(#${id}-s)`, "clip-path": `url(#${id}-cb)` }, g);
    const mound = el("ellipse", { cx: 0, rx: W * 0.55, ry: 38, fill: sand, "clip-path": `url(#${id}-cb)` }, g);
    const stream = el("line", { x1: 0, x2: 0, y1: -4, stroke: sand, "stroke-width": 8, "stroke-linecap": "round", "stroke-dasharray": "12 12" }, g);
    el("path", { d: TOP, fill: "none", stroke: glass, "stroke-width": 7, opacity: 0.85 }, g);
    el("path", { d: BOT, fill: "none", stroke: glass, "stroke-width": 7, opacity: 0.85 }, g);
    el("path", { d: `M${-W + 46},${-H + 50} C${-W + 46},${-H * 0.45} ${-W * 0.45},${-H * 0.25} ${-N - 22},${-H * 0.07}`, fill: "none", stroke: "#FFFFFF", "stroke-width": 10, opacity: 0.3, "stroke-linecap": "round" }, g);
    el("path", { d: `M${W - 40},${H - 60} C${W - 40},${H * 0.5} ${W * 0.5},${H * 0.28} ${N + 26},${H * 0.08}`, fill: "none", stroke: "#FFFFFF", "stroke-width": 7, opacity: 0.18, "stroke-linecap": "round" }, g);
    for (const x of [-W - 34, W + 20]) el("rect", { x, y: -H, width: 14, height: 2 * H, rx: 7, fill: frame, opacity: 0.9 }, g);
    for (const y of [-H - 32, H]) el("rect", { x: -W - 56, y, width: 2 * W + 112, height: 32, rx: 16, fill: frame }, g);
    const crack = el("path", { d: `M${W * 0.62},${H * 0.72} L${W * 0.3},${H * 0.52} L${W * 0.42},${H * 0.36} L${W * 0.05},${H * 0.22} M${W * 0.3},${H * 0.52} L${-W * 0.1},${H * 0.6} L${-W * 0.3},${H * 0.82} M${W * 0.42},${H * 0.36} L${W * 0.7},${H * 0.3}`, fill: "none", stroke: "#FFFFFF", "stroke-width": 6, "stroke-linecap": "round", "stroke-linejoin": "round", opacity: 0 }, g);
    return {
      crack, glowG,
      set(s) {
        const yt = -H * 0.93 * s.top;
        for (const n of [sTop, gTop]) { n.setAttribute("y", yt.toFixed(1)); n.setAttribute("height", (-yt + 2).toFixed(1)); }
        dip.setAttribute("cy", yt.toFixed(1)); dip.setAttribute("opacity", s.top > 0.02 ? 0.22 : 0);
        const yb = H - H * 0.93 * s.bot;
        for (const n of [sBot, gBot]) { n.setAttribute("y", yb.toFixed(1)); n.setAttribute("height", (H - yb + 2).toFixed(1)); }
        mound.setAttribute("cy", yb.toFixed(1)); mound.setAttribute("opacity", s.bot > 0.01 ? 1 : 0);
        stream.setAttribute("y2", (s.y2 != null ? s.y2 : yb).toFixed(1));
        stream.setAttribute("opacity", (s.flow == null ? 1 : s.flow).toFixed(3));
        stream.setAttribute("stroke-dashoffset", (-(s.t || 0) * (s.speed || 520)).toFixed(1));
      },
    };
  }
  window.HG = { mount, W, H, el };
})();

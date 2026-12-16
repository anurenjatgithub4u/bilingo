/* Arjun: the one character of the film, as a parametric SVG rig.
 *
 * Rig.mount(svgGroup) draws him into an SVG <g> and returns a handle whose
 * apply(state) redraws every part from one state object. GSAP tweens a plain
 * state object and calls apply() in onUpdate, so every frame is a pure function
 * of timeline time.
 *
 * Local box: 600 x 900. Head centre (300, 250), shoulders at y 470.
 * state:
 *   age      0 = 23, 0.5 = 27, 1 = 33 (stubble, under-eye, grey, fuller jaw)
 *   smile    -1 sad .. 0 neutral .. 1 smile
 *   open     0..1 mouth open (a laugh, a breath, speech)
 *   sad      0..1 inner brows up, lids heavier
 *   eye      0..1 lid opening (blink = 0.05)
 *   lx, ly   -1..1 where he looks
 *   tilt     head rotation in degrees
 *   nod      head drop in px
 *   breath   0..1 chest rise
 *   glow     0..1 phone light on the face (cool)
 *   warm     0..1 sunlight on the face
 *   tear     0..1 a tear line under the left eye
 *   shirt    hex colour of the T-shirt
 *   phone    0..1 phone held up (1) or lowered out of frame (0)
 *   armR     0..1 right arm reaches up (picking the phone, a tap)
 */
(function () {
  const NS = "http://www.w3.org/2000/svg";
  const SKIN = "#B5764F";
  const SKIN_D = "#97593A";
  const SKIN_L = "#C98E66";
  const HAIR = "#17110F";
  const LIP = "#7A3A2E";

  function el(tag, attrs, parent) {
    const n = document.createElementNS(NS, tag);
    for (const k in attrs) n.setAttribute(k, attrs[k]);
    if (parent) parent.appendChild(n);
    return n;
  }
  const mix = (a, b, t) => a + (b - a) * t;
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

  let uid = 0;

  function mount(root, opts) {
    const id = "rig" + ++uid + (opts && opts.id ? opts.id : "");
    const defs = el("defs", {}, root);
    // Phone light from below, sunlight from the upper left.
    const gGlow = el("linearGradient", { id: id + "glow", x1: 0, y1: 1, x2: 0, y2: 0 }, defs);
    el("stop", { offset: 0, "stop-color": "#8FC0FF", "stop-opacity": 0.95 }, gGlow);
    el("stop", { offset: 0.55, "stop-color": "#6E9DF0", "stop-opacity": 0.35 }, gGlow);
    el("stop", { offset: 1, "stop-color": "#4A6FD0", "stop-opacity": 0 }, gGlow);
    const gWarm = el("linearGradient", { id: id + "warm", x1: 0, y1: 0, x2: 1, y2: 0.4 }, defs);
    el("stop", { offset: 0, "stop-color": "#FFD39A", "stop-opacity": 0.75 }, gWarm);
    el("stop", { offset: 1, "stop-color": "#FFB36B", "stop-opacity": 0 }, gWarm);
    const gShade = el("radialGradient", { id: id + "shade", cx: 0.5, cy: 0.42, r: 0.62 }, defs);
    el("stop", { offset: 0.6, "stop-color": "#000", "stop-opacity": 0 }, gShade);
    el("stop", { offset: 1, "stop-color": "#3A1A0C", "stop-opacity": 0.35 }, gShade);
    const faceD =
      "M300,118 C382,118 420,172 420,252 C420,322 390,380 342,402 C322,411 278,411 258,402 C210,380 180,322 180,252 C180,172 218,118 300,118 Z";
    const clipFace = el("clipPath", { id: id + "face" }, defs);
    el("path", { d: faceD }, clipFace);
    const clipL = el("clipPath", { id: id + "eyeL" }, defs);
    const clipLe = el("ellipse", { cx: 256, cy: 252, rx: 21, ry: 13 }, clipL);
    const clipR = el("clipPath", { id: id + "eyeR" }, defs);
    const clipRe = el("ellipse", { cx: 344, cy: 252, rx: 21, ry: 13 }, clipR);

    const body = el("g", { id: id + "-body" }, root);
    // Torso.
    const torso = el("g", {}, body);
    const shirt = el(
      "path",
      {
        d: "M96,900 C96,640 132,520 222,478 C252,466 348,466 378,478 C468,520 504,640 504,900 Z",
      },
      torso,
    );
    const shirtShade = el(
      "path",
      {
        d: "M96,900 C96,640 132,520 222,478 C200,560 190,700 200,900 Z",
        fill: "#000",
        opacity: 0.16,
      },
      torso,
    );
    const shirtShadeR = el(
      "path",
      {
        d: "M504,900 C504,640 468,520 378,478 C410,560 420,700 410,900 Z",
        fill: "#000",
        opacity: 0.1,
      },
      torso,
    );
    // Neck and collar.
    el("path", { d: "M262,372 L338,372 L342,478 C320,492 280,492 258,478 Z", fill: SKIN_D }, body);
    el("path", { d: "M258,474 C280,496 320,496 342,474", fill: "none", stroke: "#000", "stroke-opacity": 0.22, "stroke-width": 8 }, body);

    // Head.
    const head = el("g", {}, root);
    el("path", { d: "M176,248 C168,140 228,86 304,88 C388,90 436,150 426,256 C420,300 410,320 402,330 L198,330 C188,312 178,290 176,248 Z", fill: HAIR }, head);
    const earL = el("ellipse", { cx: 182, cy: 266, rx: 15, ry: 27, fill: SKIN_D }, head);
    const earR = el("ellipse", { cx: 418, cy: 266, rx: 15, ry: 27, fill: SKIN_D }, head);
    const faceG = el("g", {}, head);
    const face = el("path", { d: faceD, fill: SKIN }, faceG);
    const inFace = el("g", { "clip-path": `url(#${id}face)` }, faceG);
    el("rect", { x: 160, y: 100, width: 280, height: 320, fill: `url(#${id}shade)` }, inFace);
    // Cheek light and nose bridge highlight.
    el("ellipse", { cx: 238, cy: 300, rx: 38, ry: 22, fill: SKIN_L, opacity: 0.35 }, inFace);
    el("ellipse", { cx: 362, cy: 300, rx: 38, ry: 22, fill: SKIN_L, opacity: 0.25 }, inFace);
    const stubble = el(
      "path",
      {
        d: "M196,300 C208,378 254,412 300,412 C346,412 392,378 404,300 C392,344 360,364 334,354 C318,348 282,348 266,354 C240,364 208,344 196,300 Z M262,318 C282,312 318,312 338,318 C330,330 314,326 300,326 C286,326 270,330 262,318 Z",
        fill: "#1E1512",
      },
      inFace,
    );
    const bagL = el("path", { d: "M236,272 C248,282 266,282 278,272", fill: "none", stroke: SKIN_D, "stroke-width": 4, "stroke-linecap": "round" }, inFace);
    const bagR = el("path", { d: "M322,272 C334,282 352,282 364,272", fill: "none", stroke: SKIN_D, "stroke-width": 4, "stroke-linecap": "round" }, inFace);
    const glowFace = el("rect", { x: 160, y: 100, width: 280, height: 320, fill: `url(#${id}glow)` }, inFace);
    const warmFace = el("rect", { x: 160, y: 100, width: 280, height: 320, fill: `url(#${id}warm)` }, inFace);

    // Eyes.
    const eyes = [];
    for (const [cx, clip] of [
      [256, id + "eyeL"],
      [344, id + "eyeR"],
    ]) {
      const g = el("g", {}, inFace);
      const white = el("ellipse", { cx, cy: 252, rx: 21, ry: 13, fill: "#F4EEE8" }, g);
      const ig = el("g", { "clip-path": `url(#${clip})` }, g);
      const iris = el("circle", { cx, cy: 253, r: 11, fill: "#3A2216" }, ig);
      const pupil = el("circle", { cx, cy: 253, r: 5.5, fill: "#0C0705" }, ig);
      const shine = el("circle", { cx: cx + 4, cy: 248, r: 3.2, fill: "#FFFFFF" }, ig);
      const phoneShine = el("circle", { cx: cx - 3, cy: 258, r: 2.4, fill: "#BFD8FF", opacity: 0 }, ig);
      const lid = el("path", { fill: "none", stroke: "#1B0F0A", "stroke-width": 4.5, "stroke-linecap": "round" }, g);
      const lidSkin = el("path", { fill: SKIN }, g);
      eyes.push({ cx, white, iris, pupil, shine, phoneShine, lid, lidSkin });
    }
    const browL = el("path", { fill: "none", stroke: HAIR, "stroke-width": 9, "stroke-linecap": "round" }, inFace);
    const browR = el("path", { fill: "none", stroke: HAIR, "stroke-width": 9, "stroke-linecap": "round" }, inFace);
    el("path", { d: "M300,262 C297,284 288,298 291,306 C297,314 310,313 314,305", fill: "none", stroke: SKIN_D, "stroke-width": 4.5, "stroke-linecap": "round" }, inFace);
    const mouth = el("path", { fill: LIP }, inFace);
    const teeth = el("path", { fill: "#F7F1EA" }, inFace);
    const mouthLine = el("path", { fill: "none", stroke: "#4A1F18", "stroke-width": 4, "stroke-linecap": "round" }, inFace);
    inFace.appendChild(glowFace);
    inFace.appendChild(warmFace);
    const tear = el("path", { d: "M248,270 C246,284 247,296 250,306", fill: "none", stroke: "#CFE6FF", "stroke-width": 4, "stroke-linecap": "round", opacity: 0 }, head);
    // Messy hair on top.
    el(
      "path",
      {
        d: "M182,246 C172,162 214,98 296,94 C372,90 432,138 424,244 C414,204 404,186 394,178 C380,194 350,182 336,166 C320,184 290,190 266,172 C250,190 226,192 208,184 C198,202 190,222 182,246 Z",
        fill: HAIR,
      },
      head,
    );
    el("path", { d: "M236,108 L214,72 L262,96 Z M292,96 L296,58 L324,96 Z M348,102 L384,76 L376,116 Z M394,150 L428,140 L412,176 Z M200,156 L170,148 L190,186 Z", fill: HAIR }, head);
    el("path", { d: "M262,172 C280,150 300,140 330,136 M336,166 C350,150 368,144 392,146", fill: "none", stroke: "#3A2A24", "stroke-width": 3, "stroke-linecap": "round", opacity: 0.8 }, head);
    const grey = el("path", { d: "M214,170 C226,150 244,138 262,132 M372,140 C390,148 404,162 410,180", fill: "none", stroke: "#B9B3AE", "stroke-width": 3, "stroke-linecap": "round", opacity: 0 }, head);

    // Arms and the phone (held at the chest, its back to us).
    const arms = el("g", {}, root);
    const sleeveL = el("path", { fill: "none", "stroke-width": 70, "stroke-linecap": "round" }, arms);
    const sleeveR = el("path", { fill: "none", "stroke-width": 70, "stroke-linecap": "round" }, arms);
    const foreL = el("path", { fill: "none", stroke: SKIN, "stroke-width": 46, "stroke-linecap": "round" }, arms);
    const foreR = el("path", { fill: "none", stroke: SKIN, "stroke-width": 46, "stroke-linecap": "round" }, arms);
    const phone = el("g", {}, arms);
    el("rect", { x: -48, y: -92, width: 96, height: 184, rx: 16, fill: "#14161C" }, phone);
    el("rect", { x: -44, y: -88, width: 88, height: 176, rx: 13, fill: "none", stroke: "#2E323C", "stroke-width": 3 }, phone);
    el("rect", { x: -34, y: -78, width: 30, height: 40, rx: 9, fill: "#22252D" }, phone);
    el("circle", { cx: -24, cy: -66, r: 6, fill: "#0B0C10" }, phone);
    el("circle", { cx: -14, cy: -50, r: 6, fill: "#0B0C10" }, phone);
    const phoneRim = el("rect", { x: -50, y: -94, width: 100, height: 188, rx: 17, fill: "none", stroke: "#9EC4FF", "stroke-width": 4, opacity: 0 }, phone);
    const handL = el("ellipse", { rx: 24, ry: 36, fill: SKIN }, arms);
    const handR = el("ellipse", { rx: 24, ry: 34, fill: SKIN }, arms);
    const thumbR = el("path", { fill: "none", stroke: SKIN_D, "stroke-width": 4, "stroke-linecap": "round" }, arms);

    function apply(s) {
      const age = clamp(s.age ?? 0, 0, 1);
      const smile = s.smile ?? 0;
      const open = clamp(s.open ?? 0, 0, 1);
      const sad = clamp(s.sad ?? 0, 0, 1);
      const eye = clamp(s.eye ?? 1, 0.03, 1);
      const lx = s.lx ?? 0;
      const ly = s.ly ?? 0;
      const breath = s.breath ?? 0;
      const phoneUp = clamp(s.phone ?? 1, 0, 1);
      const armR = clamp(s.armR ?? 0, 0, 1);

      shirt.setAttribute("fill", s.shirt || "#3F6E7A");
      torso.setAttribute("transform", `translate(300 900) scale(${1 + breath * 0.012} ${1 + breath * 0.022}) translate(-300 -900)`);
      // Head: tilt about the neck, nod, a slightly fuller jaw with age.
      const nod = (s.nod ?? 0) - breath * 4;
      head.setAttribute("transform", `translate(0 ${nod}) rotate(${s.tilt ?? 0} 300 390)`);
      faceG.setAttribute("transform", `translate(300 300) scale(${1 + age * 0.035} ${1 + age * 0.015}) translate(-300 -300)`);
      stubble.setAttribute("opacity", (mix(0.04, 0.6, age)).toFixed(3));
      bagL.setAttribute("opacity", (age * 0.85 + sad * 0.2).toFixed(3));
      bagR.setAttribute("opacity", (age * 0.85 + sad * 0.2).toFixed(3));
      grey.setAttribute("opacity", (clamp(age * 1.6 - 0.6, 0, 1)).toFixed(3));
      glowFace.setAttribute("opacity", (s.glow ?? 0).toFixed(3));
      warmFace.setAttribute("opacity", (s.warm ?? 0).toFixed(3));
      tear.setAttribute("opacity", (s.tear ?? 0).toFixed(3));
      tear.setAttribute("d", `M248,270 C246,${270 + 14 * (s.tear ?? 0)} 247,${270 + 26 * (s.tear ?? 0)} 250,${270 + 36 * (s.tear ?? 0)}`);

      // Eyes: lids close from the top; sadness lowers the upper lid a little.
      const lidOpen = eye * (1 - sad * 0.25) * (1 - age * 0.08);
      const ry = 13 * lidOpen;
      clipLe.setAttribute("ry", Math.max(ry, 0.6));
      clipRe.setAttribute("ry", Math.max(ry, 0.6));
      for (const e of eyes) {
        e.white.setAttribute("ry", Math.max(ry, 0.6));
        const px = e.cx + lx * 7;
        const py = 253 + ly * 4;
        e.iris.setAttribute("cx", px);
        e.iris.setAttribute("cy", py);
        e.pupil.setAttribute("cx", px);
        e.pupil.setAttribute("cy", py);
        e.shine.setAttribute("cx", px + 4);
        e.shine.setAttribute("cy", py - 5);
        e.phoneShine.setAttribute("cx", px - 3);
        e.phoneShine.setAttribute("cy", py + 5);
        e.phoneShine.setAttribute("opacity", ((s.glow ?? 0) * 0.9).toFixed(3));
        const top = 252 - ry;
        e.lid.setAttribute("d", `M${e.cx - 23},253 Q${e.cx},${top - 3} ${e.cx + 23},253`);
        e.lidSkin.setAttribute("d", `M${e.cx - 26},253 Q${e.cx},${top - 3} ${e.cx + 26},253 L${e.cx + 26},230 L${e.cx - 26},230 Z`);
      }
      // Brows: sadness lifts the inner ends; a smile lifts both a little.
      const lift = smile > 0 ? smile * 4 : 0;
      const inner = 212 - sad * 12 - lift;
      const outer = 216 + sad * 4 - lift;
      browL.setAttribute("d", `M226,${outer} Q252,${inner - 8} ${284},${inner}`);
      browR.setAttribute("d", `M316,${inner} Q348,${inner - 8} ${374},${outer}`);

      // Mouth: corners follow smile; open adds a lower lip drop.
      const w = 30 + smile * 6 + open * 2;
      const cy = 344;
      const corner = cy - smile * 9;
      const mid = cy + smile * 8;
      const drop = open * 34 + Math.max(smile, 0) * 8 * open;
      mouth.setAttribute(
        "d",
        `M${300 - w},${corner} Q300,${mid - 4} ${300 + w},${corner} Q300,${mid + drop + 4} ${300 - w},${corner} Z`,
      );
      mouth.setAttribute("opacity", open > 0.04 ? 1 : 0);
      teeth.setAttribute(
        "d",
        `M${300 - w * 0.75},${corner + 2} Q300,${mid - 1} ${300 + w * 0.75},${corner + 2} Q300,${mid + drop * 0.22} ${300 - w * 0.75},${corner + 2} Z`,
      );
      teeth.setAttribute("opacity", open > 0.1 && smile > 0.2 ? 1 : 0);
      mouthLine.setAttribute("d", `M${300 - w},${corner} Q300,${mid + 2} ${300 + w},${corner}`);

      // Arms: forearms rise to hold the phone at the chest (phoneUp = 1).
      const py = mix(980, 600, phoneUp);
      const pxL = 262;
      const pxR = 338;
      const shirtC = s.shirt || "#3F6E7A";
      sleeveL.setAttribute("stroke", shirtC);
      sleeveR.setAttribute("stroke", shirtC);
      sleeveL.setAttribute("d", "M178,520 C160,580 156,640 166,690");
      sleeveR.setAttribute("d", "M422,520 C440,580 444,640 434,690");
      const elbowLy = 720;
      const ry2 = py - armR * 120;
      foreL.setAttribute("d", `M168,${elbowLy} C182,${elbowLy + 40} ${pxL - 40},${py + 70} ${pxL},${py + 34}`);
      foreR.setAttribute("d", `M432,${elbowLy} C418,${elbowLy + 40} ${pxR + 40},${ry2 + 70} ${pxR},${ry2 + 20}`);
      phone.setAttribute("transform", `translate(300 ${py}) rotate(${(s.phoneTilt ?? 0).toFixed(2)})`);
      phone.setAttribute("opacity", phoneUp > 0.02 && (s.phoneVis ?? 1) > 0.5 ? 1 : 0);
      phoneRim.setAttribute("opacity", ((s.glow ?? 0) * 0.55).toFixed(3));
      handL.setAttribute("cx", pxL - 4);
      handL.setAttribute("cy", py + 26);
      handR.setAttribute("cx", pxR + 4);
      handR.setAttribute("cy", ry2 + 14);
      thumbR.setAttribute("d", `M${pxR - 10},${ry2 - 6} C${pxR - 4},${ry2 + 6} ${pxR + 6},${ry2 + 12} ${pxR + 14},${ry2 + 10}`);
    }

    return { apply, id };
  }

  /** A seeded blink pattern: eye opening at time t (seconds). */
  function blink(t, seed) {
    const period = 3.1 + (seed % 5) * 0.37;
    const phase = (t + seed * 0.71) % period;
    if (phase < 0.07) return 1 - phase / 0.07;
    if (phase < 0.16) return (phase - 0.07) / 0.09;
    return 1;
  }

  /** Mouth opening while he speaks over any [t0, t1] in spans. */
  function talk(t, spans) {
    for (const [a, b] of spans) {
      if (t >= a && t <= b) {
        const k = Math.min(1, (t - a) / 0.08, (b - t) / 0.08);
        const v = Math.abs(Math.sin((t - a) * 17.3)) * 0.55 + Math.abs(Math.sin((t - a) * 7.1)) * 0.25;
        return v * k;
      }
    }
    return 0;
  }

  /** Builds a small deterministic pseudo-random sequence from a seed. */
  function rand(seed) {
    let x = seed * 9301 + 49297;
    return () => {
      x = (x * 9301 + 49297) % 233280;
      return x / 233280;
    };
  }

  window.Rig = { mount, blink, talk, rand };
})();

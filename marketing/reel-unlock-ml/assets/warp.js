/* Plays a scene's timeline through a piecewise-linear time map, so the animation lands on the voice. */
(function () {
  const MAP = {"hook": [[0, 0], [3.35, 3.76], [4, 4.9]], "question": [[0, 0], [2.2, 2.78], [3.6, 3.6], [4.0, 4.6], [5, 5.85]], "idea": [[0, 0], [1.25, 1.2], [2.0, 1.4], [2.7, 2.55], [5, 4.1]], "punch": [[0, 0], [0.9, 0.5], [1.4, 1.0], [4.2, 2.65], [4.6, 2.8], [4.7, 2.85], [6.2, 4.5], [7.0, 6.3], [7.5, 6.7], [10, 9.33]], "cta": [[0, 0], [1.55, 2.2], [2.9, 3.5], [4.4, 4.0], [4.45, 4.05], [4.9, 4.9], [5.15, 5.7], [8, 9.72]]};
  function wrap(inner, id) {
    const p = MAP[id], outer = gsap.timeline({ paused: true });
    for (let i = 1; i < p.length; i++) outer.fromTo(inner, { time: p[i - 1][0] }, { time: p[i][0], duration: p[i][1] - p[i - 1][1], ease: "none", immediateRender: false }, p[i - 1][1]);
    inner.time(0);
    return outer;
  }
  window.WARP = { wrap, MAP };
})();

/* Plays a scene's timeline through a piecewise-linear time map, so the same animation lands on new voice beats. */
(function () {
  const MAP = {"hook": [[0.0, 0.0], [1.61, 2.38], [2.9, 3.3]], "build": [[0.0, 0.0], [1.62, 1.49], [2.95, 2.99], [5.0, 4.79], [5.28, 4.92], [6.1, 5.3], [6.48, 5.89], [7.52, 6.45]], "punch": [[0.0, 0.0], [0.82, 0.65], [2.2, 3.02], [3.7, 4.65], [4.34, 5.4], [6.43, 7.41], [7.38, 8.52], [8.47, 9.24], [9.01, 10.4], [10.08, 11.1]], "reveal": [[0.0, 0.0], [0.22, 0.3], [0.8, 0.65], [2.4, 0.84], [3.35, 2.28], [4.05, 3.62], [4.59, 4.14], [6.0, 4.82], [7.25, 6.82], [8.75, 7.32], [9.82, 7.75], [10.3, 8.25], [10.85, 9.62]]};
  function wrap(inner, id) {
    const p = MAP[id], outer = gsap.timeline({ paused: true });
    for (let i = 1; i < p.length; i++) outer.fromTo(inner, { time: p[i - 1][0] }, { time: p[i][0], duration: p[i][1] - p[i - 1][1], ease: "none", immediateRender: false }, p[i - 1][1]);
    inner.time(0);
    return outer;
  }
  window.WARP = { wrap, MAP };
})();

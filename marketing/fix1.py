p="gen.py"; s=open(p,encoding="utf-8").read()
R=[
# root timeline
("""    </div>
  </body>
</html>
\"\"\")
print("built\"""","""    </div>
    <script>
      window.__timelines = window.__timelines || {{}};
      window.__timelines["main"] = gsap.timeline({{ paused: true }});
    </script>
  </body>
</html>
\"\"\")
print("built\""""),
# poster: drawing instead of text
("""<text x="217" y="625" text-anchor="middle" font-family="Nunito Local" font-size="40" font-weight="900" fill="#C0392B">DREAMS</text>""",
 """<path d="M217,590 L229,622 L262,622 L235,642 L245,674 L217,654 L189,674 L199,642 L172,622 L205,622Z" fill="#F4C430"/>"""),
# lids: opacity blink, open by default
("""<ellipse id="{p}-lidL" cx="-42" cy="-8" rx="26" ry="29" fill="{SKIN}"/>""","""<ellipse id="{p}-lidL" cx="-42" cy="-8" rx="26" ry="29" fill="{SKIN}" opacity="0"/>"""),
("""<ellipse id="{p}-lidR" cx="42" cy="-8" rx="26" ry="29" fill="{SKIN}"/>""","""<ellipse id="{p}-lidR" cx="42" cy="-8" rx="26" ry="29" fill="{SKIN}" opacity="0"/>"""),
("""f'      tl.fromTo("#{p}-lids ellipse", {{ scaleY: 0 }}, {{ scaleY: 1, duration: 0.07, yoyo: true, repeat: 1, ease: "sine.inOut", transformOrigin: "50% 0%" }}, {t});'""",
 """f'      tl.to("#{p}-lids ellipse", {{ keyframes: [{{ opacity: 1, duration: 0.02 }}, {{ opacity: 1, duration: 0.1 }}, {{ opacity: 0, duration: 0.02 }}] }}, {t});'"""),
("""      tl.set("#tr-lids ellipse", {{ scaleY: 0, transformOrigin: "50% 0%" }}, 0);\n""",""),
("""      tl.set("#nt-lids ellipse", {{ scaleY: 0, transformOrigin: "50% 0%" }}, 0);
      tl.set("#nt-bubble", {{ opacity: 0 }}, 0);
      tl.set("#nt-bags", {{ opacity: 1 }}, 0);\n""",""),
("""      tl.set("#ch-lids ellipse", {{ scaleY: 0, transformOrigin: "50% 0%" }}, 0);\n""",""),
("""    #nt-bang { position""","""    #nt-bubble { opacity: 0; }
    #nt-bags { opacity: 1; }
    #nt-bang { position"""),
# scene 2 layout: labels inside the top of the phone
("""    #rl-time { position: absolute; left: 330px; top: 590px; width: 420px; text-align: center; font-family: "Nunito Local", sans-serif; }
    #rl-time .lb { font-size: 26px; color: #CFC6E8; letter-spacing: 1px; }
    #rl-time .v { display: inline-block; margin-top: 4px; padding: 6px 26px; border-radius: 30px; background: #2B2745; color: #FFFFFF; font-size: 50px; }
    #rl-app { position: absolute; left: 330px; top: 1380px; width: 420px; height: 70px; }
    .rl-tab { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; gap: 14px; font-family: "Nunito Local", sans-serif; font-size: 38px; color: #FFFFFF; }
    .rl-ico { width: 52px; height: 52px; border-radius: 14px; display: flex; align-items: center; justify-content: center; }""",
"""    #rl-time { position: absolute; left: 330px; top: 572px; width: 420px; text-align: center; font-family: "Nunito Local", sans-serif; }
    #rl-time .lb { font-size: 28px; color: #CFC6E8; letter-spacing: 1px; }
    #rl-time .v { display: inline-block; margin-top: 2px; padding: 4px 24px; border-radius: 30px; background: #2B2745; color: #FFFFFF; font-size: 44px; }
    #rl-app { position: absolute; left: 330px; top: 676px; width: 420px; height: 58px; }
    .rl-tab { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; gap: 12px; font-family: "Nunito Local", sans-serif; font-size: 34px; color: #FFFFFF; }
    .rl-ico { width: 46px; height: 46px; border-radius: 12px; display: flex; align-items: center; justify-content: center; font-size: 26px; }"""),
("""<clipPath id="rl-clip"><rect x="310" y="700" width="460" height="660" rx="20"/></clipPath>""","""<clipPath id="rl-clip"><rect x="310" y="744" width="460" height="716" rx="20"/></clipPath>"""),
("""<g id="rl-feed" transform="translate(310 700)">""","""<g id="rl-feed" transform="translate(310 744)">"""),
("""<rect x="310" y="700" width="460" height="660" fill="#1D3557"/>""","""<rect x="310" y="744" width="460" height="716" fill="#1D3557"/>"""),
# scene 4 tweaks
("""      tl.to("#in-logo", {{ scale: 1.06, duration: 0.6, yoyo: true, repeat: 1, ease: "sine.inOut" }}, 1.0);
      tl.to("#in-logo", {{ y: -260, scale: 0.4, opacity: 0, duration: 0.5, ease: "power3.in" }}, 2.1);
      tl.to("#in-rays", {{ opacity: 0.35, duration: 0.6 }}, 2.2);
      tl.fromTo("#in-phone", {{ y: 900, rotation: 8 }}, {{ y: 0, rotation: 0, duration: 0.7, ease: "back.out(1.2)" }}, 2.2);""",
"""      tl.to("#in-logo", {{ scale: 1.06, duration: 0.55, yoyo: true, repeat: 1, ease: "sine.inOut" }}, 1.0);
      tl.to("#in-logo", {{ y: -260, scale: 0.4, opacity: 0, duration: 0.5, ease: "power3.in" }}, 2.15);
      tl.to("#in-rays", {{ opacity: 0.35, duration: 0.6 }}, 2.55);
      tl.to("#in-phone", {{ y: 0, rotation: 0, duration: 0.7, ease: "back.out(1.2)" }}, 2.2);"""),
("""      tl.fromTo("#in-phone", {{ scale: 0.97 }}, {{ scale: 1, duration: 0.3, ease: "back.out(3)" }}, {t});''' for n, t in shots[1:])}""",
 """      tl.to("#in-phone", {{ keyframes: [{{ scale: 0.97, duration: 0.05 }}, {{ scale: 1, duration: 0.3, ease: "back.out(3)" }}] }}, {t});''' for n, t in shots[1:])}"""),
("""    #in-phone { position: absolute; left: 290px; top: 560px;""","""    #in-phone { position: absolute; left: 290px; top: 560px; transform: translateY(900px) rotate(8deg);"""),
("""      tl.to("#in-app_11", {{ y: -40, duration: 3.6, ease: "sine.inOut" }}, 5.8);""","""      tl.to("#in-app_11", {{ y: -40, duration: 3.4, ease: "sine.inOut" }}, 6.0);"""),
("""duration: 0.9, yoyo: true, repeat: 3, ease: "sine.inOut" }}, {10.0 + i * 0.32});""","""duration: 0.9, yoyo: true, repeat: 2, ease: "sine.inOut" }}, {10.0 + i * 0.32});"""),
("""pills = [("English", 170, 640, "#2F80FF"), ("German", 700, 700, "#FFCE00"), ("PSC", 190, 1020, "#FF526D"), ("UPSC", 720, 1060, "#06D6A0"), ("JEE", 400, 1180, "#9B5DE5")]""",
 """pills = [("English", 170, 640, "#2F80FF", "#FFFFFF"), ("German", 680, 700, "#FFCE00", "#2B1C00"), ("PSC", 190, 960, "#E0365A", "#FFFFFF"), ("UPSC", 690, 1000, "#06D6A0", "#05342A"), ("JEE", 420, 1110, "#7B3FD6", "#FFFFFF")]"""),
("""{''.join(f'<div class="in-pill" id="in-p{i}" style="left:{x}px;top:{y}px;background:{c}">{t}</div>' for i, (t, x, y, c) in enumerate(pills))}""",
 """{''.join(f'<div class="in-pill" id="in-p{i}" style="left:{x}px;top:{y}px;background:{c};color:{fg}">{t}</div>' for i, (t, x, y, c, fg) in enumerate(pills))}"""),
# captions lower into the safe area
(""".cap {{ position: absolute; left: 150px; right: 192px; top: 250px;""",""".cap {{ position: absolute; left: 150px; right: 192px; top: 300px;"""),
]
for a,b in R:
    if s.count(a)!=1: print("COUNT",s.count(a),a[:80]); continue
    s=s.replace(a,b)
open(p,"w",encoding="utf-8").write(s)

# Builds the BiLingo "Scrolling Trap" cartoon reel: index.html and one
# HyperFrames sub-composition per scene. Re-run after editing:
#   python -X utf8 gen.py
import json, os, subprocess

ROOT = os.path.dirname(os.path.abspath(__file__))
COMP = os.path.join(ROOT, "compositions")
os.makedirs(COMP, exist_ok=True)
W = json.load(open(os.path.join(ROOT, "assets", "voice", "words_raw.json"), encoding="utf-8"))

SKIN, SKIN_D, EAR = "#C68863", "#9E6444", "#B97A55"
HAIR, INK = "#231B1B", "#1B1414"
SHIRT, SHIRT_D = "#F2A93B", "#D68A1F"

FONTS = """
    @font-face { font-family: "Baloo ML"; src: url("assets/fonts/BalooChettan2.ttf"); font-weight: 400 800; }
    @font-face { font-family: "Nunito Local"; src: url("assets/fonts/Nunito-Black.ttf"); font-weight: 400 900; }
    @font-face { font-family: "Nunito XB"; src: url("assets/fonts/Nunito-ExtraBold.ttf"); font-weight: 400 800; }
"""


def head(p, neat=False, glow=False):
    """The man's face, front on, centred on 0,0 (about 230 x 290)."""
    hair = (
        # Messy, slept-on hair.
        f'<path d="M-112,-6 C-126,-104 -52,-160 8,-156 C84,-156 130,-98 112,-6 C104,-52 84,-74 56,-78 '
        f'C40,-98 12,-104 -14,-86 C-44,-100 -84,-70 -112,-6Z" fill="{HAIR}"/>'
        f'<path d="M-30,-150 L-44,-190 L-6,-156 Z M10,-156 L26,-198 L36,-150 Z M54,-142 L92,-170 L76,-126 Z '
        f'M-74,-128 L-110,-150 L-92,-110 Z" fill="{HAIR}"/>'
        if not neat
        else
        # Combed, morning hair.
        f'<path d="M-112,-4 C-124,-108 -46,-158 10,-154 C88,-152 130,-96 112,-4 C102,-60 70,-92 20,-88 '
        f'C-20,-110 -70,-80 -112,-4Z" fill="{HAIR}"/>'
        f'<path d="M-40,-140 C0,-170 70,-160 96,-110 C60,-140 10,-146 -40,-140Z" fill="#3A2C2C"/>'
    )
    bags_op = "0"
    face_glow = (
        f'<ellipse id="{p}-glow" cx="0" cy="-10" rx="104" ry="122" fill="#7FB4FF" opacity="0.12"/>'
        if glow
        else ""
    )
    return f"""
    <g id="{p}-head">
      <rect x="-34" y="96" width="68" height="70" rx="20" fill="{SKIN_D}"/>
      <circle cx="-104" cy="10" r="24" fill="{EAR}"/><circle cx="104" cy="10" r="24" fill="{EAR}"/>
      <ellipse cx="0" cy="0" rx="104" ry="122" fill="{SKIN}"/>
      {hair}
      <g id="{p}-brows">
        <path id="{p}-browL" d="M-66,-50 Q-44,-62 -20,-52" stroke="{HAIR}" stroke-width="10" fill="none" stroke-linecap="round"/>
        <path id="{p}-browR" d="M20,-52 Q44,-62 66,-50" stroke="{HAIR}" stroke-width="10" fill="none" stroke-linecap="round"/>
      </g>
      <g id="{p}-eyes">
        <ellipse cx="-42" cy="-8" rx="24" ry="27" fill="#FFFFFF"/>
        <ellipse cx="42" cy="-8" rx="24" ry="27" fill="#FFFFFF"/>
        <g id="{p}-pupils">
          <circle cx="-40" cy="-6" r="12" fill="{INK}"/><circle cx="44" cy="-6" r="12" fill="{INK}"/>
          <circle cx="-36" cy="-11" r="4" fill="#FFFFFF"/><circle cx="48" cy="-11" r="4" fill="#FFFFFF"/>
        </g>
        <g id="{p}-lids">
          <ellipse id="{p}-lidL" cx="-42" cy="-8" rx="26" ry="29" fill="{SKIN}" opacity="0"/>
          <ellipse id="{p}-lidR" cx="42" cy="-8" rx="26" ry="29" fill="{SKIN}" opacity="0"/>
        </g>
      </g>
      <g id="{p}-bags" opacity="{bags_op}">
        <path d="M-64,20 Q-42,34 -20,20" stroke="#7E4B5E" stroke-width="6" fill="none" stroke-linecap="round"/>
        <path d="M20,20 Q42,34 64,20" stroke="#7E4B5E" stroke-width="6" fill="none" stroke-linecap="round"/>
      </g>
      <path d="M2,8 Q12,36 -6,42" stroke="{SKIN_D}" stroke-width="7" fill="none" stroke-linecap="round"/>
      <g id="{p}-blush" opacity="0"><ellipse cx="-66" cy="40" rx="18" ry="10" fill="#E8776F"/><ellipse cx="66" cy="40" rx="18" ry="10" fill="#E8776F"/></g>
      <path id="{p}-mFlat" d="M-26,74 Q0,70 26,74" stroke="#6B2C2C" stroke-width="8" fill="none" stroke-linecap="round"/>
      <path id="{p}-mSmile" d="M-38,62 Q0,104 38,62 Z" fill="#7A2E2E" stroke="#6B2C2C" stroke-width="6" stroke-linejoin="round" opacity="0"/>
      <ellipse id="{p}-mO" cx="0" cy="74" rx="15" ry="19" fill="#5A1F1F" opacity="0"/>
      {face_glow}
    </g>"""


def bedroom(p):
    """The night bedroom: navy walls, window, dream poster, clock, bed, mess."""
    stars = "".join(
        f'<circle class="{p}-star" cx="{x}" cy="{y}" r="{r}" fill="#FFF6D8"/>'
        for x, y, r in [(660, 570, 4), (760, 640, 3), (890, 590, 5), (700, 760, 3), (900, 720, 4), (820, 560, 3)]
    )
    mess = f"""
      <g id="{p}-mess">
        <path d="M120,1560 C140,1500 230,1490 270,1530 C300,1500 360,1520 350,1570 C330,1600 150,1610 120,1560Z" fill="#5C4C9A"/>
        <path d="M200,1530 L260,1520 L250,1556Z" fill="#43367A"/>
        <rect x="430" y="1540" width="190" height="40" rx="6" fill="#C98B4B"/>
        <path d="M450,1540 L520,1505 L590,1540Z" fill="#E7B46A"/><circle cx="505" cy="1528" r="7" fill="#C0392B"/><circle cx="540" cy="1530" r="6" fill="#C0392B"/>
        <rect x="700" y="1500" width="38" height="70" rx="8" fill="#D64545"/><rect x="700" y="1508" width="38" height="10" fill="#F2F2F2" opacity=".6"/>
        <rect x="752" y="1540" width="70" height="34" rx="8" fill="#D64545" transform="rotate(-80 787 1557)"/>
        <path d="M860,1530 L960,1515 L975,1575 L870,1585Z" fill="#E8C547"/><path d="M880,1540 L950,1532" stroke="#B8962B" stroke-width="6"/>
        <path d="M600,1640 C620,1620 690,1625 700,1650 C680,1670 610,1668 600,1640Z" fill="#EFEFEF"/>
        <path d="M300,1680 C330,1660 380,1660 400,1690" stroke="#5DADE2" stroke-width="18" fill="none" stroke-linecap="round"/>
      </g>"""
    return f"""
    <svg class="scene-svg" viewBox="0 0 1080 1920" width="1080" height="1920">
      <defs>
        <linearGradient id="{p}-wall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1A2140"/><stop offset="1" stop-color="#262B52"/></linearGradient>
        <linearGradient id="{p}-sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0B1030"/><stop offset="1" stop-color="#27346B"/></linearGradient>
        <radialGradient id="{p}-cone" cx="0.5" cy="0" r="1"><stop offset="0" stop-color="#9CC8FF" stop-opacity=".55"/><stop offset="1" stop-color="#9CC8FF" stop-opacity="0"/></radialGradient>
      </defs>
      <rect width="1080" height="1920" fill="url(#{p}-wall)"/>
      <g opacity=".07">{''.join(f'<rect x="{x}" y="0" width="22" height="1460" fill="#FFFFFF"/>' for x in range(30, 1080, 90))}</g>
      <!-- window -->
      <g id="{p}-window">
        <rect x="596" y="516" width="372" height="432" rx="18" fill="#3B2F52"/>
        <rect x="618" y="538" width="328" height="388" rx="10" fill="url(#{p}-sky)"/>
        <circle id="{p}-moon" cx="860" cy="640" r="46" fill="#FFF2C4"/><circle cx="878" cy="628" r="40" fill="#121A3E" opacity=".9" id="{p}-moonbite"/>
        {stars}
        <rect x="778" y="538" width="10" height="388" fill="#3B2F52"/><rect x="618" y="726" width="328" height="10" fill="#3B2F52"/>
        <path d="M580,500 L640,500 C630,640 660,800 610,980 L580,980Z" fill="#6D3C6E"/>
        <path d="M984,500 L924,500 C934,640 904,800 954,980 L984,980Z" fill="#6D3C6E"/>
      </g>
      <!-- dream poster -->
      <g id="{p}-poster">
        <rect x="92" y="560" width="250" height="320" rx="10" fill="#F5E6C8" transform="rotate(-4 217 720)"/>
        <g transform="rotate(-4 217 720)">
          <path d="M217,590 L229,622 L262,622 L235,642 L245,674 L217,654 L189,674 L199,642 L172,622 L205,622Z" fill="#F4C430"/>
          <path d="M140,720 L230,690 L300,700 L230,712 L190,760 L176,754 L196,716 L150,730Z" fill="#2E86C1"/>
          <path d="M150,812 L217,786 L284,812 L217,838Z" fill="#1B1414"/><rect x="208" y="812" width="18" height="30" fill="#1B1414"/>
        </g>
      </g>
      <!-- clock -->
      <g id="{p}-clock">
        <circle cx="470" cy="640" r="78" fill="#F4EFE6" stroke="#3B2F52" stroke-width="12"/>
        {''.join(f'<rect x="467" y="572" width="6" height="16" fill="#3B2F52" transform="rotate({a} 470 640)"/>' for a in range(0, 360, 30))}
        <rect id="{p}-hour" x="465" y="600" width="10" height="46" rx="5" fill="#1B1414"/>
        <rect id="{p}-min" x="467" y="580" width="6" height="66" rx="3" fill="#C0392B"/>
        <circle cx="470" cy="640" r="9" fill="#1B1414"/>
      </g>
      <!-- floor -->
      <rect x="0" y="1440" width="1080" height="480" fill="#2C2440"/>
      <ellipse cx="540" cy="1640" rx="470" ry="120" fill="#3D3260"/>
      {mess}
      <!-- bed -->
      <rect x="56" y="980" width="58" height="440" rx="16" fill="#6B4433"/>
      <rect x="96" y="1300" width="910" height="110" rx="14" fill="#6B4433"/>
      <rect x="120" y="1400" width="30" height="70" fill="#4E3125"/><rect x="960" y="1400" width="30" height="70" fill="#4E3125"/>
      <rect x="96" y="1210" width="920" height="108" rx="28" fill="#E3DDF5"/>
      <ellipse cx="236" cy="1178" rx="150" ry="62" fill="#F7F3FF"/>
      <!-- the man, lying -->
      <g id="{p}-man">
        <path d="M300,1150 C380,1110 520,1120 600,1150 C680,1100 780,1110 860,1160 C930,1150 990,1180 1000,1230 L1000,1290 L300,1290Z" fill="#3E7CC0"/>
        <g opacity=".25">{''.join(f'<path d="M{x},1160 L{x-40},1290" stroke="#FFFFFF" stroke-width="10"/>' for x in range(380, 1000, 80))}</g>
        <path d="M300,1150 C330,1132 380,1128 420,1136 L420,1210 L300,1210Z" fill="{SHIRT}"/>
        <!-- arms up to the phone -->
        <path d="M330,1150 C340,1060 360,990 400,930" stroke="{SHIRT}" stroke-width="58" fill="none" stroke-linecap="round"/>
        <path d="M392,950 C400,910 420,880 440,860" stroke="{SKIN}" stroke-width="44" fill="none" stroke-linecap="round"/>
        <path d="M420,1160 C470,1080 500,1000 520,930" stroke="{SKIN}" stroke-width="44" fill="none" stroke-linecap="round"/>
        <g id="{p}-phone">
          <rect x="400" y="720" width="150" height="250" rx="24" fill="#16131C" transform="rotate(-12 475 845)"/>
          <rect x="418" y="740" width="114" height="210" rx="14" fill="#2B2740" transform="rotate(-12 475 845)"/>
          <circle cx="452" cy="768" r="9" fill="#444" transform="rotate(-12 475 845)"/>
          <circle cx="440" cy="868" r="26" fill="{SKIN}"/><circle cx="522" cy="900" r="26" fill="{SKIN}"/>
          <ellipse id="{p}-thumb" cx="508" cy="852" rx="14" ry="22" fill="{SKIN_D}"/>
        </g>
        <polygon id="{p}-cone" points="420,960 520,960 330,1150 160,1110" fill="url(#{p}-cone)"/>
        <g transform="translate(232 1080) rotate(-8)">{head(p, glow=True)}</g>
      </g>
      <!-- dream thought bubble -->
      <g id="{p}-bubble" transform="translate(95 20)">
        <circle cx="250" cy="930" r="14" fill="#FFFFFF"/><circle cx="290" cy="880" r="22" fill="#FFFFFF"/>
        <path d="M400,700 C380,620 460,560 540,590 C580,520 700,520 740,580 C820,560 900,620 870,700 C920,760 860,850 780,830 C740,890 600,900 560,840 C480,880 380,820 400,700Z" fill="#FFFFFF"/>
        <g id="{p}-d1"><path d="M470,720 L530,698 L590,720 L530,742Z" fill="#1B1414"/><rect x="522" y="720" width="16" height="30" fill="#1B1414"/><path d="M582,722 L582,760" stroke="#F2A93B" stroke-width="5"/></g>
        <g id="{p}-d2"><path d="M620,700 L720,668 L790,676 L720,690 L680,740 L664,734 L686,694 L632,712Z" fill="#2E86C1"/></g>
        <g id="{p}-d3"><path d="M660,760 L720,760 L716,790 C714,812 666,812 664,790Z" fill="#F4C430"/><rect x="682" y="808" width="16" height="16" fill="#F4C430"/><rect x="668" y="822" width="44" height="10" rx="4" fill="#C49A1A"/></g>
        <g id="{p}-d4"><path d="M500,770 C520,740 560,740 580,770 L560,820 L520,820Z" fill="#E74C3C"/><circle cx="540" cy="776" r="10" fill="#FFFFFF"/></g>
      </g>
    </svg>"""


def scene(cid, dur, css, body, js):
    path = os.path.join(COMP, f"{cid}.html")
    with open(path, "w", encoding="utf-8") as f:
        f.write(f"""<template>
  <style>{FONTS}
    #root {{ position: absolute; inset: 0; overflow: hidden; font-family: "Baloo ML", sans-serif; }}
    .scene-svg {{ position: absolute; left: 0; top: 0; }}
    .full {{ position: absolute; inset: 0; }}
{css}
  </style>
  <div id="root" data-composition-id="{cid}" data-width="1080" data-height="1920">
    <div id="{cid}-main" class="clip full" data-start="0" data-duration="{dur}" data-track-index="0">
{body}
    </div>
  </div>
  <script>
    (function () {{
      const tl = gsap.timeline({{ paused: true }});
{js}
      tl.set({{}}, {{}}, {dur});
      window.__timelines["{cid}"] = tl;
    }})();
  </script>
</template>
""")


def blinks(p, times):
    return "\n".join(
        f'      tl.to("#{p}-lids ellipse", {{ keyframes: [{{ opacity: 1, duration: 0.02 }}, {{ opacity: 1, duration: 0.1 }}, {{ opacity: 0, duration: 0.02 }}] }}, {t});'
        for t in times
    )


# ---------------------------------------------------------------- scene 1
S1 = 11.4
scene(
    "trap",
    S1,
    "",
    f'      <div id="tr-cam" class="full">{bedroom("tr")}</div>',
    f"""
      tl.fromTo("#tr-cam", {{ scale: 1.12 }}, {{ scale: 1.0, duration: 11.2, ease: "sine.inOut", transformOrigin: "30% 60%" }}, 0);
      tl.to(".tr-star", {{ opacity: 0.3, duration: 0.6, stagger: {{ each: 0.2, yoyo: true, repeat: 5 }}, ease: "sine.inOut" }}, 0);
      // thumb flicks up the feed, every half second
      tl.to("#tr-thumb", {{ y: -26, duration: 0.18, ease: "power2.in", yoyo: true, repeat: 15, repeatDelay: 0.3 }}, 0.2);
      tl.to("#tr-glow", {{ opacity: 0.22, duration: 0.25, yoyo: true, repeat: 21, ease: "sine.inOut" }}, 0.2);
      // dreams pop into a thought bubble
      tl.fromTo("#tr-bubble", {{ scale: 0, opacity: 0, transformOrigin: "30% 90%" }}, {{ scale: 1, opacity: 1, duration: 0.6, ease: "back.out(1.7)" }}, 0.5);
      tl.from(["#tr-d1", "#tr-d2", "#tr-d3", "#tr-d4"], {{ scale: 0, transformOrigin: "50% 50%", duration: 0.4, ease: "back.out(2.4)", stagger: 0.55 }}, 1.1);
      tl.to(["#tr-d1", "#tr-d2", "#tr-d3", "#tr-d4"], {{ y: -8, duration: 0.9, ease: "sine.inOut", yoyo: true, repeat: 3 }}, 2.4);
      tl.to("#tr-pupils", {{ x: 10, y: -8, duration: 0.4, ease: "sine.inOut" }}, 1.4);
      tl.to("#tr-mSmile", {{ opacity: 1, duration: 0.2 }}, 1.6);
      tl.to("#tr-mFlat", {{ opacity: 0, duration: 0.2 }}, 1.6);
      // ...but the phone wins: the dreams fade, the clock races
      tl.to("#tr-bubble", {{ scale: 0.2, opacity: 0, duration: 0.5, ease: "back.in(1.6)", transformOrigin: "30% 90%" }}, 6.1);
      tl.to("#tr-pupils", {{ x: 18, y: -18, duration: 0.3 }}, 6.2);
      tl.to("#tr-mSmile", {{ opacity: 0, duration: 0.2 }}, 6.2);
      tl.to("#tr-mFlat", {{ opacity: 1, duration: 0.2 }}, 6.2);
      tl.to("#tr-bags", {{ opacity: 1, duration: 1.5 }}, 6.4);
      tl.to("#tr-min", {{ rotation: 2160, duration: 4.6, ease: "power1.in", svgOrigin: "470 640" }}, 6.4);
      tl.to("#tr-hour", {{ rotation: 180, duration: 4.6, ease: "power1.in", svgOrigin: "470 640" }}, 6.4);
      tl.to("#tr-moon", {{ x: -150, y: 120, duration: 4.6, ease: "none" }}, 6.4);
      tl.to("#tr-moonbite", {{ x: -150, y: 120, duration: 4.6, ease: "none" }}, 6.4);
{blinks("tr", [0.9, 3.3, 7.1, 9.8])}
""",
)

# ---------------------------------------------------------------- scene 2
S2 = 7.0
cards = []
art = [
    ("#FF6F91", '<circle cx="230" cy="110" r="34" fill="#FFE0B2"/><path d="M230,144 L230,220 M230,170 L180,140 M230,170 L285,200 M230,220 L190,270 M230,220 L270,265" stroke="#1B1414" stroke-width="12" stroke-linecap="round"/>'),
    ("#6EC6FF", '<ellipse cx="230" cy="190" rx="90" ry="70" fill="#F5A623"/><circle cx="230" cy="110" r="56" fill="#F5A623"/><path d="M186,72 L196,30 L220,64Z M274,72 L264,30 L240,64Z" fill="#F5A623"/><circle cx="210" cy="106" r="8" fill="#1B1414"/><circle cx="250" cy="106" r="8" fill="#1B1414"/>'),
    ("#FFD166", '<ellipse cx="230" cy="200" rx="130" ry="48" fill="#FFFFFF"/><ellipse cx="230" cy="180" rx="110" ry="40" fill="#E76F51"/><circle cx="200" cy="170" r="14" fill="#2A9D8F"/><circle cx="250" cy="182" r="12" fill="#2A9D8F"/>'),
    ("#9B5DE5", '<circle cx="230" cy="160" r="90" fill="#FFD23F"/><path d="M180,140 Q195,120 210,140 M250,140 Q265,120 280,140" stroke="#1B1414" stroke-width="10" fill="none" stroke-linecap="round"/><path d="M175,180 Q230,250 285,180Z" fill="#7A2E2E"/>'),
    ("#06D6A0", '<rect x="120" y="150" width="220" height="80" rx="30" fill="#E63946"/><rect x="160" y="110" width="130" height="60" rx="20" fill="#E63946"/><circle cx="170" cy="232" r="26" fill="#1B1414"/><circle cx="292" cy="232" r="26" fill="#1B1414"/>'),
]
for i in range(10):
    bg, a = art[i % len(art)]
    cards.append(
        f'<g transform="translate(0 {i * 330})"><rect x="10" y="0" width="440" height="310" rx="26" fill="{bg}"/>'
        f'<g transform="translate(0 10)">{a}</g>'
        f'<circle cx="400" cy="60" r="14" fill="#FFFFFF" opacity=".8"/><circle cx="400" cy="110" r="14" fill="#FFFFFF" opacity=".8"/></g>'
    )
scene(
    "reality",
    S2,
    """
    #rl-time { position: absolute; left: 330px; top: 572px; width: 420px; text-align: center; font-family: "Nunito Local", sans-serif; }
    #rl-time .lb { font-size: 28px; color: #CFC6E8; letter-spacing: 1px; }
    #rl-time .v { display: inline-block; margin-top: 2px; padding: 4px 24px; border-radius: 30px; background: #2B2745; color: #FFFFFF; font-size: 44px; }
    #rl-app { position: absolute; left: 330px; top: 676px; width: 420px; height: 58px; }
    .rl-tab { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; gap: 12px; font-family: "Nunito Local", sans-serif; font-size: 34px; color: #FFFFFF; }
    .rl-ico { width: 46px; height: 46px; border-radius: 12px; display: flex; align-items: center; justify-content: center; font-size: 26px; }
""",
    f"""
      <svg class="scene-svg" viewBox="0 0 1080 1920" width="1080" height="1920">
        <defs><radialGradient id="rl-bg" cx=".5" cy=".45" r=".8"><stop offset="0" stop-color="#2D2A5A"/><stop offset="1" stop-color="#0E0C22"/></radialGradient>
        <clipPath id="rl-clip"><rect x="310" y="744" width="460" height="716" rx="20"/></clipPath></defs>
        <rect width="1080" height="1920" fill="url(#rl-bg)"/>
        <g opacity=".5">{''.join(f'<circle class="rl-bok" cx="{x}" cy="{y}" r="{r}" fill="{c}" opacity=".35"/>' for x, y, r, c in [(120,500,60,'#7FB4FF'),(960,760,80,'#FF8FB1'),(160,1300,90,'#FFD166'),(940,1500,70,'#7FB4FF'),(100,1700,50,'#FF8FB1'),(980,420,40,'#FFD166')])}</g>
        <!-- small clock and window that race through the hours -->
        <g id="rl-clock" transform="translate(150 1640)"><circle r="70" fill="#F4EFE6" stroke="#3B2F52" stroke-width="10"/><rect id="rl-min" x="-3" y="-58" width="6" height="60" rx="3" fill="#C0392B"/><rect id="rl-hr" x="-5" y="-38" width="10" height="40" rx="5" fill="#1B1414"/></g>
        <g transform="translate(930 1640)"><rect x="-90" y="-90" width="180" height="180" rx="16" fill="#3B2F52"/><rect id="rl-sky" x="-76" y="-76" width="152" height="152" rx="8" fill="#101640"/><circle id="rl-sun" cx="0" cy="60" r="30" fill="#FFD166" opacity="0"/><circle id="rl-moon" cx="-20" cy="-30" r="26" fill="#FFF2C4"/></g>
        <!-- the phone, held close -->
        <rect x="290" y="540" width="500" height="960" rx="64" fill="#16131C"/>
        <rect x="310" y="560" width="460" height="920" rx="46" fill="#0F0D18"/>
        <g clip-path="url(#rl-clip)"><g id="rl-feed" transform="translate(310 744)">{''.join(cards)}</g>
          <g id="rl-game" opacity="0">
            <rect x="310" y="744" width="460" height="716" fill="#1D3557"/>
            {''.join(f'<rect class="rl-blk" x="{330 + (i % 5) * 86}" y="{740 + (i // 5) * 60}" width="78" height="50" rx="8" fill="{c}"/>' for i, c in enumerate(['#E63946','#F4A261','#2A9D8F','#E9C46A','#A8DADC']*3))}
            <rect id="rl-paddle" x="480" y="1290" width="130" height="22" rx="11" fill="#FFFFFF"/>
            <circle id="rl-ball" cx="545" cy="1200" r="16" fill="#FFD166"/>
          </g>
        </g>
        <!-- hands -->
        <path d="M250,1380 C230,1280 260,1200 320,1180 L340,1420 C320,1470 270,1460 250,1380Z" fill="{SKIN}"/>
        <path d="M830,1400 C860,1300 840,1220 780,1200 L760,1440 C790,1480 820,1460 830,1400Z" fill="{SKIN}"/>
        <g id="rl-thumb"><path d="M790,1230 C730,1200 680,1180 660,1150 C650,1130 670,1110 690,1120 C730,1140 770,1170 800,1190Z" fill="{SKIN}"/><ellipse cx="672" cy="1132" rx="14" ry="12" fill="#E2A989"/></g>
      </svg>
      <div id="rl-time"><div class="lb">SCREEN TIME TODAY</div><div class="v" id="rl-v">1h 12m</div></div>
      <div id="rl-app">
        <div class="rl-tab" id="rl-t1"><span class="rl-ico" style="background:linear-gradient(135deg,#FF5F6D,#A855F7)">▶</span>Reels</div>
        <div class="rl-tab" id="rl-t2" style="opacity:0"><span class="rl-ico" style="background:#E53935">▶</span>Videos</div>
        <div class="rl-tab" id="rl-t3" style="opacity:0"><span class="rl-ico" style="background:#2A9D8F">✚</span>Games</div>
      </div>
""",
    f"""
      tl.fromTo("#reality-main", {{ scale: 1.15, opacity: 0 }}, {{ scale: 1, opacity: 1, duration: 0.5, ease: "power3.out" }}, 0);
      // flick, flick, flick: each reel slides up
      for (let i = 0; i < 7; i++) {{
        const t = 0.3 + i * 0.62;
        tl.to("#rl-thumb", {{ y: -60, x: 10, duration: 0.16, ease: "power2.in" }}, t);
        tl.to("#rl-thumb", {{ y: 0, x: 0, duration: 0.2, ease: "power2.out" }}, t + 0.16);
        tl.to("#rl-feed", {{ y: `-=330`, duration: 0.34, ease: "power3.out" }}, t + 0.08);
      }}
      tl.to(".rl-bok", {{ y: -30, duration: 3.5, ease: "sine.inOut", yoyo: true, repeat: 1, stagger: 0.2 }}, 0);
      // app switches: reels -> videos -> games
      tl.to("#rl-t1", {{ opacity: 0, y: -20, duration: 0.2 }}, 2.2);
      tl.fromTo("#rl-t2", {{ opacity: 0, y: 20 }}, {{ opacity: 1, y: 0, duration: 0.25 }}, 2.25);
      tl.to("#rl-feed", {{ filter: "hue-rotate(140deg)", duration: 0.3 }}, 2.2);
      tl.to("#rl-t2", {{ opacity: 0, y: -20, duration: 0.2 }}, 4.3);
      tl.fromTo("#rl-t3", {{ opacity: 0, y: 20 }}, {{ opacity: 1, y: 0, duration: 0.25 }}, 4.35);
      tl.to("#rl-game", {{ opacity: 1, duration: 0.25 }}, 4.3);
      tl.to("#rl-ball", {{ keyframes: [{{ x: 140, y: -300, duration: 0.5 }}, {{ x: -60, y: -420, duration: 0.45 }}, {{ x: -170, y: -120, duration: 0.45 }}, {{ x: -40, y: 70, duration: 0.4 }}, {{ x: 60, y: -200, duration: 0.5 }}], ease: "none" }}, 4.4);
      tl.to("#rl-paddle", {{ keyframes: [{{ x: -90, duration: 0.8 }}, {{ x: -150, duration: 0.6 }}, {{ x: 20, duration: 0.8 }}], ease: "sine.inOut" }}, 4.4);
      tl.to(".rl-blk", {{ opacity: 0, scale: 0.4, transformOrigin: "50% 50%", duration: 0.2, stagger: {{ each: 0.12, from: "random" }} }}, 4.9);
      // screen time climbs, and turns red
      [["2h 40m", 1.6], ["4h 05m", 3.2], ["5h 47m", 4.8], ["6h 32m", 6.0]].forEach(([v, t]) => {{
        tl.set("#rl-v", {{ textContent: v }}, t);
        tl.fromTo("#rl-v", {{ scale: 1.25 }}, {{ scale: 1, duration: 0.3, ease: "back.out(2)" }}, t);
      }});
      tl.to("#rl-v", {{ backgroundColor: "#C0392B", duration: 0.4 }}, 4.8);
      tl.to("#rl-min", {{ rotation: 2160, duration: 6.6, ease: "none", svgOrigin: "0 0" }}, 0.2);
      tl.to("#rl-hr", {{ rotation: 180, duration: 6.6, ease: "none", svgOrigin: "0 0" }}, 0.2);
      tl.to("#rl-sky", {{ keyframes: [{{ fill: "#4FA3E0", duration: 2.2 }}, {{ fill: "#F28C5B", duration: 2.0 }}, {{ fill: "#101640", duration: 2.0 }}], ease: "sine.inOut" }}, 0.4);
      tl.to("#rl-moon", {{ keyframes: [{{ opacity: 0, duration: 0.6 }}, {{ opacity: 0, duration: 4.4 }}, {{ opacity: 1, duration: 0.8 }}] }}, 0.4);
      tl.to("#rl-sun", {{ keyframes: [{{ opacity: 1, cy: -20, duration: 2.2 }}, {{ cy: 70, duration: 2.4 }}, {{ opacity: 0, duration: 0.4 }}], ease: "sine.inOut" }}, 0.6);
""",
)

# ---------------------------------------------------------------- scene 3
S3 = 7.6
scene(
    "notif",
    S3,
    """
    #nt-card { position: absolute; left: 150px; width: 738px; top: 380px; padding: 30px 34px 34px; border-radius: 40px; background: #FFFFFF; box-shadow: 0 30px 80px rgba(0,0,0,.5); font-family: "Nunito Local", sans-serif; color: #1B1414; }
    #nt-card .hd { display: flex; align-items: center; gap: 14px; font-size: 28px; color: #6B6478; }
    #nt-card .hd img { width: 54px; height: 54px; border-radius: 14px; }
    #nt-card .hd .now { margin-left: auto; }
    #nt-card .msg { margin-top: 18px; font-family: "Nunito XB", sans-serif; font-size: 38px; line-height: 1.25; color: #3D2A40; }
    #nt-card .word { margin-top: 22px; font-size: 76px; letter-spacing: 2px; color: #9A1C45; line-height: 1; }
    #nt-card .mean { margin-top: 10px; font-family: "Nunito XB", sans-serif; font-size: 36px; color: #2E2A38; }
    #nt-bubble { opacity: 0; }
    #nt-bags { opacity: 1; }
    #nt-bang { position: absolute; left: 330px; top: 900px; font-family: "Nunito Local", sans-serif; font-size: 150px; color: #FFD166; }
""",
    f"""
      <div id="nt-cam" class="full">{bedroom("nt")}</div>
      <div id="nt-bang">!</div>
      <div id="nt-card">
        <div class="hd"><img src="assets/img/icon.png" alt="" />BiLingo<span class="now">now</span></div>
        <div class="msg">Enough scrolling for now! How about learning a new word?</div>
        <div class="word">SERENDIPITY</div>
        <div class="mean">Finding something good unexpectedly.</div>
      </div>
""",
    f"""
      tl.fromTo("#notif-main", {{ opacity: 0 }}, {{ opacity: 1, duration: 0.4 }}, 0);
      tl.fromTo("#nt-cam", {{ scale: 1.0 }}, {{ scale: 1.45, duration: 3.0, ease: "power2.inOut", transformOrigin: "26% 52%" }}, 0);
      tl.to("#nt-thumb", {{ y: -24, duration: 0.18, yoyo: true, repeat: 7, repeatDelay: 0.25, ease: "power2.in" }}, 0.1);
      // the phone buzzes
      tl.to("#nt-phone", {{ keyframes: [{{ x: -8 }}, {{ x: 8 }}, {{ x: -6 }}, {{ x: 6 }}, {{ x: -4 }}, {{ x: 0 }}], duration: 0.5, ease: "none" }}, 2.6);
      tl.to("#nt-phone", {{ keyframes: [{{ x: -8 }}, {{ x: 8 }}, {{ x: -6 }}, {{ x: 0 }}], duration: 0.35, ease: "none" }}, 3.3);
      tl.to("#nt-glow", {{ opacity: 0.55, fill: "#FFE6A8", duration: 0.3 }}, 2.6);
      // he stops: wide eyes, brows up, an O mouth
      tl.to("#nt-pupils", {{ x: 14, y: -12, scale: 1.25, transformOrigin: "50% 50%", duration: 0.2 }}, 2.9);
      tl.to("#nt-brows", {{ y: -14, duration: 0.2, ease: "back.out(3)" }}, 2.9);
      tl.to("#nt-mFlat", {{ opacity: 0, duration: 0.1 }}, 2.9);
      tl.to("#nt-mO", {{ opacity: 1, duration: 0.1 }}, 2.9);
      tl.to("#nt-bags", {{ opacity: 0.3, duration: 0.6 }}, 3.0);
      tl.fromTo("#nt-bang", {{ scale: 0, opacity: 0, rotation: -20 }}, {{ scale: 1, opacity: 1, rotation: 8, duration: 0.35, ease: "back.out(3)" }}, 3.0);
      tl.to("#nt-bang", {{ opacity: 0, y: -40, duration: 0.3 }}, 3.9);
      // the notification drops in
      tl.fromTo("#nt-card", {{ y: -620, opacity: 0, scale: 0.9 }}, {{ y: 0, opacity: 1, scale: 1, duration: 0.6, ease: "back.out(1.4)" }}, 4.3);
      tl.from("#nt-card .word", {{ scale: 0.6, opacity: 0, duration: 0.45, ease: "back.out(2.2)" }}, 5.1);
      tl.from("#nt-card .mean", {{ y: 16, opacity: 0, duration: 0.35, ease: "power2.out" }}, 5.5);
      tl.to("#nt-card .word", {{ scale: 1.05, duration: 0.5, yoyo: true, repeat: 1, ease: "sine.inOut" }}, 6.0);
      tl.to("#nt-mO", {{ opacity: 0, duration: 0.15 }}, 5.9);
      tl.to("#nt-mSmile", {{ opacity: 1, duration: 0.15 }}, 5.9);
      tl.to("#nt-blush", {{ opacity: 0.7, duration: 0.4 }}, 6.0);
{blinks("nt", [1.2, 3.9, 6.8])}
""",
)

# ---------------------------------------------------------------- scene 4
def T(i):
    """Scene-4 time of word i: its line starts 0.2 s into the scene."""
    return round(0.2 + W[i]["s"] - W[40]["s"], 2)


S4 = round(0.2 + W[88]["e"] - W[40]["s"] + 0.6, 2)
PHONE_IN = round(T(44) - 0.55, 2)
shots = [("app_08", 0), ("app_11", T(54) - 0.1), ("app_06", T(67) - 0.1), ("app_04", T(71) - 0.1), ("app_03", T(82) - 0.1)]
PILL_AT = [T(67), T(68), T(71), T(74), T(78)]
pills = [("English", 170, 640, "#2F80FF", "#FFFFFF"), ("German", 680, 700, "#FFCE00", "#2B1C00"), ("PSC", 190, 960, "#E0365A", "#FFFFFF"), ("UPSC", 690, 1000, "#06D6A0", "#05342A"), ("JEE", 420, 1110, "#7B3FD6", "#FFFFFF")]
scene(
    "intro",
    S4,
    """
    #in-bg { position: absolute; inset: 0; background: radial-gradient(circle at 50% 46%, #9A1C45 0%, #6D1030 45%, #3D091B 100%); }
    #in-rays { position: absolute; left: 540px; top: 900px; width: 0; height: 0; }
    #in-rays i { position: absolute; left: -12px; top: -900px; width: 24px; height: 900px; background: linear-gradient(#FFCE0000, #FFCE0033); transform-origin: 12px 900px; }
    #in-logo { position: absolute; left: 340px; top: 620px; width: 400px; text-align: center; }
    #in-logo img.ic { width: 300px; height: 300px; border-radius: 70px; box-shadow: 0 30px 80px rgba(0,0,0,.5); }
    #in-logo .nm { margin-top: 18px; font-family: "Nunito Local", sans-serif; font-size: 96px; color: #FFF4EE; }
    #in-phone { position: absolute; left: 290px; top: 560px; width: 500px; height: 980px; border-radius: 66px; background: #15101A; box-shadow: 0 40px 100px rgba(0,0,0,.55); }
    #in-screen { position: absolute; left: 18px; top: 18px; right: 18px; bottom: 18px; border-radius: 50px; overflow: hidden; background: #F6F9FF; }
    #in-screen img { position: absolute; left: 0; top: 0; width: 100%; }
    #in-ghost { position: absolute; left: 700px; top: 1240px; width: 230px; }
    .in-pill { position: absolute; padding: 12px 30px; border-radius: 40px; font-family: "Nunito Local", sans-serif; font-size: 42px; color: #FFFFFF; box-shadow: 0 14px 30px rgba(0,0,0,.35); }
""",
    f"""
      <div id="in-bg"></div>
      <div id="in-rays">{''.join(f'<i style="rotate:{a}deg"></i>' for a in range(0, 360, 20))}</div>
      <div id="in-logo"><img class="ic" src="assets/img/icon.png" alt="BiLingo icon" /><div class="nm">BiLingo</div></div>
      <div id="in-phone"><div id="in-screen">{''.join(f'<img id="in-{n}" src="assets/img/{n}.png" alt="" />' for n, _ in shots)}</div></div>
      <img id="in-ghost" src="assets/img/ghost.png" alt="BiLingo ghost" />
      {''.join(f'<div class="in-pill" id="in-p{i}" style="left:{x}px;top:{y}px;background:{c};color:{fg}">{t}</div>' for i, (t, x, y, c, fg) in enumerate(pills))}
""",
    f"""
      tl.fromTo("#in-bg", {{ opacity: 0 }}, {{ opacity: 1, duration: 0.4 }}, 0);
      tl.fromTo("#in-rays", {{ rotation: 0, scale: 0.4, opacity: 0 }}, {{ rotation: 60, scale: 1, opacity: 1, duration: 2.4, ease: "power2.out" }}, 0.1);
      tl.fromTo("#in-logo img", {{ scale: 0, rotation: -25 }}, {{ scale: 1, rotation: 0, duration: 0.7, ease: "back.out(2)" }}, 0.2);
      tl.from("#in-logo .nm", {{ y: 40, opacity: 0, duration: 0.45, ease: "power3.out" }}, 0.65);
      tl.to("#in-logo", {{ scale: 1.06, duration: 0.55, yoyo: true, repeat: 1, ease: "sine.inOut" }}, 1.0);
      tl.to("#in-logo", {{ y: -260, scale: 0.4, opacity: 0, duration: 0.5, ease: "power3.in" }}, {PHONE_IN - 0.05});
      tl.to("#in-rays", {{ opacity: 0.35, duration: 0.6 }}, {PHONE_IN + 0.4});
      tl.fromTo("#in-phone", {{ y: 900, rotation: 8 }}, {{ y: 0, rotation: 0, duration: 0.7, ease: "back.out(1.2)" }}, {PHONE_IN});
      tl.fromTo("#in-ghost", {{ x: 160, opacity: 0 }}, {{ x: 0, opacity: 1, duration: 0.5, ease: "back.out(1.8)" }}, {PHONE_IN + 0.7});
      tl.to("#in-ghost", {{ y: -24, duration: 0.8, yoyo: true, repeat: {int((S4 - PHONE_IN - 1.4) / 0.8) - 1}, ease: "sine.inOut" }}, {PHONE_IN + 1.2});
      {"".join(f'''
      tl.set("#in-{n}", {{ opacity: {1 if i == 0 else 0} }}, 0);''' for i, (n, _) in enumerate(shots))}
      {"".join(f'''
      tl.fromTo("#in-{n}", {{ opacity: 0, y: 60 }}, {{ opacity: 1, y: 0, duration: 0.35, ease: "power2.out" }}, {t});
      tl.to("#in-phone", {{ keyframes: [{{ scale: 0.97, duration: 0.05 }}, {{ scale: 1, duration: 0.3, ease: "back.out(3)" }}] }}, {t});''' for n, t in shots[1:])}
      tl.to("#in-app_11", {{ y: -40, duration: 3.4, ease: "sine.inOut" }}, {T(54) + 0.4});
      {"".join(f'''
      tl.fromTo("#in-p{i}", {{ scale: 0, opacity: 0 }}, {{ scale: 1, opacity: 1, duration: 0.35, ease: "back.out(2.6)" }}, {PILL_AT[i]});
      tl.to("#in-p{i}", {{ y: {-18 if i % 2 else 18}, duration: 0.9, yoyo: true, repeat: 2, ease: "sine.inOut" }}, {PILL_AT[i] + 0.45});''' for i in range(len(pills)))}
""",
)

# ---------------------------------------------------------------- scene 5
S5 = 8.0
scene(
    "change",
    S5,
    """
    #ch-card { position: absolute; left: 190px; width: 700px; top: 360px; padding: 28px 34px 30px; border-radius: 40px; background: #FFFFFF; box-shadow: 0 30px 70px rgba(80,40,0,.35); font-family: "Nunito Local", sans-serif; color: #1B1414; }
    #ch-card .hd { display: flex; align-items: center; gap: 14px; font-size: 28px; color: #6B6478; }
    #ch-card .hd img { width: 52px; height: 52px; border-radius: 14px; }
    #ch-card .flag { margin-left: auto; width: 66px; height: 44px; border-radius: 6px; overflow: hidden; display: flex; flex-direction: column; }
    #ch-card .flag i { flex: 1; }
    #ch-card .de { margin-top: 16px; font-size: 76px; line-height: 1.05; color: #1B1414; }
    #ch-card .en { margin-top: 8px; font-family: "Nunito XB", sans-serif; font-size: 44px; color: #9A1C45; }
""",
    f"""
      <svg class="scene-svg" viewBox="0 0 1080 1920" width="1080" height="1920">
        <defs><linearGradient id="ch-sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7EC8F2"/><stop offset="1" stop-color="#FFD9A0"/></linearGradient>
        <radialGradient id="ch-sunlight" cx=".8" cy=".3" r=".7"><stop offset="0" stop-color="#FFF1C9" stop-opacity=".9"/><stop offset="1" stop-color="#FFF1C9" stop-opacity="0"/></radialGradient></defs>
        <rect width="1080" height="1920" fill="#F6E4CC"/>
        <rect id="ch-light" width="1080" height="1920" fill="url(#ch-sunlight)" opacity="0"/>
        <!-- window with sunrise -->
        <rect x="596" y="516" width="372" height="432" rx="18" fill="#B98A5E"/>
        <rect x="618" y="538" width="328" height="388" rx="10" fill="url(#ch-sky)"/>
        <circle id="ch-sun" cx="800" cy="900" r="60" fill="#FFC93C"/>
        <path d="M618,860 C700,820 760,850 820,830 C880,810 920,840 946,830 L946,926 L618,926Z" fill="#7BB661"/>
        <rect x="778" y="538" width="10" height="388" fill="#B98A5E"/><rect x="618" y="726" width="328" height="10" fill="#B98A5E"/>
        <path d="M560,500 L600,500 C596,620 600,760 590,980 L560,980Z" fill="#E8896B"/><path d="M1004,500 L964,500 C968,620 964,760 974,980 L1004,980Z" fill="#E8896B"/>
        <!-- shelf with books and a plant -->
        <rect x="90" y="660" width="300" height="18" rx="6" fill="#9A6B45"/>
        {''.join(f'<rect x="{x}" y="{660-h}" width="34" height="{h}" rx="4" fill="{c}"/>' for x, h, c in [(110,110,'#E74C3C'),(148,96,'#3498DB'),(186,120,'#F1C40F'),(224,88,'#2ECC71'),(262,104,'#9B59B6')])}
        <rect x="310" y="600" width="60" height="60" rx="8" fill="#D97B4F"/><path d="M340,600 C300,540 320,500 340,480 C360,500 380,540 340,600Z M340,600 C380,560 410,560 420,540 C400,600 370,600 340,600Z M340,600 C300,570 270,570 260,550 C280,605 310,605 340,600Z" fill="#4CAF50"/>
        <!-- the man at his desk -->
        <g id="ch-man">
          <path d="M330,1300 C330,1150 400,1080 540,1080 C680,1080 750,1150 750,1300Z" fill="{SHIRT}"/>
          <path d="M470,1080 Q540,1130 610,1080" stroke="{SHIRT_D}" stroke-width="10" fill="none"/>
          <g transform="translate(540 930)">{head("ch", neat=True)}</g>
          <!-- arm with phone -->
          <g id="ch-armPhone">
            <path d="M700,1150 C760,1180 790,1140 800,1080" stroke="{SHIRT}" stroke-width="60" fill="none" stroke-linecap="round"/>
            <path d="M796,1090 C806,1040 800,1010 790,990" stroke="{SKIN}" stroke-width="46" fill="none" stroke-linecap="round"/>
            <g id="ch-phone"><rect x="730" y="820" width="140" height="240" rx="22" fill="#16131C"/>
              <rect x="742" y="834" width="116" height="212" rx="14" fill="#A855F7" id="ch-pscreen"/>
              <path id="ch-play" d="M790,920 L830,940 L790,960Z" fill="#FFFFFF"/>
              <g id="ch-pbili" opacity="0"><rect x="742" y="834" width="116" height="212" rx="14" fill="#FFFFFF"/><rect x="756" y="860" width="88" height="14" rx="4" fill="#1C1B22"/><rect x="756" y="874" width="88" height="14" fill="#DD0000"/><rect x="756" y="888" width="88" height="14" rx="4" fill="#FFCE00"/><rect x="756" y="920" width="80" height="12" rx="6" fill="#1B1414"/><rect x="756" y="944" width="60" height="10" rx="5" fill="#9A1C45"/></g>
            </g>
            <circle cx="790" cy="1000" r="30" fill="{SKIN}"/>
          </g>
          <path id="ch-armL" d="M380,1150 C340,1190 360,1240 420,1250" stroke="{SHIRT}" stroke-width="60" fill="none" stroke-linecap="round"/>
        </g>
        <!-- desk -->
        <rect x="60" y="1250" width="960" height="60" rx="14" fill="#A0714A"/>
        <rect x="80" y="1300" width="920" height="400" fill="#8B5E3C"/>
        <rect x="120" y="1340" width="300" height="150" rx="10" fill="#7A5134"/><rect x="250" y="1405" width="50" height="14" rx="7" fill="#D8B48A"/>
        <g transform="translate(860 1180)"><rect x="-40" y="0" width="80" height="80" rx="14" fill="#FFFFFF"/><path d="M40,20 C70,20 70,60 40,60" stroke="#FFFFFF" stroke-width="12" fill="none"/>
          <path class="ch-steam" d="M-16,-10 C-30,-40 0,-50 -14,-80" stroke="#FFFFFF" stroke-width="8" fill="none" stroke-linecap="round" opacity=".7"/>
          <path class="ch-steam" d="M14,-10 C0,-40 30,-50 16,-80" stroke="#FFFFFF" stroke-width="8" fill="none" stroke-linecap="round" opacity=".7"/></g>
        <!-- the book on the desk: closed, then open -->
        <g id="ch-book">
          <rect id="ch-bclosed" x="400" y="1180" width="280" height="80" rx="10" fill="#2E86C1"/>
          <g id="ch-bopen" opacity="0">
            <path d="M540,1196 C480,1176 420,1176 360,1190 L360,1266 C420,1252 480,1252 540,1270Z" fill="#FFFDF5" stroke="#C9B99A" stroke-width="4"/>
            <path d="M540,1196 C600,1176 660,1176 720,1190 L720,1266 C660,1252 600,1252 540,1270Z" fill="#FFFDF5" stroke="#C9B99A" stroke-width="4"/>
            {''.join(f'<path d="M{a},{y} L{b},{y-6}" stroke="#B5A88E" stroke-width="5" stroke-linecap="round"/>' for a, b, y in [(390,510,1212),(390,500,1230),(390,515,1248),(570,690,1206),(570,680,1224),(570,700,1242)])}
          </g>
          <g id="ch-hands" opacity="0"><circle cx="372" cy="1250" r="30" fill="{SKIN}"/><circle cx="708" cy="1250" r="30" fill="{SKIN}"/></g>
        </g>
        {''.join(f'<path class="ch-spark" d="M{x},{y-24} L{x+7},{y-7} L{x+24},{y} L{x+7},{y+7} L{x},{y+24} L{x-7},{y+7} L{x-24},{y} L{x-7},{y-7}Z" fill="#FFC93C" opacity="0"/>' for x, y in [(330,1120),(760,1100),(540,1110)])}
      </svg>
      <div id="ch-card">
        <div class="hd"><img src="assets/img/icon.png" alt="" />BiLingo · German<span class="flag"><i style="background:#1C1B22"></i><i style="background:#DD0000"></i><i style="background:#FFCE00"></i></span></div>
        <div class="de">Guten Morgen</div>
        <div class="en">Good Morning</div>
      </div>
""",
    f"""
      tl.fromTo("#change-main", {{ opacity: 0 }}, {{ opacity: 1, duration: 0.5 }}, 0);
      tl.to("#ch-light", {{ opacity: 1, duration: 3, ease: "sine.inOut" }}, 0.2);
      tl.to("#ch-sun", {{ attr: {{ cy: 640 }}, duration: 6, ease: "sine.out" }}, 0);
      tl.to(".ch-steam", {{ y: -14, opacity: 0.2, duration: 1.2, yoyo: true, repeat: 5, stagger: 0.4, ease: "sine.inOut" }}, 0);
      tl.to("#ch-pupils", {{ x: 22, y: 6, duration: 0.3 }}, 0.1);
      // he closes the reels: swipe away, BiLingo word shows
      tl.to("#ch-play", {{ opacity: 0, duration: 0.15 }}, 0.8);
      tl.to("#ch-pscreen", {{ fill: "#2B2740", duration: 0.2 }}, 0.8);
      tl.to("#ch-pbili", {{ opacity: 1, duration: 0.3 }}, 1.0);
      tl.fromTo("#ch-card", {{ scale: 0.2, x: 260, y: 520, opacity: 0 }}, {{ scale: 1, x: 0, y: 0, opacity: 1, duration: 0.6, ease: "back.out(1.5)" }}, 1.3);
      tl.from("#ch-card .de", {{ y: 20, opacity: 0, duration: 0.4 }}, 1.7);
      tl.from("#ch-card .en", {{ y: 20, opacity: 0, duration: 0.4 }}, 2.1);
      tl.to("#ch-mFlat", {{ opacity: 0, duration: 0.15 }}, 1.9);
      tl.to("#ch-mSmile", {{ opacity: 1, duration: 0.15 }}, 1.9);
      tl.to("#ch-blush", {{ opacity: 0.6, duration: 0.4 }}, 2.0);
      tl.to("#ch-head", {{ rotation: 6, duration: 0.3, yoyo: true, repeat: 3, ease: "sine.inOut", svgOrigin: "0 100" }}, 2.2);
      tl.to("#ch-card", {{ scale: 0.2, x: 260, y: 520, opacity: 0, duration: 0.45, ease: "power3.in" }}, 2.9);
      // phone down, book open
      tl.to("#ch-armPhone", {{ y: 260, opacity: 0, duration: 0.45, ease: "power2.in" }}, 3.2);
      tl.to("#ch-pupils", {{ x: 0, y: 22, duration: 0.3 }}, 3.4);
      tl.to("#ch-hands", {{ opacity: 1, duration: 0.2 }}, 3.5);
      tl.to("#ch-armL", {{ opacity: 0, duration: 0.2 }}, 3.5);
      tl.to("#ch-bclosed", {{ scaleX: 0, transformOrigin: "50% 50%", duration: 0.3, ease: "power2.in" }}, 3.7);
      tl.fromTo("#ch-bopen", {{ opacity: 0, scaleX: 0.2, transformOrigin: "50% 50%" }}, {{ opacity: 1, scaleX: 1, duration: 0.45, ease: "back.out(1.8)" }}, 3.95);
      tl.to(".ch-spark", {{ keyframes: [{{ opacity: 1, scale: 1.2, duration: 0.3 }}, {{ opacity: 0, scale: 0.3, duration: 0.5 }}], transformOrigin: "50% 50%", stagger: 0.18 }}, 4.3);
      tl.to("#ch-head", {{ y: 10, duration: 0.6, yoyo: true, repeat: 3, ease: "sine.inOut" }}, 4.6);
{blinks("ch", [0.6, 3.0, 5.6, 7.2])}
""",
)

# ---------------------------------------------------------------- scene 6
S6 = 5.0
scene(
    "brand",
    S6,
    """
    #br-bg { position: absolute; inset: 0; background: radial-gradient(circle at 50% 40%, #9A1C45 0%, #6D1030 45%, #3D091B 100%); }
    #br-ic { position: absolute; left: 400px; top: 330px; width: 280px; height: 280px; border-radius: 66px; box-shadow: 0 30px 80px rgba(0,0,0,.5); }
    #br-nm { position: absolute; left: 150px; right: 192px; top: 640px; text-align: center; font-family: "Nunito Local", sans-serif; font-size: 110px; color: #FFF4EE; }
    #br-tag { position: absolute; left: 150px; right: 192px; top: 790px; text-align: center; font-family: "Nunito Local", sans-serif; font-size: 62px; line-height: 1.15; color: #FFCE00; }
    #br-phone { position: absolute; left: 330px; top: 1090px; width: 420px; height: 700px; border-radius: 56px; background: #15101A; box-shadow: 0 40px 100px rgba(0,0,0,.55); overflow: hidden; }
    #br-phone img { position: absolute; left: 16px; top: 16px; width: 388px; border-radius: 42px; }
    #br-play { position: absolute; left: 290px; top: 950px; padding: 14px 34px; border-radius: 40px; background: #FFFFFF; font-family: "Nunito Local", sans-serif; font-size: 36px; color: #2B1C00; display: flex; gap: 12px; align-items: center; box-shadow: 0 14px 30px rgba(0,0,0,.35); z-index: 2; }
    #br-ghost { position: absolute; left: 120px; top: 1180px; width: 220px; }
""",
    """
      <div id="br-bg"></div>
      <img id="br-ic" src="assets/img/icon.png" alt="BiLingo icon" />
      <div id="br-nm">BiLingo</div>
      <div id="br-tag">Make Every Unlock Count!</div>
      <div id="br-phone"><img src="assets/img/app_01.png" alt="BiLingo app" /></div>
      <div id="br-play"><span style="color:#1FA463">▶</span>Get it on Google Play</div>
      <img id="br-ghost" src="assets/img/ghost.png" alt="" />
""",
    """
      tl.fromTo("#br-bg", { opacity: 0 }, { opacity: 1, duration: 0.3 }, 0);
      tl.fromTo("#br-ic", { scale: 0, rotation: -20 }, { scale: 1, rotation: 0, duration: 0.6, ease: "back.out(2)" }, 0.15);
      tl.from("#br-nm", { y: 40, opacity: 0, duration: 0.45, ease: "power3.out" }, 0.6);
      tl.from("#br-tag", { scale: 0.7, opacity: 0, duration: 0.5, ease: "back.out(2)" }, 1.4);
      tl.from("#br-phone", { y: 500, duration: 0.7, ease: "back.out(1.1)" }, 1.4);
      tl.from("#br-play", { scale: 0, duration: 0.4, ease: "back.out(2.4)" }, 2.0);
      tl.from("#br-ghost", { x: -200, opacity: 0, duration: 0.5, ease: "back.out(1.6)" }, 2.2);
      tl.to("#br-ghost", { rotation: 10, duration: 0.25, yoyo: true, repeat: 7, ease: "sine.inOut", transformOrigin: "50% 90%" }, 2.7);
      tl.to("#br-tag", { scale: 1.05, duration: 0.5, yoyo: true, repeat: 2, ease: "sine.inOut" }, 2.6);
""",
)

# ---------------------------------------------------------------- timing
SCENES = [("trap", S1), ("reality", S2), ("notif", S3), ("intro", S4), ("change", S5), ("brand", S6)]
START, t = {}, 0.0
for cid, d in SCENES:
    START[cid] = round(t, 2)
    t += d
TOTAL = round(t, 2)

# The voice, cut at sentence breaks and laid on its scene:
# (first word, last word, scene, where the first word lands in the scene).
SEGS = [(0, 18, "trap", 0.3), (19, 31, "reality", 0.2), (32, 39, "notif", 0.2),
        (40, 88, "intro", 0.2), (89, 95, "change", 3.0), (96, 100, "brand", 0.4)]
VO, PLACE = [], {}
for n, (a, b, cid, at) in enumerate(SEGS):
    src0 = 0.0 if a == 0 else (W[a - 1]["e"] + W[a]["s"]) / 2
    src1 = W[b]["e"] + 0.25 if b + 1 >= len(W) else (W[b]["e"] + W[b + 1]["s"]) / 2
    start = round(START[cid] + at - (W[a]["s"] - src0), 3)
    dur = round(src1 - src0, 3)
    out = os.path.join(ROOT, "assets", "voice", f"vo_{n + 1}.wav")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", str(src0), "-t", str(dur), "-i",
                    os.path.join(ROOT, "assets", "voice", "vo_raw.mp3"), "-af",
                    f"afade=t=in:d=0.02,afade=t=out:st={max(dur - 0.05, 0)}:d=0.05",
                    "-ar", "44100", "-ac", "2", out], check=True)
    VO.append((n + 1, start, dur))
    for i in range(a, b + 1):
        PLACE[i] = round(start + (W[i]["s"] - src0), 3)

# ---------------------------------------------------------------- captions
# The voice-over, word for word from the script, timed to the voice.
CAPS = [
    (0, 3, "അവന് ഒരുപാട് <b>Dreams</b> ഉണ്ട്..."),
    (4, 9, "<b>Life</b>-ൽ എന്തെങ്കിലുമൊക്കെ <b>Achieve</b> ചെയ്യണം എന്നൊക്കെ ആഗ്രഹമുണ്ട്."),
    (10, 18, "പക്ഷേ, ദിവസത്തിന്റെ വലിയൊരു ഭാഗം പോകുന്നത് ഈ <b>Reels Scroll</b> ചെയ്താണ്!"),
    (19, 23, "ഒരു <b>Reel</b> കഴിഞ്ഞാൽ അടുത്ത <b>Reel</b>..."),
    (24, 25, "പിന്നെ അടുത്തത്..."),
    (26, 31, "അങ്ങനെ മണിക്കൂറുകൾ പോകുന്നത് പോലും അവൻ അറിയുന്നില്ല."),
    (32, 39, "അങ്ങനെയിരിക്കെ ഒരു ദിവസം അവന്റെ ഫോണിൽ ഒരു <b>Notification</b> വന്നു..."),
    (40, 43, "അപ്പോഴാണ് അവൻ <b>BiLingo</b>-യെക്കുറിച്ച് അറിയുന്നത്!"),
    (44, 53, "നമ്മൾ സമയം കൂടുതൽ ചെലവഴിക്കുന്ന <b>Apps</b>-ന് ഒരു <b>Usage Limit</b> സെറ്റ് ചെയ്യാം."),
    (54, 59, "<b>Limit</b> കഴിഞ്ഞാൽ <b>BiLingo</b> ഒരു <b>Reminder</b> നൽകും."),
    (60, 66, "ഒപ്പം ആ സമയം പുതിയ കാര്യങ്ങൾ പഠിക്കാനും അവസരം!"),
    (67, 85, "<b>English, German Vocabulary</b> മുതൽ <b>PSC, UPSC, JEE</b> പോലുള്ള <b>Competitive Exam Learning</b> വരെ..."),
    (86, 88, "ഒരുപാട് കാര്യങ്ങൾ പഠിക്കാം."),
    (89, 95, "ഇനി ഓരോ ദിവസവും കുറച്ച് സമയം നമുക്കായി മാറ്റിവെച്ചാലോ?"),
]
times = []
for k, (a, b, txt) in enumerate(CAPS):
    st = round(PLACE[a] - 0.08, 2)
    end = round(PLACE[b] + (W[b]["e"] - W[b]["s"]) + 0.35, 2)
    if k + 1 < len(CAPS):
        end = min(end, round(PLACE[CAPS[k + 1][0]] - 0.1, 2))
    times.append((st, end, txt))
cap_html = "\n".join(
    f'      <div id="cp{i}" class="clip cap" data-start="{a}" data-duration="{round(b - a, 2)}" data-track-index="{1 + i % 2}"><span>{t}</span></div>'
    for i, (a, b, t) in enumerate(times)
)
cap_js = "\n".join(
    f'      tl.fromTo("#cp{i} span", {{ y: 26, opacity: 0, scale: 0.96 }}, {{ y: 0, opacity: 1, scale: 1, duration: 0.28, ease: "back.out(1.8)" }}, {a});'
    for i, (a, b, t) in enumerate(times)
)
with open(os.path.join(COMP, "captions.html"), "w", encoding="utf-8") as f:
    f.write(f"""<template>
  <style>{FONTS}
    #root {{ position: absolute; inset: 0; pointer-events: none; }}
    .cap {{ position: absolute; left: 150px; right: 192px; top: 300px; display: flex; justify-content: center; }}
    .cap span {{ display: inline-block; padding: 14px 30px 18px; border-radius: 30px; background: rgba(16, 12, 30, 0.82); color: #FFFFFF; font-family: "Baloo ML", sans-serif; font-weight: 700; font-size: 43px; line-height: 1.28; text-align: center; box-shadow: 0 12px 30px rgba(0,0,0,.35); }}
    .cap b {{ color: #FFCE00; font-weight: 800; }}
  </style>
  <div id="root" data-composition-id="captions" data-width="1080" data-height="1920">
{cap_html}
  </div>
  <script>
    (function () {{
      const tl = gsap.timeline({{ paused: true }});
{cap_js}
      tl.set({{}}, {{}}, {TOTAL});
      window.__timelines["captions"] = tl;
    }})();
  </script>
</template>
""")

# ---------------------------------------------------------------- sound
# (scene, time in scene, sound, volume): each on something you see.
SFX_LOCAL = {
    "trap": [("spop_1", 0.55, 0.22), ("spop_2", 1.15, 0.2), ("spop_3", 1.7, 0.2), ("spop_1", 2.25, 0.2), ("spop_2", 2.8, 0.2),
             ("pop_1", 6.15, 0.3)] + [("tick_1" if k % 2 == 0 else "tick_2", round(6.5 + k * 0.55, 2), 0.14) for k in range(8)] + [("whoosh_2", 11.25, 0.3)],
    "reality": [("whoosh_3", round(0.38 + k * 0.62, 2), 0.14) for k in range(7)] + [("spop_3", 2.2, 0.25), ("spop_2", 4.3, 0.25)]
               + [("tick_1" if k % 2 == 0 else "tick_2", round(4.9 + k * 0.3, 2), 0.12) for k in range(4)] + [("whoosh_1", 6.8, 0.26)],
    "notif": [("notify", 2.55, 0.45), ("spop_1", 3.0, 0.28), ("pop_3", 4.35, 0.38), ("spop_2", 5.1, 0.26), ("whoosh_2", 7.45, 0.3)],
    "intro": [("reveal", 0.15, 0.45), ("pop_3", 0.65, 0.32), ("whoosh_3", PHONE_IN - 0.1, 0.26), ("spop_1", PHONE_IN + 0.75, 0.24)]
             + [("unlock_1" if k % 2 == 0 else "unlock_2", round(t_, 2), 0.32) for k, (_, t_) in enumerate(shots[1:])]
             + [(f"spop_{k % 3 + 1}", round(t_, 2), 0.22) for k, t_ in enumerate(PILL_AT)] + [("whoosh_2", round(S4 - 0.15, 2), 0.3)],
    "change": [("unlock_2", 0.8, 0.32), ("notify", 1.25, 0.32), ("spop_3", 1.75, 0.24), ("whoosh_3", 3.2, 0.22),
               ("spop_1", 4.3, 0.22), ("spop_2", 4.5, 0.2), ("spop_3", 4.7, 0.2), ("whoosh_1", 7.85, 0.28)],
    "brand": [("reveal", 0.15, 0.45), ("pop_3", 0.6, 0.32), ("spop_2", 1.4, 0.26), ("spop_1", 2.0, 0.24)],
}
SFX = sorted(((n, round(START[cid] + lt, 3), v) for cid, items in SFX_LOCAL.items() for n, lt, v in items), key=lambda x: x[1])


def dur(name):
    import wave
    with wave.open(os.path.join(ROOT, "assets", "sfx", name + ".wav")) as w:
        return round(w.getnframes() / w.getframerate(), 3)


lines = []
for cid, d in SCENES:
    lines.append(f'      <div id="{cid}" data-composition-id="{cid}" data-composition-src="compositions/{cid}.html" data-start="{START[cid]}" data-duration="{d}" data-track-index="0" data-track-kind="graphics" data-width="1080" data-height="1920"></div>')
lines.append(f'      <div id="captions" data-composition-id="captions" data-composition-src="compositions/captions.html" data-start="0" data-duration="{TOTAL}" data-track-index="1" data-track-kind="captions" data-width="1080" data-height="1920"></div>')
for n, st, d in VO:
    lines.append(f'      <audio id="vo{n}" src="assets/voice/vo_{n}.wav" data-start="{st}" data-duration="{d}" data-track-index="3" data-volume="1"></audio>')
lines.append(f'      <audio id="bed" src="assets/bgm/bed.wav" data-start="0" data-duration="{TOTAL}" data-track-index="2" data-volume="0.16"></audio>')
ends = {}
for i, (n, t_, v) in enumerate(SFX):
    d = dur(n)
    tr = next(k for k in range(4, 14) if ends.get(k, -1) <= t_)
    ends[tr] = t_ + d
    lines.append(f'      <audio id="sx{i}" src="assets/sfx/{n}.wav" data-start="{t_}" data-duration="{d}" data-track-index="{tr}" data-volume="{v}"></audio>')

with open(os.path.join(ROOT, "index.html"), "w", encoding="utf-8") as f:
    f.write(f"""<!doctype html>
<html lang="ml">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=1080, height=1920" />
    <script src="https://cdn.jsdelivr.net/npm/gsap@3.15.0/dist/gsap.min.js"></script>
    <style>
      * {{ margin: 0; padding: 0; box-sizing: border-box; }}
      html, body {{ margin: 0; width: 1080px; height: 1920px; overflow: hidden; background: #1A2140; }}
      #root {{ position: relative; width: 100%; height: 100%; }}
    </style>
  </head>
  <body>
    <div id="root" data-composition-id="main" data-start="0" data-duration="{TOTAL}" data-width="1080" data-height="1920">
{chr(10).join(lines)}
    </div>
    <script>
      window.__timelines = window.__timelines || {{}};
      window.__timelines["main"] = gsap.timeline({{ paused: true }});
    </script>
  </body>
</html>
""")
print("built", len(SCENES), "scenes,", TOTAL, "s,", len(CAPS), "captions,", len(VO), "voice parts,", len(SFX), "sounds")
for n, st, d in VO:
    print(f"  vo{n} {st:.2f}-{st + d:.2f}")
print("  scene starts", START)

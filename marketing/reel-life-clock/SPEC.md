# BiLingo · Life Clock Reel

GOAL:    the viewer feels the years their phone takes, sees BiLingo stop it, and wants the app.
OUTPUT:  HyperFrames, 1080 x 1920 (9:16), 30 fps. Made for Instagram Reels and YouTube Shorts.
TIME:    20.5 s x 30 = 615 frames. Earshot sound effects, no music bed (no music source here).

LOOK:    the app's own Life Clock screen and its own lock screen, never a mockup.
         Life ground: vertical gradient #650D28 -> #3D091B (LifeColors.top / bottom), no grain.
         Ink #FFF8F5, muted #D9AAB6, accent coral #FF526D on the number and the lower sand only,
         sand #FFF1EC, cap pink #FFB0BD.
         Lock ground #F7F9FC, card #FFFFFF r 64, title ink #1E2028, body #5A5D6B,
         primary button #2F80FF r 44, secondary #F1F3F8.
         Display: Nunito Black 900, hook 92 px at -2% tracking; the number 200 px at -4%.
         Body: Nunito ExtraBold 800, 40-48 px. Nothing read below 28 px.
OBJECTS: the Life Clock hourglass, drawn from _GlassPainter's exact paths (200 x 286 box,
         scaled x1.6): a faint glass fill, sand in the top chamber, coral sand in the bottom,
         a dashed coral stream, an ink outline 3.5 and pink caps.
         The lock card from BlockActivity.kt: 🔒, "App Blocked", the message, the two buttons.
         The word notification from WordNotifier.kt: the app icon, "German · Word #31 · Today 4",
         "die Arbeit", "Work; job.", and the Details / Known actions.
         The real launcher icon (assets/launcher/icon.png).
MOTION:  arrivals expo.out 0.6-0.8 s; the slam is scale 1.35 -> 1 in 0.35 s with expo.out;
         the sand is power1.inOut over 3.4 s; exits power3.in, 40-50% of the entry;
         camera/flood power2.inOut 0.45 s. Word stagger 0.07 s.
SHOTS:
  1  f0-60     The hook is on screen at frame 0: "How many years / will your phone / take?"
               At f15 "years" turns coral. Hold to read.
  2  f60-270   The hourglass rises from below (0.8 s) as the hook blurs out. "Of the 48 years you
               have left" lands. Sand drains f90-192 while the counter rolls 0.0 -> 8.4.
               A riser builds into the slam on f193: "8.4 YEARS". "could go to your phone." lands
               at f201. Small print: example of 4h 12m a day. Hold.
  3  f270-504  A whip up to the lock screen. The card rises, 🔒 pops. "Hit your limit? / It locks."
               At f372 a tap on "Take a Quick Learning Break"; the button morphs into the word
               notification. "Learn a word instead." At f462 a tap on Known; the card swipes away.
  4  f504-615  A colour flood back to wine. The real icon springs in, "BiLingo" wipes in,
               "Win back your time." and "Free on Google Play", held 2 s.
BANNED:  the defaults in spec.md, plus: an invented app screen; Instagram's logo or brand art
         (the name appears only as text in the real lock message); glow or bloom; floating
         particles; titles that drift after landing; the logo in a corner.
QA:      f0 (hook readable as a thumbnail), f193-200 (the slam), f240 (the whole clock frame),
         f330 (the lock card), f420 (the notification), f600 (the end card, CTA readable).

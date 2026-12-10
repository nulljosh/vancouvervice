# Trailer

A 90 second trailer for the site, cut from real gameplay recorded off-screen. No HUD, original music, no voice.

## What we took from GTA trailers
- About 90 seconds and about 46 shots: a cut every 2 seconds on average, faster at the end.
- The music carries the shape. You can hear a beginning, a middle and an end, and the action builds to a crescendo
  (the trailer editor Derek Lieu's main point about GTA VI trailer 1, whose emotional graph he found too flat).
- Each lead gets a beat of their own. GTA V introduced Michael, Franklin and Trevor one at a time before the
  three-way action montage.
- Cuts land on the beat, and a hard stop of silence comes just before the logo.
- It ends on the logo, then where to get it.

Sources: PetaPixel on the 46-shot recreation, Aftermath's interview with Derek Lieu, PC Gamer's scene-by-scene
breakdown, and Game Informer's GTA V character trailers.

## Beat sheet (music: the score from tools/make_music.py)
1. 0 to 18 s, the city (cruise loop). The title fly-over, street level with walkers and traffic lights, a car
   rolling through downtown, the North Shore mountains. Cards: "VANCOUVER." then "RENT IS DUE."
2. 18 to 45 s, the crew (mission loop). A name card over each hero's own footage:
   JOSHUA (Genius Bar: the Apple Store, the vests), BRIAN (Dad's Hard Drive: the pawn shop), BEN (No Pay, No Door:
   Dad's van, the garage door).
3. 45 to 80 s, it goes wrong (chase stems, 1 then 2 then 3, a layer every 8 bars). Stars, cruisers, a roadblock,
   cops shooting, a car chase and a ram, a crash in slow motion, an explosion, a firefight, CANUCKED.
4. 80 to 90 s, a hard stop, then the logo and "Free on Mac, Windows and Linux. vancouvervice.jaybulb.com".

## How it's made
- `--demo --nohud` runs (the three heroes, `--crash` and `--police`) record with GodotQA at 1280x720 and 30 fps.
  Each prints `MARK <name> <frame>` lines (crash, boom, chase, ram, shot, roadblock, passed, canucked), so the cut
  list is chosen from events instead of by scrubbing.
- `tools/make_trailer.py` reads the marks, cuts clips with ffmpeg, adds the cards, lays the music under the game
  sound, and writes `site/trailer.mp4` (kept under 20 MB for the Worker).

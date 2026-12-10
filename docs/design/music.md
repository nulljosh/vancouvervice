# Music

How GTA uses music, what we borrow in spirit, and how Vancouver Vice plays its own cues. Everything we ship is original: no melodies, riffs, samples or progressions lifted from GTA or any real song.

## How GTA does it

**Radio, in cars only.** Since GTA 1 the music lives in the car radio. Each station is one genre (hip hop, funk, drum and bass in the first game; by GTA V about 15 stations and 240 licensed songs). Between songs come DJ chatter, fake ads and station idents, and that talk carries a lot of the series' satire and sense of place. Early games used one long looped file per station. From San Andreas on, the game shuffles songs, DJ links, ads and weather and news reports at runtime. On foot there is no music, just the city.

**Score, for missions and police.** GTA V was the first in the series with a full original score: Tangerine Dream (Edgar Froese), Woody Jackson, The Alchemist and Oh No, mixed by DJ Shadow. It is an interactive stem system. Each mission got around eight stems that the game mixes up or down with the action, and the same idea runs the wanted-level music: a low layer when the cops notice you, more layers as stars climb, and a sting or a drop back to silence when you lose them. Tangerine Dream cues play when you're wanted in the city, Woody Jackson and METZ in the countryside, and The Alchemist and Oh No cover Franklin's side.

**The sound of that score.** Drum-led and loop-based. Analog synth bass pulsing in 8ths or 16ths, sequenced arpeggios, dark minor or Phrygian harmony that hangs on one chord, hip hop breakbeats with dusty saturation, ticking hats and rim clicks that read as a clock, and synth leads that hold long notes and bend. Tangerine Dream used Moog voyagers and other analog synths with FM and wavetable units. Tempos sit in a mid band, roughly 90 to 130 BPM, so layers can be added or dropped on the bar without a tempo change.

**Title and loading themes.** Each game opens on a single strong theme over the loading screens: a confident mid-tempo groove with a hook, that sets the city's mood before you play. It loops quietly under menus.

## What we match in spirit

- West-coast cruise: about 90 BPM, swung 16th hats, warm round synth bass, Rhodes-style electric piano chords with stereo tremolo, a sliding sine whistle lead. Minor key with 9th chords.
- Chase: about 120 BPM, minor and Phrygian (the flat second over the root), 16th-note filtered saw bass, ticking hats, breakbeat drums with tom fills, a detuned saw lead and short chord stabs. Built as stems on one grid so they stack.
- Mission tension: about 100 BPM, half-time feel, low detuned pad, heartbeat bass, a muted arpeggio through a ping-pong echo, a clock tick and a noise riser every 4 bars.
- Production: analog-style detune, one-pole filters with envelopes, light tape-like saturation (tanh), echoes rather than big reverbs. Loudness-matched at about -16 LUFS so cues crossfade evenly.

## Our cues

Made by `tools/make_music.py` into `godot/assets/audio/`. All are seamless loops.

| File | Tempo, key | Length | Use |
|---|---|---|---|
| music_cruise.ogg | 90 BPM, F minor | 16 bars, 42.7 s | in a car, 0 stars, no mission |
| music_chase_1.ogg | 120 BPM, A minor/Phrygian | 16 bars, 32 s | stem: pulse bass, ticking hats, low drone |
| music_chase_2.ogg | same | same | stem: drums |
| music_chase_3.ogg | same | same | stem: lead and stabs |
| music_mission.ogg | 100 BPM, D minor | 16 bars, 38.4 s | during a mission, 0 stars |

The three chase files are stems, not full mixes: each holds only its own layer. Start all three at the same moment, always playing, and fade their volumes. Their loudness was set together so the full stack sits at about -16 LUFS. Stem 1 alone is about -20 LUFS, so raise it about 3 dB at 1 star if it feels thin.

## How the game should use music

- **On foot, 0 stars:** no music. City bed only (rain, traffic, gulls).
- **In a car, 0 stars:** `music_cruise`, as if it's the radio. Fade in over 1 s on entering, out over 1 s on leaving. Later this becomes the radio: stations of our own loops with original DJ lines and fake Vancouver ads between them.
- **Mission, 0 stars:** `music_mission`, on foot or in a car. It replaces cruise.
- **Wanted:** chase stems replace cruise and mission. Start all three in sync when stars go from 0 to 1.
  - 1 star: stem 1 at full, 2 and 3 silent.
  - 2 stars: stems 1 and 2.
  - 3 stars and up: all three.
  - Fade a stem in over about 2 s when stars rise, out over about 4 s when they fall. Change on the next bar (every 2 s at 120 BPM) if the player can do bar sync, otherwise straight away.
- **Losing the cops:** fade all stems out over 4 to 6 s, then fall back to cruise or mission once stars hit 0.
- **Wasted or busted:** cut music hard to silence for the death or arrest sting.
- **Title and loading:** `title_theme` (already in the build).
- Music sits under dialogue: duck it by about 6 dB while a line plays.

## Sources

- [Music of Grand Theft Auto V, Wikipedia](https://en.wikipedia.org/wiki/Music_of_Grand_Theft_Auto_V)
- [Inside the Grand Theft Auto V soundtrack, Rolling Stone](https://www.rollingstone.com/music/music-news/inside-the-grand-theft-auto-v-soundtrack-75495/)
- [GTA V Official Score, GTA Wiki](https://gta.wiki/w/Grand_Theft_Auto_V_Official_Score)
- [Before GTA's radio became iconic, PC Gamer](https://www.pcgamer.com/before-grand-theft-autos-radio-became-iconic-it-was-a-fight-just-to-get-it-in-the-game)
- [The evolution of GTA's in-game radio, Ticket Fairy](https://www.ticketfairy.com/word/2022/05/16/the-evolution-of-grand-theft-autos-in-game-radio)
- [How they got the sound: Thorsten Quaeschning, Sound on Sound](https://www.soundonsound.com/techniques/how-got-sound-thorsten-quaeschning)

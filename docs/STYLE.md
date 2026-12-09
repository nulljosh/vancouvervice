# Vancouver Vice: style

How the Godot build looks and sounds as of v2.3.2, and the rules for anything new. Code is the source of truth: `godot/scripts/ui.gd`, `city.gd`, `minimap.gd`, `props.gd`, `main.gd`. `brand/BRAND.md` is older (web tokens, Seawall face); where it disagrees with this file, the game follows this file.

## The feel

An open-world crime game's loading screens, set in Vancouver. Inked comic panels in a grid with black gutters, a loud condensed wordmark, one hot red, and the live city behind it all. In game it is a clear Vancouver day: grey concrete, teal glass towers, West Coast houses, the North Shore mountains to the north.

## Type
- **Display: Anton** (`godot/assets/Anton.woff2`, OFL, `Anton-OFL.txt`). Capitals only. The wordmark, screen titles (PAUSED, SETTINGS), the street HUD, mission banners, red tags (TIP, DOWNTOWN, LIVE), shop signs in the world. Hard black outline, about size / 9.
- **Text: Futura**, then Helvetica Neue (a SystemFont). Everything you read in sentences: tips, buttons, objectives, control hints, settings labels.
- Spaced caps (Futura with glyph spacing 5 to 6) for small kickers like "A  JAYBULB  GAME".
- Never set sentences in Anton. `assets/Seawall.ttf` (our own face) is imported but unused in the Godot build.

## Wordmark
`VANCOUVER` in white over `VICE` in red at 1.25 times the size, stacked tight (negative separation), Anton with a black outline. Centred on the intro, left-aligned in the title menu, bottom right on the loading card. Over pictures, a 48 percent black scrim, never a gradient.

## Palette

### UI (`ui.gd`)
| Name | Hex | Use |
|---|---|---|
| `NIGHT` | #0c0d10 | gutters, frames, screen shade |
| `ASPHALT` | #15171c | cards, the title menu column |
| `CURB` | #25272d | card borders |
| `FOG` | #a3a6ad | secondary text, "Press any key to skip" |
| `PAPER` | #f3f1ec | body text only, never a surface |
| `INK` | #ffffff | display type, panel keylines |
| `RED` | #e0362c | the one action colour: VICE, TIP tags, focused buttons, the progress bar |
| `PINK` | #f2b8c6 | thin double rules, the kicker line, the dusk horizon |
| HUD yellow | #ffd23f | wanted stars, mission banners, mission marker dots |

### Sky and light (`main.gd`)
- Day: sky top #4f7fb5, horizon and fog #c4d4e4, ground #55595d, ambient fill #c9ccd0, sun #fff2e2 at -40°.
- Dusk (intro and title): sky top #5a6fa8, horizon #f2b8c6, sun #ffd2b8, low at -18°.
- ACES tonemap, exposure 0.7, contrast 1.1, saturation 1.15.

### City (`city.gd`)
- Ground #5c6166, asphalt #363a3e, sidewalk #7f8488, lots #4b5056, parks #55804a, water #2d5a78.
- Paint, on roads 10 m and wider: yellow centre lines #d9b23c (double solid on 14 m+ roads, dashed 3 m in every 9 m otherwise), white edges #e4e6e8 on 12 m+ roads.
- `HOUSE` (under 12 m), West Coast siding in muted heritage colours: #5e7a8c, #7d8f6a, #a3593f, #c9b26a, #4f6b5a, #8c4a4a, #6a7f99, #b8bcc0, #3f4f5f, #9a7a5a, #d9dcdf, #5a6a4a.
- `PALETTE` (12 to 40 m), concretes, whites, bricks, slates: #c9ced3, #aeb5bc, #8f979f, #e4e7ea, #8e5446, #6d4038, #5f6b75, #a7b6b9, #4a4f55, #b9c4cc, #9c6a5c, #d3d9de.
- `TOWER` (over 40 m), Vancouver's teal, blue and smoked glass: #4d7480, #5d7489, #3f5566, #6f8f97, #8197a8, #2f3d48, #567d7a.
- Facades come from `building.gdshader`: per-building floor height and bay width, shopfronts with a dark sign band on the ground floor, a cornice at the top, a contact shadow at the street, curtain walls on towers, drawn blinds on some windows.

### Props (`props.gd`)
Tree trunks #4a3a2c, canopies #477f3d, lamp poles #2b2e33 with warm heads #ffe6a0. Harbour Centre shaft #8e99a3 with a lit #ffd98a observation ring. Canada Place sails and the BC Place dome in near-white (#f4f6f8, #eef1f4). Mountains #566b85 with snow #e9eef4, unshaded and unfogged so they read as a backdrop. Shop sign colours by kind: restaurant #ffd23f, cafe #ffb37a, fast food #ff6b5e, bar and pub #ff5fa2, grocery #8fe38a, pharmacy #7fd6ff, bank #9fb7ff, anything else #f3f1ec.

### Map (`minimap.gd`)
Land #2a2f35, water #3c6f96, parks #3f6b45, buildings #454c55, roads #c9ced4, arterials 15 m+ #f2c94c (road-atlas yellow). Markers: objective #ffd23f, targets #ff3b30, cops flashing #ff3b30 and #2a6bff, you a white arrow with a black edge.

### Action (`action.gd`)
Muzzle flash #ffd27a, thief tag #e8343a, the hard drive #15161a with a #3aa0ff glow, cruisers #30343a with #ff2a2a and #2a6bff light bars, mission marker a translucent yellow column (1.0, 0.82, 0.2, 0.28).

## No beige
White and cool greys, plus a real palette. Never beige, sand, cream or warm-paper neutrals as backgrounds or surfaces. `PAPER` (#f3f1ec) is only for text on dark. New greys should lean cool (blue-grey), like the city and map greys above.

## Screens
- **Loading card**: one big inked panel of the key art, the wordmark bottom right, and the tip strip along the bottom (red TIP tag, a joke, a spinner, LOADING, a red progress bar).
- **Opening** (about 9 s, any key skips): the bar fills and reads READY, five inked panels slam into a grid one at a time with a red JAYBULB PRESENTS panel, the grid falls away to the city from the air, a red VANCOUVER, BRITISH COLUMBIA tag, then the wordmark lands over a scrim.
- **Title**: a comic grid. Left, the menu on asphalt (kicker, wordmark, "Welcome to Vancouver. Don't get caught.", Continue with a save line, New game, Settings, Quit). Top right, a window onto the live city with a DOWNTOWN, LIVE tag. Bottom right, three panels that swap art every few seconds. Tips rotate every 7 s.
- **Pause and settings**: a dark shade over the frozen game, a big Anton title, a pink double rule, an asphalt card. Buttons are transparent until hovered or focused, then solid red.
- **Comic panels**: art from `assets/art/` (key-art.png crops, dad.jpg, panel0 to 3, heist, getaway) inked by the `COMIC` shader in `ui.gd`: Sobel outlines, flat colour bands, halftone dots in the shadows, gentle saturation. Each panel has a 3 px white keyline and drifts slowly inside its cell.
- **HUD**: hero and street top left (Anton, outlined), stars top right, objective along the bottom, banners across the middle in yellow Anton, round radar bottom left, small control hints at the very bottom.

## Icon
Synthwave: Harbour Centre in silhouette against a striped sunset sun over the North Shore and a purple sea. Sky #1a0b3d to #c2186b to #ff7a2e, sun #ffe36b to #ff4f7b, ridge #3a1557. Rounded square, solid background. Source `godot/icon.svg`, built into `icon.png` and `icon.icns`.
- No text in any icon, ever.
- No Greek gods or mythological art; use glyphs and real Vancouver shapes.

## Sound
All original and synthesized (`tools/make_audio.py`, CC0, `assets/audio/CREDITS.txt`). A title theme over loading, intro and title. In the city, a rain-and-traffic bed, footsteps paced to speed, gulls overhead, gunshots, the engine, sirens. Soft hover and click on menus.

## Satire
- Funny Vancouver satire is the voice: the rain, the rent, presales, parking, the traffic, seagulls, crows, raccoons, yoga pants, the Lions Gate middle lane.
- The targets are crypto bros, condo developers and hired muscle. Never make vulnerable groups the punchline (homelessness, addiction, poverty, mental illness).
- Real places and real shop names are scenery, not targets. Villains and their businesses are fictional (Pierce Kowalchuk, RainCoin, Harlan Vance, Granville Pawn).
- Tips are one or two short sentences, deadpan, and often hide a real control hint.

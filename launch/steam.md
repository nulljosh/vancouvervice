# Crimecouver on Steam

Where the Steam launch stands, what is left, and the words for the store page. Checked against Valve's partner docs on 2026-12-25.

## Where it stands
- Partner account: fee paid, bank and tax forms done.
- Identity check: licence, selfie and proof of address sent 2026-12-25. Valve's tax vendor takes up to 45 business days, so about 2027-03-02. If they ask for more, it is due by 2027-01-24.
- Until that is approved Steam refuses to create the app, so there is no app ID, store page or upload yet. The one paid app credit is unspent and is for this game.

## Earliest dates
1. Identity approved: by about 2027-03-02.
2. Create the app, fill in the page, send it for review: 3 to 5 business days.
3. Coming Soon has to be public for at least two weeks before release.
4. The build is reviewed too (send it 7 business days ahead), and the price takes 1 to 2 business days.
5. So the earliest release is about the end of March 2027.
6. Next Fest is June 14 to 21, 2027: register by April 25, demo in review by May 24. One fest per game, and only before release.

## Only Joshua can do these
- Pick how it is sold (see Decisions).
- Get a written yes from Ben, Sarah and Dad for their faces and names in a game that is sold.
- Log in to Steam when the app is created, and approve the build account's Steam Guard code once.

## Decisions
1. **Free copies.** The whole desktop game is free on GitHub today and the code is open. A paid Steam game next to a free download of the same thing will get refunds. Suggested: the browser game stays free as the demo, and from 6.0 the Mac, Windows and Linux builds are sold on Steam only.
2. **One game, not acts.** Valve does not allow "Chapter One" apps in Next Fest, and the page may only describe what is in the build. Suggested: one app, the full 19 missions, $14.99, 20% off for the first week. No sale is allowed for 30 days after that.
3. **itch.io.** Selling it cheaper somewhere else first breaks Valve's rules if the Steam version is Early Access. Suggested: Steam first, same price everywhere.

## Done in the game for Steam
- Controllers everywhere, with button prompts and rumble (`godot/scripts/pad.gd`).
- Credits screen with the map, weather, AI tools, font and engine licences (`godot/scripts/credits.gd`).
- Weather from Environment and Climate Change Canada. Open-Meteo's free service is for non-commercial use only.
- No real chain, bank, hotel, car maker or fashion label on a sign (`godot/scripts/parody.gd`); no real logo in the menu paintings; no police force by name.
- Started from Steam, the Mac app never hands off to the Unreal app.

## Still to do in the game
| What | Why | Size |
|---|---|---|
| Sign and notarize the Mac app itself, with Valve's two entitlements | Today only the disk image is notarized | Small |
| SteamPipe upload job in GitHub Actions | Needs the app ID, three depots and a build-only Steam account | Medium |
| Steam Cloud | Works on all three systems with the save folder as it is; sync `save*.json` only | Small |
| Hide "Play online" in the Steam build, or name the server on the page | It talks to our own relay | Small |
| Key rebinding | Buyers expect it | Medium |
| Resolution picker, pause when the window loses focus, saves written safely | Polish a reviewer notices | Small each |
| Rename the Windows and Linux files from VancouverVice | Old name | Small |
| NOTICE and the audio credits file | They list models the game no longer ships and miss some that it does | Small |
| Steam Deck pass | Only after a real Deck or a tester has played it | Unknown |

## Store page: what Valve wants
| Asset | Size | State |
|---|---|---|
| Header capsule | 920x430 | To make from the key art |
| Small capsule | 462x174 | To make |
| Main capsule | 1232x706 | To make |
| Vertical capsule | 748x896 | To make |
| Library capsule | 600x900 | To make |
| Library header | 920x430 | To make |
| Library hero, no words | 3840x1240 | To make |
| Library logo, clear background | 1280 wide | To make (ours is 1024x512) |
| Page background, optional | 1438x810 | To make |
| Shortcut icon and 184x184 app icon | 256 or 512 square | To make from `brand/app-icon.png` |
| Screenshots, at least five, all-ages | 1920x1080 or more | Missing: ours are 1280x720 |
| Trailer of real play | 1920x1080, 5,000 Kbps or more | Missing: ours is 1280x720 and ends on the old name |
| Short description | A few hundred letters | Draft below |
| About This Game | Pictures under 5 MB each | Draft below |
| Tags, system needs, languages, controller answers | | Draft below |
| Content survey | Violence, AI | Draft below |

Capsule art carries the picture, the name and nothing else: no tagline, no stars, no review quotes. Paintings are fine on capsules. Screenshots have to be the game itself.

## Words

**Short description**
Steal a car on Granville, lose the cops on the Burrard Bridge and get Dad's hard drive back. An open-world crime comedy set in the real Vancouver, built from the city's own street map, with 19 story missions, four people to play as and a lot of rain.

**About This Game**
Welcome to Vancouver. Don't get caught.

The whole city is here, street for street: downtown, Gastown, Kitsilano, and Highway 1 all the way out to Chilliwack. Steal a car, outrun five-star police, race the train to Main Street, take a boat down False Creek.

Play as Joshua, his brother Ben, their sister Sarah and their dad, who fixes garage doors and would like to be paid. Switch between them whenever you like. Nineteen story missions about app-cloning tech bros, presale condos and one missing hard drive. Mom calls at terrible moments.

- A real map, from OpenStreetMap, with the real street names
- Cars that dent, smoke, burn and blow up
- Gun stores, corner stores to hold up, barbers, cafes and a respray shop
- Day, night and live Vancouver weather
- Radio stations with original music
- Works with a controller and on Steam Deck

**Tags**
Open World, Action, Crime, Third Person, Third-Person Shooter, Driving, Comedy, Satire, Funny, Story Rich, Singleplayer, Sandbox, Exploration, Indie, Controller, Dark Humor, 3D, Shooter, Automobile Sim, Atmospheric

**System needs, to confirm by measuring**
Minimum: 64-bit Windows 10, macOS 12 or a recent Linux, 8 GB of memory, a graphics card with Vulkan or OpenGL 3.3, 2 GB of space. It runs on a 2017 iMac with 8 GB.

**Controller answers**
Full controller support once a real pad has been played start to finish. The code is tested without a window; nobody has held a pad yet.

**AI disclosure (pre-generated; nothing is generated while playing)**
Some character and vehicle models, animations, textures and the painted menu art were made with AI image and 3D tools (Higgsfield, Meshy and Hyper3D Rodin) and then fitted into the game by the developer. The game's code and writing were made with an AI coding assistant, directed and checked by the developer. Music and sound effects are synthesized by the game's own scripts. No AI runs while you play.

**Mature content**
Cartoon gun violence against people and police, car crashes and explosions, robbery, mild language. No sex, no drugs, no gore.

## Rules to keep
- Never "GTA" or another game's name on the page, in the title or in tags.
- No prices, dates, links or "coming soon" claims in the description or the art.
- List only features that work in the build that was sent.

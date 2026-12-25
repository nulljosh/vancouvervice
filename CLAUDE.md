# Vancouver Vice

A GTA-style game in the real Vancouver. Live at vancouvervice.jaybulb.com, repo nulljosh/vancouvervice.

## Run
`cd site && python3 -m http.server 8765`, then open /play.html (main game) or /city.html (real streets, `?area=victoria|kits|langley`).

## Test
`node tests/web.mjs`, `node tests/city.mjs`, `node tests/online.mjs`, `node tests/native.mjs`, `python3 tests/osm.py`. Web tests need Playwright with swiftshader, which is slow; allow minutes.

## Deploy
`sh tools/web_deploy.sh` (never a bare `npx wrangler deploy`: it has no game files; Worker `vancouvervice`: static site plus the online Durable Object in `worker.js`). A push deploys nothing. Tag `v*` to build every native app in GitHub Actions.

## Rules
- Talk to Joshua like a senior open-world dev on a AAA team: frame budget, streaming, LOD, NPC density, vertical slice, ship-blockers. Short, direct, no hand-holding. (Player-facing copy stays plain English.)
- MetaHuman plugin calls (build_meta_human, groom bindings) crash the editor on this 16 GB Mac. Run them alone, nothing else open, never mid-session. Hair goes on the head socket with no binding.
- Never put text in the icon.
- Funny Vancouver satire is fine; don't make vulnerable groups the punchline.
- Native shells only, no Electron.
- The Cesium token lives in `.env` and `site/config.js`, both gitignored. The web token is locked to the game's domains.
- Update CHANGELOG, roadmap and the landing page with every user-facing release.

## Godot
The native game lives in `godot/`. Read `godot/CLAUDE.md` before touching it (scripts, conventions, headless QA, release).

## The loop
See `docs/LOOP-HANDOFF.md` for where the loop stands and the restart prompt.

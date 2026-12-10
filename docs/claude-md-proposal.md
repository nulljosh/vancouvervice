# CLAUDE.md proposal

How our two CLAUDE.md files should be laid out, what they're missing, and how long they should be. Written 2026-12-09. Nothing here has been applied yet.

## What the guidance says

From Anthropic's Claude Code docs (memory and best practices pages):

- CLAUDE.md is loaded into every session, so every line costs a little attention on every task. Keep only what Claude can't work out from the code: the exact commands that check work, places where the code misleads, decisions that aren't in the repo, and anything corrected twice.
- Stay under 200 lines per file. Longer files lower adherence.
- The root file loads at launch. A subdirectory file like `godot/CLAUDE.md` loads on its own the first time Claude reads or edits a file in that folder, so the root doesn't need to tell Claude to read it.
- Files stack, they don't override. If two lines contradict, Claude may pick either. Don't repeat a rule in both files.
- Use headers and short bullets, not paragraphs.
- If a "never" rule keeps getting missed, adding IMPORTANT won't fix it. Make it a hook or a deny rule.
- Long reference material belongs in docs (or a skill), linked from CLAUDE.md, not pasted into it.

From game studio practice (the technical design doc and onboarding pack): a target spec with hard frame, memory and content budgets; an asset pipeline with per-asset limits; a definition of done and QA gates; a release checklist; code conventions; and a short, owned list of ship-blockers. Studios keep the living numbers in docs and the rules people must remember in the onboarding sheet. CLAUDE.md is our onboarding sheet.

## What goes where

| Kind of content | Home |
|---|---|
| Run, test, deploy commands for the whole repo | root `CLAUDE.md` |
| Repo rules that apply everywhere (icons, satire, native shells, secrets, changelog) | root `CLAUDE.md`, once |
| Godot commands, conventions, budgets, QA gates, release steps | `godot/CLAUDE.md` |
| Tour of every script and what each function does | `docs/tech/godot-architecture.md` |
| Area handoff internals (`_carry`, `x_*` metas, `_reload_to`) | `docs/tech/godot-architecture.md` or `docs/design/lower-mainland.md` |
| Benchmark history and measured numbers | `docs/tech/benchmark.md` (add a Godot table) |
| Per-asset recipes (Blender, decimate, rigging) | `docs/tech/assets.md` (add a Godot section) |
| Current ship-blockers and loop state | `docs/LOOP-HANDOFF.md` or `roadmap.md` (volatile, changes weekly) |
| MetaHuman and Unreal crash rules | `docs/tech/unreal.md` or a new `unreal/CLAUDE.md` |
| Talk-style preference | root `CLAUDE.md` is fine, or `CLAUDE.local.md` if it should stay out of the public repo |

## Proposed outline: root CLAUDE.md

Target: 25 lines. Hard cap 30.

1. One-line summary and where it's live.
2. Layout (3 lines): `site/` web game and Worker, `godot/` native game (own CLAUDE.md), `unreal/` Apple Silicon build, `apps/` native shells, `tools/` pipeline scripts.
3. Machines (2 lines): the iMac (8 GB, Radeon Pro 570, macOS 13) is the minimum spec and the Godot dev box. The Mac mini M4 runs Unreal and MetaHuman.
4. Run, Test, Deploy: keep as is. Add the ETA note that web tests take minutes.
5. Rules: icons, satire, native shells, Cesium token, talk style. Each said once.
6. Release (pointer): "Every user-facing release updates CHANGELOG, roadmap, the landing page and its badges." Engine-specific steps live in each engine's file.
7. State: one line pointing at `docs/LOOP-HANDOFF.md`.

Drop: "Read godot/CLAUDE.md before touching it" (it loads by itself). Move the MetaHuman line out.

## Proposed outline: godot/CLAUDE.md

Target: 60 lines. Hard cap 70.

1. **Shape** (3 lines). Godot 4.7, Mobile renderer, GL fallback, one `main.tscn`, everything built in code. Links to architecture, style, story.
2. **Scripts** (one line per file, about 18 lines). Name and job only. Function-level detail moves to `docs/tech/godot-architecture.md`. Must list every file, including `traffic.gd` and the shaders that are missing today.
3. **Conventions** (6 lines). Map coords and the conversion rule (`to_latlon`/`from_latlon` for any map but downtown), yaw rule, model facing, the explicit-type rule for Variants, flat layer offsets, QA save path.
4. **Performance budget** (6 lines). New section, see below.
5. **Assets** (5 lines). New section, see below.
6. **Test and QA gates** (8 lines). The headless command, `--demo` flags, the off-screen video command, `--import` after asset changes. Then the gate: what must be true before a change counts as done.
7. **Release checklist** (6 lines). Numbered, in order.
8. **Rules** (4 lines). Headless or off-screen only, one Godot at a time, re-sign edited .apps, Blender path.
9. **Known ship-blockers** (2 lines). A pointer to the live list, plus any blocker that is structural and won't change soon (for example "story missions run downtown only").

### Performance budget (proposed starting numbers)

Minimum spec is the iMac: 8 GB RAM, Radeon Pro 570 with 4 GB VRAM, macOS 13, Intel. These are starting numbers. Set them for real after one measured run on the iMac, then hold the line.

- Frame: 30 fps floor at 1280x720 on default settings, so 33.3 ms worst case. Aim for 16.7 ms (60 fps) on the street.
- CPU (headless `BENCH play frames`): mean under 8 ms, worst under 25 ms.
- Draw calls: under 1,500 per frame on the street, under 2,500 in the densest downtown view.
- Triangles on screen: under 1.5 million.
- Memory: game process under 2.5 GB RAM, so the 8 GB Mac stays usable. VRAM under 2 GB.
- Loading: boot to title under 20 s, area handoff under 6 s.
- A change that costs more than 1 ms on the street needs a line in `docs/tech/benchmark.md` saying why it was worth it.

Today's `BENCH` line prints whole-scene mesh and triangle totals from a headless run. That measures scripts and physics, not the GPU. To check the GPU budget, the off-screen windowed run should print `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME` and `RENDER_TOTAL_PRIMITIVES_IN_FRAME` at the same fixed spots and FAIL when over.

### Assets (proposed)

- Hero GLB under 4 MB, textures 2048 px max, one material where possible. Props under 300 KB and 12k triangles, textures 1024 px.
- No Draco. Weld before decimating.
- Run `--import` after adding or changing anything in `godot/assets`.
- Every new asset gets a row in `docs/tech/assets.md` with source and license.
- Likeness photos and source scans stay out of the repo.

### QA gate (proposed definition of done)

1. `--qa` prints `QA ALL PASS` (exit 0).
2. Each hero's `--demo` mission finishes.
3. `BENCH` numbers are inside the budget above.
4. The new feature has its own `check.call(ok, "what")`.
5. For anything visible: off-screen shots or video, with a note on what improved since the last one.

### Release checklist (proposed)

1. QA gate passes.
2. Bump the four version fields in `godot/export_presets.cfg`.
3. CHANGELOG entry.
4. Roadmap and landing page (version, badges).
5. Push a `v*` tag. Release workflow exports Mac, Windows, Linux and reruns QA.
6. Download the Mac zip and boot it once headless.

## Gaps in the current files

1. **No Godot performance budget.** Nothing says what frame time, draw calls, triangles or memory are acceptable on the 8 GB iMac. `docs/tech/benchmark.md` only covers the web build on the M4 in headless Chrome. `BENCH` prints numbers but nothing fails when they get worse.
2. **No QA gate or definition of done.** The test commands are there, but not what must pass before work is done or before a tag.
3. **Godot QA doesn't run on pull requests.** `.github/workflows/ci.yml` has no Godot job. Only `release.yml` runs the headless QA, so a broken build is found at tag time.
4. **Asset rules are web only.** `docs/tech/assets.md` sets limits for `site/` models. Nothing covers `godot/assets`, where `dad.glb` is 11 MB, `ben.glb` 4.9 MB and `dad_normal.png` 5 MB.
5. **Script list is stale and misfiled.** `traffic.gd` sits under "Test" instead of "Scripts". `foliage`, `ground`, `sharpen`, `sky` and `water` shaders aren't listed at all.
6. **Release steps are split and incomplete.** The root file says to update CHANGELOG, roadmap and landing page. The Godot file only says to bump versions and CHANGELOG, so a Godot-only session can miss the landing page and badges.
7. **Contradiction on memory.** Root says "this 16 GB Mac" (the MetaHuman rule, which is about the M4). The Godot file says "The target Mac has 8 GB". Name the machine each time.
8. **Duplicated rules.** Satire and "no text in icons" appear in both files. Both files load during Godot work, so the rule is read twice and the two copies can drift.
9. **No ship-blocker list.** The loop state is in `docs/LOOP-HANDOFF.md` but CLAUDE.md doesn't say which open issues block a release.
10. **Too much internal detail.** The area handoff section (`_carry`, `x_*` metas, `_reload_to`) and the bump and car-entry notes describe code Claude can read. They cost lines every session.
11. **Hard rules with no enforcement.** "Never pop a window" and "one Godot at a time" are the rules that hurt most when missed. If they keep slipping, a `PreToolUse` hook that blocks a Godot launch without `--headless` or an off-screen `--position` is the fix, not stronger wording.
12. **Long jobs with no ETA.** The 30-minute `--drive-to` run is listed without a warning to give an ETA or scope it down first.

## Target lengths

- Root `CLAUDE.md`: 25 lines (now 27). It loads in every session, including web and Unreal work, so it should hold only cross-repo facts.
- `godot/CLAUDE.md`: 60 lines (now 58). It gains budgets, assets, gates and a checklist (about 25 lines) and pays for them by moving the script internals and handoff details to `docs/tech/godot-architecture.md` (about 25 lines out).
- Together, a Godot session loads about 85 lines. That is well under Anthropic's 200-line ceiling, and it should stay there.

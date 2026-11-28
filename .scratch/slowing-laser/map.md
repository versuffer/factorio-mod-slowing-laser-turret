# Slowing Laser

Labels: wayfinder:map
Status: round 2 is complete — the specification was revised for the three changes the user sent the day the mod was built, and mod 0.2.0 was built, tested and installed (28.11.2026). Round 1 is complete: its specification was approved and mod 0.1.0 was built to it. A follow-up question from the user — showing the current slow in the turret's tooltip — is researched and awaits the user's decision. A second follow-up question — preferring enemies that are not slowed — is researched: not possible as asked. The same evening, mod 0.3.0 added the tooltip line and the slow coefficient setting (built, tested, confirmed in game). The re-aiming prototype is measured; whether to build the option is the user's open decision. Mod 0.4.0 added the target priority with locking and the per-turret switch (built, tested; the switch was cancelled after the user's in-game measurement; 0.4.1 has the priority always on; no decision is open). Mod 1.0.0 is prepared for the mod portal (zip built); the 1.0.0 load test and the package smoke test passed (29.11.2026); uploading to the portal and choosing a license are the user's steps.

## Destination

**Round 2:** the specification at `.scratch/slowing-laser/spec.md` revised for the three changes — range 1.5 times the regular laser's, the name "slowing laser turret" everywhere, slow progression with the Laser Weapons Damage research — and mod 0.2.0 built and tested to it.

**Round 1 (reached):** an approved, implementation-ready specification at `.scratch/slowing-laser/spec.md`: every design decision made, and the risky mechanics confirmed by throwaway prototypes, so that building the mod needs no further decisions. Building the mod itself was a separate effort and is done (`build.md`, `handoff.md`).

## Notes

- **The idea as it arrived** (the user's original request, translated from Russian; later decisions supersede the struck-through points):
  - A new laser type for the game: the slowing laser.
  - Deals 10% of the regular laser's damage (a setting from 0% to 100%, default 10%).
  - The laser's slow is a fixed amount: the more HP an enemy unit has, the less the laser slows it.
  - Slows movement speed and ~~attack speed~~ (attack speed dropped — see Decisions so far).
  - Cannot be placed on a space platform.
  - Maximum slow of a unit is 95%. Effects of several slowing lasers on one unit stack.
  - Beam colour: sky blue. Body colour: grey with a blue tint (winter).
  - Consumes as much electricity as the regular laser. Recipe is the same as the regular laser's.
  - Unlocked by its own research after the regular laser, costing ~~4×~~ as much (now 500 of each pack).
  - Must work with Space Age and without it.
  - Slow power: one slowing laser slows one ~~medium~~ big biter by 50%.
- **Domain**: a Factorio 2.1 mod (Lua; data stage + control stage) that must work with and without Space Age. Factorio 2.0 is not supported.
- **Primary sources on this machine**:
  - Vanilla data 2.1.25: `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data` (`base/`, `core/`, `quality/`, `space-age/`, `elevated-rails/`).
  - API docs 2.1.25: shipped with the game at `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/doc-html` (offline, fast); the same online at `https://lua-api.factorio.com/latest/` — classes under `classes/`, prototypes under `prototypes/`, concepts under `concepts/`. Pages are huge single-line HTML: strip tags and grep. `core/lua/` does not exist on this install (the mod loader is compiled into the binary); the changelog is `data/changelog.txt`.
  - Mirror: `https://raw.githubusercontent.com/wube/factorio-data/2.1.25/<path>` (GitHub's REST API is rate-limited here; use raw URLs).
- **Game**: Factorio 2.1.25 (Steam, mac-arm64). User data in `/Users/versuffer/Library/Application Support/factorio/`; mods in its `mods/` folder.
- **Skills**: grilling and domain-modeling by default; `research` for research tickets; `prototype` for prototype tickets. Vocabulary: `GLOSSARY.md` at the repo root.
- **Language**: the map and the tickets are written in English. The spec exists in two files: `spec.md` in Russian, which the user read and approved and which is authoritative, and `spec.en.md`, an English reference copy for builders. Conversation with the user is in Russian.
- **Handoff**: `handoff.md` in this folder is the starting point for the session that builds the mod — state, environment, working rules with the user, the list of this session's work to reuse, and a suggested build order. The recolouring script is kept at `prototypes/look/tools/recolor.py`.
- **Planning, with one exception**: tickets produce decisions. The spec (the destination) is the only deliverable; prototypes are throwaway and the mod is not built in this effort.
- **No git**: the repository is not under git. Research findings go to `.scratch/slowing-laser/research/<slug>.md` and prototypes to `.scratch/slowing-laser/prototypes/<slug>/` (linked into the game's `mods/` folder when they must be loaded) instead of throwaway branches.
- **Prototype shape**: a prototype here is a throwaway Factorio mod. Its mechanics are measured by a headless test that **the user runs by hand**; agents only build the mod and the command, then read the output the user pastes back. Whatever needs eyes (the look) the user checks in game; screenshots answer look questions.
- **Who launches the game**: the user first asked to run every test by hand, then told the parent agent to run the tests itself. Agents that build prototypes never launch the game; the parent session runs `prototypes/run-all.sh` and reads the logs. Whatever needs eyes (the look) the user checks in game.
- **Headless tests**: the game runs a bounded test without a window: `--test-scenario [mod/]name` loads a scenario until a script calls `script.finish_test(passed)`, `--test-ticks N` is the time limit, `--mod-directory PATH` isolates the mods folder. There is no `--headless` switch in 2.1.25. Recipe with citations: [What are the packaging rules for a 2.1 mod that is optional-dependent on Space Age?](issues/08-packaging-rules.md), section 6 of its findings. The game must be closed while a test runs.
- **Without Space Age** means two states, and the mod must work in both: no expansion owned at all, and the expansion owned with `space-age` switched off while `quality`, `elevated-rails` and `recycler` may stay on.
- **Facts learned by running the tests (2.1.25)**:
  - `script.on_tick` no longer exists: register with `script.on_event(defines.events.on_tick, handler)`.
  - The game's Lua has no `coroutine` and no `os`; a scenario cannot time itself — time whole runs from the shell.
  - `hidden` is an entity property, not a flag.
  - Units are commanded with `unit.commandable.set_command{ type = defines.command.go_to_location, … }`.
  - Chunks: `surface.request_to_generate_chunks(position, radius)` then `surface.force_generate_chunk_requests()`; radius 100 costs about 100 seconds, 50 is enough for a small test.
  - A mod missing from `mod-list.json` is switched on automatically: list the four Space Age mods explicitly as disabled for a run without Space Age.
  - Beam edits go in `beam.action.action_delivery.target_effects`.
  - Turrets ignore indestructible units; a turret shoots a demolisher's segment entities.
  - Units crawl smoothly up to 92% slow and stand still at 94–95%.
  - `unit.stickers` is nil when a unit has none; `commandable` is nil for segmented units; `LuaEntity::minable` is read-only.
  - To stop a turret by script write `disabled_by_script`: `active` is read-only, and a turret keeps firing at a target that turns indestructible after it was acquired (only indestructible units are never acquired).
  - A layer with `flags = {"mask"}` and `apply_runtime_tint = true` is painted in the force's colour (the user's tip): in a recoloured copy of an entity, drop those layers or the force colour covers the recolouring.
  - `--test-scenario` runs at full speed: thousands of ticks in seconds.
- **Subagent model**: the user wants subagents launched for this effort to run on GLM 5.3 Flash (`zai-glm/glm-5.3-flash`) — set while charting, after the first research agents on the default model ran too slowly.
- **Round 2 (28.11.2026, after the build)**: the user sent three changes to the built mod — range 1.5 times the regular laser's, the name "slowing laser turret", slow progression with Laser Weapons Damage. They were charted and built in one session by the user's choice ([charting round 2](issues/19-charting-round-2-decisions.md)), so this round overrides the planning-only rule: the map carries its own execution.
- **Git**: the "No git" note above describes round 1. Since the build the repository is under git: commit by steps, commit messages in English.
- **Vocabulary since round 2**: the turret is the *slowing laser turret*, and its slow power grows with the *slow progression*. Tickets 01–18 and the round-1 records keep the old name "slowing laser": they are history and are not rewritten.
- **Who launches the game** (unchanged): the session that drives the map, through `tests/run.sh`, and only while the user's game is closed. The user's game may be open while the files are edited; tests and the reinstall wait for it.
- **Addition 0.3.0 (28.11.2026, late)**: asked by the user: a tooltip line, a slow coefficient setting (startup, by the user's decision), a new visible name of the damage setting. Settings the user wants changeable are startup settings unless they say otherwise. Test scenarios ignore `mod-settings.json`: a startup setting is pinned for a headless run by the throwaway helper mod `tests/run.sh` writes (its `settings.lua` changes the default at the settings stage).
- **Correction**: `LuaEntity::shooting_target` is read/write for turrets in 2.1.25 — the earlier note understated it ("usable for polling, not needed"); see [the targeting ticket](issues/24-prioritise-not-slowed-enemies.md). The re-aiming prototype is done and measured — [Does a turret keep a target assigned by script, and can re-aiming emulate "prefer not slowed enemies"?](issues/26-priority-re-aiming-prototype.md).
- **Tooltip line and item description (28.11.2026, late)**: the user keeps the tooltip line where the game puts it; the item description carries the base slow power (fixed at load) while the placed turret's tooltip shows the live value.
- **Addition 0.4.0 (28.11.2026, late evening)**: the user's rule for targets — prefer enemies without an active slow and lock onto one — was prototyped (ticket 26) and built (ticket 27); a per-turret switch lives in the turret's window; the mod's cost stays far below 1% of a frame for a realistic turret count. Testing facts: no player exists in a test scenario; some events cannot be raised by script; `game.players` and its kin are userdata.
- **0.4.1 (29.11.2026)**: the turret window cannot host a mod widget (all four anchor positions outside the frame) — the user cancelled the GUI switch; a blueprint-selection crash of 0.4.0 (`pairs` on a lazy userdata dictionary) was found by the user and fixed by the removal. Lazy dictionaries are indexed, never iterated; handlers that cannot run headlessly are pcall-wrapped.
- **GitHub** (29.11.2026): the repository is published at `git@github.com:versuffer/factorio-mod-slowing-laser-turret.git` — remote `origin`, branch `main`; every step is committed and pushed. The whole history including everything under `.scratch/` is in the repository; the "No git" note above describes round 1 only.
- **Release 1.0.0 (29.11.2026)**: the version was set to 1.0.0; README, changelog and a new description were written for players with no mention of tests (the user's rule); `tools/package.sh` builds the portal zip from an allow-list into one top-level folder. Upload to the portal and the license are the user's steps.

## Decisions so far

<!-- the index: one line per decision, then zoom the link for the detail the ticket holds -->

- [Destination](issues/01-charting-round-1-decisions.md#destination): an approved, implementation-ready spec with the risky mechanics proven by throwaway prototypes; building the mod is a separate effort
- [Slow is movement-only](issues/01-charting-round-1-decisions.md#slow-is-movement-only): delivered like the Tesla turret's slow (a sticker); slowing attack speed is dropped
- [Any enemy unit is slowed](issues/01-charting-round-1-decisions.md#any-enemy-unit-is-slowed): biters, spitters, pentapods and modded units, by kind rather than by list; demolishers were excluded by a later decision
- [Slow model](issues/01-charting-round-1-decisions.md#slow-model): from max HP with quality; a contribution lives 1 s after its laser's last hit; contributions add up to the slow cap, 95% when decided and lowered to 90% later
- [Slow curve: how fast does slow fall with max HP?](issues/02-slow-curve-exponent.md): a plain inverse proportion; one laser slows a big biter (375 max HP) by 50%, so anything up to 197 max HP hits the cap with one laser
- [Demolishers cannot take stickers — drop them, or slow them another way?](issues/14-demolishers-cannot-take-stickers.md): not slowed — the slowing laser shoots them as the regular laser does (no damage, by their 100% laser resistance), but nothing is slowed; the sticker route cannot reach them and the curve would have given them under 1%
- [What does "without Space Age" mean?](issues/15-meaning-of-without-space-age.md): both — no expansion at all, and the expansion with `space-age` switched off; the mod must load and work in either
- [Factorio 2.1 only](issues/01-charting-round-1-decisions.md#factorio-21-only)
- [Graphics without new art](issues/01-charting-round-1-decisions.md#graphics-without-new-art): tinted vanilla beam, body, icon and indicator sticker — later changed: tinting alone cannot recolour the head or keep the beam bright, so the mod ships recoloured copies of the vanilla sprites
- [Everything else as for the regular laser](issues/01-charting-round-1-decisions.md#everything-else-as-for-the-regular-laser-except): damage share setting 0–100% (10% by default), same energy, recipe, range, rate, hull and circuits; no space platforms; own technology at 500 of each pack; English only
- [Not in v1](issues/01-charting-round-1-decisions.md#not-in-v1): tiers, slowing ammo for the player, a GUI, overhaul-mod compatibility work, mod portal
- [How do stickers apply, stack and expire on units in 2.1?](issues/03-sticker-mechanics.md): a sticker is a plain entity — attached with `surface.create_entity{target = …}`, refreshed by writing `time_to_live`, its strength fixed by its prototype; only `unit`, `character`, `car` and `spider-vehicle` prototypes take stickers, so demolishers (`segmented-unit`) are out of its reach; the engine's stacking behaviour is left to the prototype
- [Which beam hook reports turret and target on every hit, even with zero damage?](issues/04-beam-hit-hook.md): a `script` trigger effect in the shot, handled in `on_script_trigger_effect`; one trigger per shot; `on_entity_damaged` is out (no event on zero damage)
- [How is placement on space platforms forbidden in 2.1?](issues/05-platform-ban.md): `surface_conditions` on the entity, behind the `space_travel` feature flag; no collision-mask route exists; the item, recipe and technology need nothing
- [What vanilla values must the spec copy or derive from?](issues/06-vanilla-reference-values.md): the regular laser and every enemy's max HP pinned for 2.1.25; quality's max-HP multiplier is `1 + 0.3 × level`; the mod needs its own beam copy and must copy the turret after Space Age's data-updates
- [What are the packaging rules for a 2.1 mod that is optional-dependent on Space Age?](issues/08-packaging-rules.md): `factorio_version` 2.1 with an optional `? space-age` dependency; headless tests through `--test-scenario` and an isolated `--mod-directory`
- [Which fields recolour the beam, the turret body and the icon?](issues/07-recolor-fields.md): `tint` is valid on every beam, turret-body, sticker and icon layer; shadows and masks stay untinted; the mod needs its own beam copy; recommended tints are computed from sampled vanilla art, but only the look prototype can confirm them
- [What does a beam-delivered script effect report?](issues/16-beam-script-effect.md): measured — a `script` effect in the beam's own action fires once per shot with the turret as source and the hit unit as target, at zero damage, at full laser resistance and without Space Age; a demolisher is hit as one of its segment entities
- [Does sticker-based stacking slow behave as specified?](issues/09-sticker-stacking-prototype.md): measured — stickers slow every enemy unit by the stated share; different sticker types multiply, the same type does not stack, `time_to_live` refreshes; legendary units have more HP and the same speed; demolishers refuse stickers
- [Does an end-to-end slowing laser apply slow from real beam hits?](issues/10-end-to-end-prototype.md): measured — one turret gives a big biter exactly 50%; stacking, the 1 s lifetime after a turret's destruction, the 10% damage share, quality-scaled HP and the demolisher skip all hold, with and without Space Age, at a negligible cost
- [Units at the 95% cap stand still — keep the cap or lower it?](issues/17-cap-freezes-units.md): at 94–95% units stand still instead of crawling, so the cap is 90%
- [Slow indicator: keep the frost effect, change it or remove it?](issues/18-indicator-sticker.md): kept — the frost effect marks a slowed unit and disappears the moment the slow ends
- [Do the sky-blue beam and winter body look right?](issues/11-look-prototype.md): settled — recoloured copies of the vanilla sprites: the beam sky blue and as bright as the original, the head "winter" with every warm pixel recoloured, the frost indicator tinted sky blue
- [Write the spec draft](issues/12-write-spec-draft.md): written — `.scratch/slowing-laser/spec.md`, every decision and measurement in one place, nothing left open
- [Approve the spec](issues/13-approve-spec.md): approved as written on 28.11.2026 — round 1's destination is reached
- [Charting round 2: range, the name and slow progression](issues/19-charting-round-2-decisions.md): range = the regular laser's × 1.5, derived; "slowing laser turret" everywhere, internal names included, old saves not migrated; slow power = 187.5 × (1 + the force's laser damage bonus), cap 90%; built in the charting session, version 0.2.0
- [How does the control stage read a force's Laser Weapons Damage research?](issues/20-laser-damage-bonus-readout.md): the bonus is read with `LuaForce::get_ammo_damage_modifier("laser")` at each hit — one call, no cache; measured vanilla values; the infinite technology's `level` counts 7 + completions
- [Revise the spec for round 2](issues/21-revise-spec-round-2.md): both spec files revised — `spec.md` (Russian, authoritative) and `spec.en.md`
- [Build 0.2.0: the rename, range 36 and slow progression](issues/22-build-0-2-0.md): 0.2.0 — the rename everywhere, range 36, slow progression; all tests green; reinstalled under the new name
- [Can the turret's tooltip show the current slow?](issues/23-tooltip-current-slow.md): in principle yes — 2.1 has prototype and per-entity runtime tooltip fields (`custom_tooltip_fields`, `LuaEntity::set_tooltip_field`, needs base 2.1.7); the section it appears in and the look are for the user's eyes; built in 0.3.0 as the coefficient line `Slow <slow power> / max HP`; in game it shows in the status block, not in Effect
- [Can the turret be made to prefer enemies that are not slowed yet?](issues/24-prioritise-not-slowed-enemies.md): no as a real targeting rule — the 2.1 per-turret priority list holds enemy types, not unit states, and no script hook picks the unit a turret shoots; the vanilla type-priority GUI is what the turret copy can offer (unverified in game)
- [Build 0.3.0: the tooltip line, the slow coefficient setting and the damage setting's new name](issues/25-build-0-3-0.md): each turret's tooltip carries its slow power per max HP, refreshed with the research; the slow coefficient is a startup setting, 1 by default, 0.1–10; base >= 2.1.7; eleven headless runs green plus the whole mod set
- [Does a turret keep a target assigned by script, and can re-aiming emulate "prefer not slowed enemies"?](issues/26-priority-re-aiming-prototype.md): measured — an assigned in-range target is honoured at once and kept; an out-of-range one is dropped in 4–9 ticks without blocking; the turret re-targets by itself after the target dies; the candidate rule switches on the next tick and costs about 0.25 ms per tick for 50 turrets; it spreads the slow over the enemies in range (one turret holds one enemy continuously); the user then chose lock-and-prefer ([the build ticket](issues/27-build-priority-switch.md))
- [Build 0.4.0: the turret prefers enemies without an active slow and locks onto one](issues/27-build-priority-switch.md): per-turret rule (the nearest un-slowed enemy within 35 tiles, not locked by another turret, kept until it dies or leaves), no switch: a relative-GUI widget lands only outside the vanilla turret window (measured in game), so the priority is always on (0.4.1); 16 checks green in both Space Age states; +0.03 ms per tick for 50 turrets, worst case about 1.2 ms per poll tick

## Not yet specified

<!-- in-scope fog: can't be ticketed yet; graduates as the frontier advances -->

- Nothing. Every decision is taken; no in-game interface checks remain.

## Out of scope

<!-- work ruled beyond the destination; closed, never graduates -->

- Slowing attack speed — dropped by the user while charting: Factorio 2.1 has no native mechanism, and emulating it by reducing damage and swapping units for slowed clones were both rejected.
- Slowing demolishers — dropped by the user while charting: the slowing laser shoots them as the regular laser does, but they cannot take stickers and the curve would have given them under 1%, so they get no damage and no slow.
- Building mod 0.1.0 — a separate effort once the spec was approved (done; round 2 builds only its own three changes, see Notes).
- Migrating old saves to the renamed mod — ruled out with [the rename](issues/19-charting-round-2-decisions.md): the renamed mod is another mod to a save made with 0.1.0, and the mod had test saves only.
- Factorio 2.0 support.
- Slowing stationary enemies (worms), characters, vehicles, robots or asteroids.
- Tiers and separate upgrades of the turret (stronger variants, its own upgrade technologies), slowing ammunition for the player, a GUI. The slow progression through the vanilla Laser Weapons Damage research is in scope since [round 2](issues/19-charting-round-2-decisions.md).
- Special compatibility with overhaul mods; the generic rules only.
- Non-English locales; publishing to the mod portal.
- A per-turret switch in the turret's window — cancelled by the user after measuring that relative-GUI widgets land only outside the vanilla turret window ([the build ticket](issues/27-build-priority-switch.md)).

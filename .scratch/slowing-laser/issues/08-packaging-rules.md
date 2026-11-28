# What are the packaging rules for a 2.1 mod that is optional-dependent on Space Age?

Type: research
Status: resolved
Blocked by: —

## Question

The mod targets Factorio 2.1 only and must run with and without Space Age. What must the mod skeleton declare, and how can it be load-tested on this machine?

To find, with exact 2.1 facts:

- `info.json`: the `factorio_version` value for 2.1, the `dependencies` syntax for an optional Space Age dependency, and whether a minimum `base` version should be declared.
- Mod folder and naming rules (mod name, internal prototype names), and the English locale file layout in 2.1.
- How to load-test a mod headlessly with the local Steam install (`factorio --headless`), and where a development mod must sit so the game finds it.

## Answer

Full findings with every citation: [`../research/packaging-rules.md`](../research/packaging-rules.md). Sources: the API docs shipped with the game (`factorio.app/Contents/doc-html/auxiliary/mod-structure.html`, `data-lifecycle.html`, `changelog-format.html`; version 2.1.25, same text as lua-api.factorio.com/latest), the shipped `data/*/info.json` and locale files, string literals of the game binary (the mod loader is native code — there is no `core/lua/`), `factorio-current.log`, and one run of `factorio --help`. Wiki and mod portal are used only where marked secondary.

### Verified

- **`factorio_version` is `"2.1"`.** Format `"number.number"`; the major version is the first two numbers of the release; one major version per mod, and the field must be updated for a newer one (`mod-structure.html#factorio_version`). Every versioned bundled mod declares `"2.1"` (`quality/info.json:11`, `space-age/info.json:15`).
- **Optional Space Age dependency: `"? space-age"`** (`"? space-age >= 2.1.0"` is equally valid). Grammar `"<prefix> name <operator> <version>"`; prefixes `!` incompatible, `?` optional, `+` recommended, `(?)` hidden optional, `~` no effect on load order, none = hard (`mod-structure.html#Dependency`); the loader's pattern is `^(?:(\?|\(\?\)|!|~|\+) *)?(.+?)(?: *([<>]=?|=) *([0-9.]+))?$` (binary, `src/Data/ModDependency.cpp`). An optional dependency puts the mod after Space Age when present (`data-lifecycle.html#data-lifecycle`; confirmed in the log: `FactorySearch`, `science-tab`, `ArmouredBiters` with `? space-age` load after `space-age`, line 124).
- **`base` must be listed** once `dependencies` is given (default `["base"]` is replaced); every bundled mod pins `"base >= 2.1.0"`. **No `*_required` flag** may be set: each requires owning the expansion (`mod-structure.html#quality_required`; `core/locale/en/core.cfg:290`).
- **Folder:** `{mod-name}` or `{mod-name}_{version}` directly in `~/Library/Application Support/factorio/mods/` (or a zip `{mod-name}_{version}.zip`), checked case-sensitively by the loader (`mod-structure.html#mod-folder-and-file-structure`; binary `ModManager.cpp`). A symlink to a project folder works: `mods/space-power-transmitter` is one, and the game loads it (`factorio-current.log:66, 246, 554`). The mod must be `"enabled": true` in `mods/mod-list.json`.
- **Names:** mod name — the game takes ≤ 100 characters, the portal alphanumerics/dashes/underscores, 4–49 (`mod-structure.html#name`). Prototype names — alphanumerics, dashes, underscores, ≤ 200 characters (`PrototypeBase.html#name`); unique per type, and a clash is silent because `data:extend` ends with `t[e.name] = e` and its duplicate checks are off (`core/lualib/dataloader.lua:36-44`, `data-duplicate-checker.lua:1-5`) → prefix every prototype and setting with the mod name. Suggested mod name: `slowing-laser`.
- **English locale:** `locale/en/<any name>.cfg`, `[section]` then `key=value`, UTF-8 without BOM, no tabs or trailing spaces (none of the 1,342 shipped `.cfg` files has a BOM; `base/locale/en/base.cfg` is the model). Sections: `[entity-name]`, `[entity-description]`, `[item-name]`, `[recipe-name]`, `[technology-name]`, `[technology-description]`, `[mod-name]`, `[mod-description]`, `[mod-setting-name]`, `[mod-setting-description]`.
- **There is no `--headless` in 2.1.25** (absent from `--help` and from the binary). Headless comes from `--start-server FILE`, `--test-scenario`/`--test-save` (+ `--test-ticks N`, exit code 0/1), `--create FILE` (data stage) and `--dump-data` ("… and exits"). `--mod-directory PATH` takes an isolated mods folder holding a hand-written `mod-list.json` with Space Age enabled or disabled — the "with" and "without" runs — exactly as the user's other project already does (`factorio-mod-space-power-transmitter/tests/run.sh:57-115`).

### Not verified

- **The exact minimum `base` version.** It depends on tickets 03–07; the skeleton uses `"base >= 2.1.0"` and the spec should raise it, justified by a `data/changelog.txt` line.
- **The load-test itself was not executed** (the game was run only once, with `--help`); the recipe in section 6.4 of the findings is derived from documentation, binary strings and the existing scripts.
- Whether `--create` and `--dump-data` open a window on macOS and whether `--create` ends by itself (documented only by the user's scripts); whether the game must be closed first; the default of "Automatically enable new mods".
- Whether `quality` also needs to be an optional dependency (a separate mod in 2.1; depends on the slow-model tickets).
- Three pointers in the ticket do not exist on this install: `core/lua/`, `base/changelog.txt` and `space-age/changelog.txt`, and `--headless`.

## Verified by running

The load-test recipe works on this machine (2.1.25): `--test-scenario` with `--mod-directory` on a temporary folder, a symlink named after the mod and a hand-written `mod-list.json` load the data stage and run the scenario headlessly and at full speed. Corrections to the findings above:

- A mod absent from `mod-list.json` is switched on automatically: the four Space Age mods must be listed with `enabled: false` for a run without them.
- The game's Lua has neither `os` nor `coroutine`.
- `script.on_tick` does not exist in 2.1: register with `script.on_event(defines.events.on_tick, handler)`.

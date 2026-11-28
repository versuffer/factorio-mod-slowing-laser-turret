# Packaging rules for a Factorio 2.1 mod that optionally depends on Space Age

Ticket: `.scratch/slowing-laser/issues/08-packaging-rules.md` · Researched 2026-11-28 · Game: Factorio 2.1.25 (build 88022, mac-arm64, Steam, Space Age build)

Paths used in citations:

- `DATA` = `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data`
- `DOCS` = `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/doc-html` — the game ships its own copy of the API docs, "Version 2.1.25" (`DOCS/index.html`). The same pages are online at `https://lua-api.factorio.com/latest/`; the online text agrees with the shipped copy for the sections quoted here.
- `BIN` = `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio` — a fat binary (x86_64 + arm64). `[BIN]` cites a string literal embedded in it; reproduce with `strings -n 6 "$BIN" | grep -F '<literal>'` (two hits: one per slice).
- `USER` = `/Users/versuffer/Library/Application Support/factorio` (the game's write-data directory)
- `[LOG]` = `USER/factorio-current.log`, a normal GUI start of 2026-11-27. The game rotates this file at its next start (it becomes `factorio-previous.log`), so line numbers refer to that session's log.
- `[HELP]` = the output of `factorio --help`, run once on 2026-11-28 (exit code 0, usage text only, logs untouched). The same strings are in the binary's option table, so they can be re-read without running the game.
- `[SPT]` = the user's other project, `/Users/versuffer/Projects/factorio-mod-space-power-transmitter/` — a 2.1 mod that is loaded from this machine's mods folder through a symlink. Used only as precedent for what has worked here; it is not Factorio documentation.

Source labels: **P** = first-party (shipped game files, shipped docs, game binary, the game's own log), **S** = secondary (official wiki, mod portal), **X** = precedent (the user's existing scripts), **R** = my recommendation, derived from the cited facts.

## Coverage of the ticket's question

| The ticket asks | Status |
| --- | --- |
| `factorio_version` value for 2.1 | **Verified**: `"2.1"` (section 1.2) |
| Dependencies syntax for an optional Space Age dependency | **Verified**: `"? space-age"` (section 1.3) |
| Whether a minimum `base` version should be declared | **Facts verified** (default, pinning, how to find a feature's first version); **the exact minimum is not determined** — it depends on tickets 03–07 (section 1.4) |
| Mod folder and naming rules, mod name, internal prototype names | **Verified** (section 2); the proposed names are recommendations, not tested |
| English locale file layout in 2.1 | **Verified** (section 3) |
| `factorio --headless` | **No such option exists in 2.1.25** (section 6.2) |
| Which options run headlessly | **Verified** for `--start-server` and the `--test-*` options; `--create` and `--dump-data` are documented only as "create a new map" and "… and exits". Whether they open a window on macOS is **not verified** |
| Where a development mod must sit | **Verified** (section 2.1) |
| The load-test itself | **Not executed.** The recipe in section 6.4 is derived from documentation, binary strings and the user's existing scripts |

## Answer in short

1. `info.json` declares `"factorio_version": "2.1"` and lists its dependencies explicitly, because an explicit list replaces the default `["base"]`: `"base >= 2.1.x"` as a hard requirement and `"? space-age"` as the optional one. The optional form is what makes the mod load after Space Age when it is present and load alone when it is not. **The exact `x` is not determined yet** (section 1.4).
2. The mod folder is named exactly `{mod-name}` (or `{mod-name}_{version}`) and sits in `USER/mods/`; a symlink to a project folder works and is already in use on this machine. The mod must be `"enabled": true` in `mods/mod-list.json`.
3. English strings go in `locale/en/<any name>.cfg` as `[section]` / `key=value` pairs, UTF-8 without BOM.
4. There is no `--headless` switch in 2.1.25. Headless mode comes from choosing a server or test option: `--create FILE` (data stage), `--start-server FILE` (control stage), `--test-scenario`/`--test-save` with `--test-ticks`. An isolated mods folder passed with `--mod-directory` holds a hand-written `mod-list.json` with Space Age enabled or disabled, which gives the "with" and "without" runs without touching the user's real mods folder.

## 0. How this was established, and what the ticket assumed that is not so

I read the shipped data and docs, the binary's strings, the user data folder and the log, the wiki and the mod portal API. The game itself was run exactly once, with `--help` (see `[HELP]`). No mod was created, installed or loaded, so **the load-test recipe in section 6 has not been executed**; it is assembled from documentation, binary strings and the user's existing scripts.

Three of the ticket's pointers do not match what is installed:

| The ticket says | What is there |
| --- | --- |
| "the mod-loading code in `core/lua/`" | There is no `core/lua/`. `DATA/core/lualib/` exists (25 files) but none of them mentions `info.json`, `factorio_version`, `dependencies` or `mod-list`. The mod loader is native code: the binary embeds the source paths `src/Data/Mod.cpp`, `src/Data/ModDependency.cpp`, `src/Data/ModManager.cpp`. **[P]** |
| "`base/changelog.txt`, `space-age/changelog.txt`" | Neither exists. No mod folder contains a changelog (`find DATA -iname 'changelog*'` gives two hits, both at the top level): `DATA/changelog.txt` and `DATA/changelog-switch.txt`. **[P]** |
| "`factorio --headless`" | 2.1.25 has no `--headless` option: it is absent from `[HELP]`, from the binary's option table, and there is no standalone `headless` string in the binary at all. Headless mode is implied by other options (section 6.2). **[P]** |

## 1. `info.json`

### 1.1 Fields

The page is `DOCS/auxiliary/mod-structure.html` (online: `auxiliary/mod-structure.html`), field anchors `#name`, `#version`, and so on. **[P]**

| Field | Status | Rule | Source |
| --- | --- | --- | --- |
| `name` | mandatory | Internal name. The game accepts any text up to 100 characters; the mod portal accepts only alphanumerics, dashes and underscores, and only names longer than 3 and shorter than 50 characters. The folder or zip name must contain it. | `mod-structure.html#name`; `DATA/core/locale/en/core.cfg:287` ("maximum mod name length is __2__ characters") |
| `version` | mandatory | `"number.number.number"`, each number 0–65535. | `mod-structure.html#version`; `[BIN]` `Mod %s version %s not matching pattern "Major.Middle.Minor".` |
| `title` | mandatory | Rejected above 100 characters; overridable through the `mod-name` locale category. | `mod-structure.html#title`; `core.cfg:288` |
| `author` | mandatory | No restrictions. | `mod-structure.html#author` |
| `factorio_version` | effectively mandatory | See 1.2. Defaults to `"0.12"` when absent. | `mod-structure.html#factorio_version` |
| `dependencies` | optional | Array of strings; defaults to `["base"]`; an empty array means no dependencies. | `mod-structure.html#dependencies` |
| `contact`, `homepage`, `description` | optional | `description` is the only description shown in the in-game mod browser. | `mod-structure.html#contact`, `#homepage`, `#description` |

The binary's version pattern is `([0-9]+)\.([0-9]+)(?:\.([0-9]+))?` (`[BIN]`, next to the message above): the third number is optional for the parser, but the documented format and the error text both ask for three. Use three. **[P]**

### 1.2 `factorio_version` is `"2.1"`

- The field is `"number.number"`. A "major version" is the first two numbers of a release's version string. "A factorio_version of "2.0" indicates support for all releases under that major version, and no other major releases. Even if a mod would otherwise work on a newer major release, this field needs to be updated to explicitly mark it as compatible." A third number makes the mod portal reject the mod. — `mod-structure.html#factorio_version` **[P]**
- By that rule `"2.1"` covers every 2.1.x release (2.1.0 through 2.1.25 and later) and nothing else; a `"2.0"` mod is not marked compatible with 2.1.
- The versioned mods shipped with 2.1.25 declare exactly that: `"factorio_version": "2.1"` in `DATA/quality/info.json:11`, `DATA/space-age/info.json:15`, `DATA/elevated-rails/info.json:11`, `DATA/recycler/info.json:10`. `DATA/base/info.json` and `DATA/core/info.json` carry no `factorio_version` (and `core` no version); the loader treats them specially (`[BIN]`: `Cannot load base mod version %s with game version %s.`). **[P]**
- What a mismatch looks like: `core.cfg:5169` `factorio-version-incompatible=Incompatible Factorio version (current: __1__, required: __2__)` and `core.cfg:3896` `incompatible-factorio-version=Incompatible with current version of the game`. The game's changelog confirms mods get "disabled due to an invalid factorio_version" (`DATA/changelog.txt:14841`, 0.14.4). **[P]**
- Observed on this machine, as circumstantial support: of the 233 mod zips in `USER/mods`, 208 declare `2.1` and 25 declare `2.0`; every one of the 25 `2.0` mods is disabled in `mod-list.json`, and all 60 mods that loaded `data.lua` in the last session declare `2.1`. This does not prove the game refuses a `2.0` mod; the documented rule above is the source. **[P, circumstantial]**
- Mod portal (secondary, and publishing is out of scope): the portal's API serves 6,882 mods for `version=2.1` (`https://mods.factorio.com/api/mods?version=2.1&page_size=3&sort=top`, 2026-11-28); the parameter is `version`, not `factorio_version`. **[S]**

### 1.3 Dependencies

Documented grammar (`mod-structure.html#dependencies`, `#Dependency`): each entry is a string `"<prefix> internal-mod-name <equality-operator> <version>"`. "If this mod depends on another, the other mod will load first." **[P]**

The loader's own grammar (`[BIN]`, `src/Data/ModDependency.cpp`):

- Error text: `Mod %s dependency %s not matching pattern "[?|(?)|!|~|+] ModName [ModVersion specifier]".`
- Pattern: `^(?:(\?|\(\?\)|!|~|\+) *)?(.+?)(?: *([<>]=?|=) *([0-9.]+))?$` — an optional prefix followed by optional spaces, the mod name, then optionally an operator (`<`, `<=`, `>`, `>=`, `=`) and a version made of digits and dots. By the pattern, spaces between the parts are optional: installed mods write both `"? space-age"` and `"?space-age"`, and both load.

| Prefix | Meaning (`mod-structure.html#Dependency`) | Seen in |
| --- | --- | --- |
| *(none)* | hard requirement | `DATA/space-age/info.json:8`: `"base >= 2.1.0"` |
| `?` | optional dependency | 22 installed mods: `"? space-age"` |
| `(?)` | hidden optional dependency | `alien-biomes`: `"(?) space-age >= 2.1.0"`; `all-seeing-satellite`: `"(?) space-age >= 2.1.11"` |
| `+` | recommended dependency | `DATA/space-age/info.json:8`: `"+ quality >= 2.1.0"` |
| `~` | a dependency that does not affect load order | 3 entries among the installed mods |
| `!` | incompatibility | 91 entries among the installed mods |

Rules that matter here:

- "Incompatibility does not support versions; if incompatibility is used, version is ignored. If a version is used for an optional dependency, the mod is considered incompatible (and disabled) if the dependency is present but does not fulfill the version requirement." — `mod-structure.html#Dependency` **[P]**
- A recommended dependency is not required: the loader logs `Recommended dependency %s ignored: not available.` (`[BIN]`, `src/ModPortal/ModDependencyResolver.cpp`). **[P]**
- Failure texts (`DATA/core/locale/en/core.cfg:5158-5172`, section `[gui-mod-load-error]`): `dependency-missing=Missing required dependency __1__`, `dependency-not-satisfied=Dependency __1__ is not satisfied (active: __2__)`, `dependency-incompatible=Incompatible with __1__`, `circular-dependencies=Circular dependencies detected`. **[P]**

Load order. "The game gives all active mods an order that takes into account their dependencies first and their internal names second. … the depth of each mod's dependency chain is taken into account first … For mods with identical chain depths, the natural sort order of their internal names then determines the definitive ordering." — `DOCS/auxiliary/data-lifecycle.html#data-lifecycle` (online: `auxiliary/data-lifecycle.html`). The order is the same in every round (all `settings.lua`, then all `settings-updates.lua`, …; likewise for the three `data*.lua` files) — `data-lifecycle.html#game-startup`. **[P]**

The last session's log shows the optional prefixes do move a mod after Space Age (`[LOG]`, `data.lua` round):

- `space-age` loaded at line 124 (2.190 s). After it came mods whose names sort before "space-age" and that depend on `base` plus only optional dependencies: `FactorySearch` (`? space-age`; line 237), `science-tab`, `advanced-centrifuge` (both `? space-age`), `ArmouredBiters` (`? space-age`, `? alien-biomes`; line 255), `alien-biomes` (`(?) space-age >= 2.1.0`), `AncientDrill` (`+ space-age >= 2.1.0`).
- Before it came mods that sort after "space-age" by name but have no Space Age dependency and a shorter chain: `train-log`, `valves-lib`, `visible-pollutants` (lines 112–114).
- Bundled order in that round: `core` (85) → `base` (86) → `elevated-rails` (96) → `recycler` (108) → `quality` (119) → `space-age` (124).

So an optional dependency (`?`, `(?)` or `+`) is enough to make the mod load after Space Age; the name of the mod does not matter. **[P, one session]**

For this mod: `"? space-age"`. The internal name is `space-age` (`DATA/space-age/info.json:2`). Writing `"? space-age >= 2.1.0"` is equally valid; it adds nothing once `base` is pinned, because the bundled mods share one version (all four read `"version": "2.1.25"` at line 3 of their `info.json`, and the log shows the same versions at lines 86, 96, 108, 119, 124). **[P + R]**

### 1.4 Minimum `base` version — facts, and what is not decided

Facts:

- With no `dependencies` key the default is `["base"]` with no version. An explicit array replaces the default, so `base` has to be listed in it to pin a version. — `mod-structure.html#dependencies` **[P]**
- Every versioned bundled mod pins `"base >= 2.1.0"`: `DATA/quality/info.json:8`, `DATA/space-age/info.json:8`, `DATA/elevated-rails/info.json:8`, `DATA/recycler/info.json:8`. **[P]**
- Installed 2.1 mods pin the lowest version that has what they use, for example `"base >= 2.1.7"`, `"base >= 2.1.20"`, `"base >= 2.1.22"` (read from the zips in `USER/mods`). The user's own mod declares `"base >= 2.1.22"` and `"space-age >= 2.1.22"`. **[X]**
- A hard dependency on the wrong version stops the mod from loading (`dependency-not-satisfied`, `core.cfg:5171`). **[P]**
- The method for finding a feature's first version is the game's changelog, `DATA/changelog.txt`: its sections are headed `Version: 2.1.x` with a date (lines 2, 95, 131, 150, …), and additions are listed per version. Example: line 100 (2.1.24, 27. 10. 2026) "Added --test-save, --test-scenario, --test-ticks and --test-arg command line options." **[P]**

**Not determined:** the lowest 2.1.x that has everything the slowing laser uses. It depends on which prototypes, properties and events tickets 03, 04, 05, 06 and 07 settle (sticker, beam hook, surface conditions, recolor fields), and none of them is resolved yet. I did not guess it.

Recommendation for the skeleton: `"base >= 2.1.0"` now (the bundled mods' own floor, valid for any 2.1 game), raised to the real minimum in the spec once those tickets resolve, with the number justified by a `DATA/changelog.txt` line. **[R]**

### 1.5 Do not set the `*_required` flags

`quality_required`, `rail_bridges_required`, `spoiling_required`, `freezing_required`, `segmented_units_required`, `expansion_shaders_required`, `expansion_required` and `space_travel_required` each "Enable the feature flag for …, requiring ownership of the Space Age expansion" (`mod-structure.html#quality_required` and the sections after it). A mod that sets one cannot be used by a player without the expansion: the message is `core.cfg:290` `mod-requires-space-age=Mod __1__ requires Space Age expansion.` (the binary builds the key from `mod-requires-` plus the flag name). All four bundled Space Age mods set `"expansion_required": true` (`DATA/quality/info.json:9`, `DATA/space-age/info.json:9`, `DATA/elevated-rails/info.json:9`, `DATA/recycler/info.json:9`). A mod that must run without Space Age sets none of these. **[P + R]**

### 1.6 Skeleton `info.json` (derived)

```json
{
  "name": "slowing-laser",
  "version": "0.1.0",
  "title": "Slowing Laser",
  "author": "versuffer",
  "description": "A laser turret that trades damage for slowing enemy units.",
  "factorio_version": "2.1",
  "dependencies": ["base >= 2.1.0", "? space-age"]
}
```

Every line follows a cited rule (1.1–1.5); the name and the wording are placeholders for the spec. `versuffer` is the author name the user's other mod declares (`[SPT] space-power-transmitter/info.json:5`). **[R]**

## 2. Folder and names

### 2.1 Where the mod sits and how it is named

- "The mod must either be in a folder, or in a folder inside a zip file. The mod folder (no zip file) must either be named in the pattern of `{mod-name}_{version-number}` or just `{mod-name}` … The mod zip must be named in the pattern of `{mod-name}_{version-number}` … When using a zip file for the mod, the folder inside the zip file does not have any naming restrictions" — `mod-structure.html#mod-folder-and-file-structure`. **[P]**
- The loader enforces it, case-sensitively (`[BIN]`, `src/Data/ModManager.cpp`): `Directory name of mod %s doesn't match the expected %s or %s_%s (case sensitive!)` and `Filename of mod %s doesn't match the expected %s_%s%s (case sensitive!)`. **[P]**
- Two copies of one mod: `Found duplicate mod %s, using folder version (%s).` / `Found duplicate mod %s, using highest version (%s).` (`[BIN]`). By the message, an unpacked folder is preferred over a zip of the same mod. **[P; reading of a message, not a run]**
- Default location: the `mods` folder of the write-data directory (`USER/mods`). `[LOG]` line 7: `Write data path: /Users/versuffer/Library/Application Support/factorio`; `USER/config/config.ini:4-6` (`[path]` … `write-data=__PATH__system-write-data__`). The wiki agrees: "Mods `./mods`", macOS `~/Library/Application Support/factorio` (`https://wiki.factorio.com/Application_directory#User_Data_directory`). `--mod-directory PATH` overrides it (`[HELP]` line 11; `DATA/changelog.txt:15189`, 0.13.10: "Added --mod-directory: Specifies which mod directory to use"). **[P, S]**
- A symlink works. `USER/mods/space-power-transmitter` is a symlink (made 2026-10-18) to `/Users/versuffer/Projects/factorio-mod-space-power-transmitter/space-power-transmitter`, a plain folder named after the mod, with `info.json`, `changelog.txt`, `control.lua`, `data.lua`, `settings.lua`, `locale/`, `prototypes/`, `graphics/`, `thumbnail.png`. The game loaded it: `[LOG]` lines 66 (`Loading mod settings space-power-transmitter 1.3.0 (settings.lua)`), 246 (`Loading mod space-power-transmitter 1.3.0 (data.lua)`), 554 (`Checksum of space-power-transmitter: 3221279284`), 683 (`Checksum for script __space-power-transmitter__/control.lua: 612434648`). This is the layout the map already plans for prototypes ("linked into the game's `mods/` folder"). **[P, one install]**
- Enabling: `USER/mods/mod-list.json` lists every mod with an `enabled` flag; the symlinked mod is at lines 1052–1053 (`"name": "space-power-transmitter", "enabled": true`). The five bundled mods are at lines 6–29, all enabled. The game has a setting "Automatically enable new mods" (`core.cfg:3744`, key `enable-new-mods` in the binary's `src/GlobalContext.cpp` strings); its default is **not determinable** from this install (the key is absent from the user's `config.ini`), and a third-party copy of Wube's sample config says `true`. Do not rely on it; write `mod-list.json` explicitly for tests. **[P; default unknown]**

### 2.2 Files the game reads

From `mod-structure.html#files` and `#subfolders` (all optional except `info.json`): **[P]**

| File or folder | Purpose |
| --- | --- |
| `info.json` | "The only mandatory file." |
| `changelog.txt` | Version history for the in-game mod browser; strict format (section 4). |
| `thumbnail.png` | "Ideally a 144x144px image file." |
| `settings.lua`, `settings-updates.lua`, `settings-final-fixes.lua` | Mod setting prototypes (the settings stage). |
| `data.lua`, `data-updates.lua`, `data-final-fixes.lua` | Prototypes (the data stage). |
| `control.lua` | Runtime scripting (the control stage). |
| `locale/<language code>/` | "at least one `*.cfg` file" per language (section 3). |
| `migrations/` | "either .lua or .json files"; sorted by mod order, then file name; all JSON before any Lua; run once per save; "When adding a mod to an existing save, all migration scripts for that mod will be run." (`DOCS/auxiliary/migrations.html`). Vanilla names them `2.0.0.json`, `2.0.0.lua` (`DATA/base/migrations/`). |
| `scenarios/`, `campaigns/`, `tutorials/` | Custom scenarios, campaigns, tutorials. |

Stages (`data-lifecycle.html#game-startup`, `#settings-stage`, `#prototype-stage`, `#save-startup`): settings stage → data stage → main menu; the control stage starts when a save is created or loaded. "During the prototype stage, the game provides a special global settings variable which is populated with all the startup mod settings that were loaded at the end of the settings stage." (`data-lifecycle.html#prototype-stage`). **[P]**

### 2.3 Mod name

Rule (1.1): the game accepts anything up to 100 characters; the portal accepts alphanumerics, dashes and underscores, 4–49 characters. The folder name must contain the mod name, so file-system rules apply too, and the name is used in resource paths of the form `__<mod-name>__/path` (`[LOG]` line 683; `[BIN]`: `Path %s not matching the resource path pattern: __source__/path`, `Path %s does not match any enabled mod.`). **[P]**

Recommendation: `slowing-laser` — lowercase with a dash, like every bundled mod (`base`, `space-age`, `elevated-rails`), 13 characters, the glossary's term. The portal has no mod of that name today (`https://mods.factorio.com/api/mods/slowing-laser` returned 404 on 2026-11-28); informational only, since publishing is out of scope. **[R, S]**

### 2.4 Internal prototype names

- "`name :: string` — Unique textual identification of the prototype. May only contain alphanumeric characters, dashes and underscores. May not exceed a length of 200 characters." — `DOCS/prototypes/PrototypeBase.html#name`. **[P]**
- Uniqueness is per type, and a clash is silent. `data:extend` stores each prototype at `data.raw[type][name]`: `DATA/core/lualib/dataloader.lua:36-44` creates the per-type table and ends with `t[e.name] = e`. The two guards it calls are compiled out (`DATA/core/lualib/data-duplicate-checker.lua:1-5`: `CHECK_DUPLICATES = false`, `CHECK_OVERWRITES = false`). A later definition with the same type and name therefore replaces the earlier one without an error. **[P]**
- Vanilla reuses one name across types: the key `laser-turret` appears under `[entity-name]` (`DATA/base/locale/en/base.cfg:127`), `[item-name]` (657), `[technology-name]` (873) and `[technology-description]` (1004). **[P]**
- Setting names are shared by all mods: "The name of the settings prototype should be unique to avoid mod conflicts since the mod settings are global across all mods. Because of that it is recommened to prefix mod settings with your mod name" (`https://wiki.factorio.com/Tutorial:Mod_settings#The_name_property`). **[S]**

Recommendation: give every prototype the mod's own name as its base — entity, item, recipe and technology `slowing-laser` (vanilla's pattern), the sticker `slowing-laser-sticker` (vanilla: `tesla-turret-slow`, `tesla-turret-stun`, `DATA/space-age/locale/en/space-age.cfg:127-128`), the setting `slowing-laser-damage-share`. Nothing of this collides with a vanilla name. Final names belong to the spec. **[R]**

## 3. English locale

- Layout: `locale/en/*.cfg` inside the mod folder — `mod-structure.html#subfolders`. Vanilla names the file after the mod: `DATA/base/locale/en/base.cfg`, `DATA/space-age/locale/en/space-age.cfg`, `DATA/quality/locale/en/quality.cfg`, `DATA/elevated-rails/locale/en/elevated-rails.cfg`, `DATA/recycler/locale/en/recycler.cfg`. Any `.cfg` name is accepted (the wiki's example is `locale/en/locale.cfg`, `https://wiki.factorio.com/Tutorial:Mod_settings#Locale`). **[P, S]**
- Format: a section header in brackets, then `key=value` lines (`base.cfg:3-4`: `[autoplace-control-names]` / `enemy-base=Enemy bases`). The key is the prototype's name; a missing key is shown as `Unknown key: "item-name.iron-plate"` (`https://wiki.factorio.com/Tutorial:Localisation#Localising_simple_strings`; `[BIN]` has `Unknown key: "%s"`). **[P, S]**
- Encoding, measured on the shipped files: `base.cfg` decodes as UTF-8, has no BOM (first bytes are `parameter-x=Para`), 0 CR bytes, 0 tab characters, 0 lines with trailing whitespace, 3 lines with non-ASCII characters (`²` at 1454, `×` at 1460). None of the 1,342 shipped `locale/**/*.cfg` files starts with a BOM. **[P]**
- Escapes: `\n` for a line break (`base.cfg:1620`), parameters `__1__`, `__2__` (`base.cfg:1454`). **[P, S]**
- Sections this mod needs, all present in vanilla: `[entity-name]` (`base.cfg:95`), `[entity-description]` (43), `[item-name]` (614), `[item-description]` (570), `[recipe-name]` (810), `[recipe-description]` (`space-age.cfg:515`), `[technology-name]` (828), `[technology-description]` (945), `[mod-name]` (1390), `[mod-description]` (1393), and for the setting `[mod-setting-name]` and `[mod-setting-description]` (wiki, `Tutorial:Mod_settings#Locale`). `[mod-name]` and `[mod-description]` are keyed by the mod's internal name (`base.cfg:1390-1394`: `base=Base mod`), and they override `title` and `description` from `info.json`. **[P, S]**

So: `slowing-laser/locale/en/slowing-laser.cfg`, UTF-8 without BOM, LF line endings, no tabs, no trailing spaces. **[R]**

## 4. `changelog.txt`

Rules from `DOCS/auxiliary/mod-structure.html` → `DOCS/auxiliary/changelog-format.html` (anchors `#formatting-rules`, `#version-section-start`, `#version`, `#date`, `#category`, `#entry`): **[P]**

- The file sits in the root of the mod folder. Parsing errors go to the log.
- A version section starts with a line of **exactly 99 dashes**; the next line must follow at once and be `Version: number.number.number` (not `0.0.0`; each version once). `Date: …` is optional, once per section.
- A category line starts with exactly two spaces and ends with a colon. An entry starts with exactly four spaces, a dash and a space; continuation lines with six spaces.
- No tabs, no trailing spaces. No duplicate entries in one category.

The game's own changelog is a conforming example: `DATA/changelog.txt:1-5` —

```
---------------------------------------------------------------------------------------------------
Version: 2.1.25
Date: 16. 11. 2026
  Minor Features:
    - Added depleted mining drill filter to deconstruction planner.
```

Vanilla also tags entries by mod in plain text, for example `[space-age] Added build sounds …` (`DATA/changelog.txt:8`); the parser treats it as part of the entry. The file is optional for a development mod (`mod-structure.html#files`), and the portal shows it as plain text (`changelog-format`, first paragraph). **[P]**

## 5. Telling "with Space Age" from "without" in each stage

| Stage | What is available | Source |
| --- | --- | --- |
| settings, data | `mods`: "a mapping of mod name to mod version for all enabled mods … It can be used to adjust a mod's functionality depending on which other mods are active alongside it." → `mods["space-age"]` | `data-lifecycle.html#game-startup` (the paragraph applies to both stages); `DOCS/index-prototype.html` ("mods :: Mods: A dictionary of active mods and their versions") |
| data | `feature_flags`, and `settings` (the startup setting values) | `DOCS/index-prototype.html` |
| control | `script.active_mods`: "A dictionary listing the names of all currently active mods and mapping them to their version." → `script.active_mods["space-age"]` | `DOCS/classes/LuaBootstrap.html#active_mods` |
| control | `script.feature_flags`: `expansion`, `quality`, `rail_bridges`, `space_travel`, `spoiling`, `freezing`, `segmented_units`, `expansion_shaders` | `DOCS/classes/LuaBootstrap.html#feature_flags` |
| control | `settings.startup`, `settings.global` | `DOCS/classes/LuaSettings.html#startup`, `#global` |

A fact for whoever defines "without Space Age": in 2.1 Space Age is four mods, each with `"expansion_required": true` — `space-age`, `quality`, `elevated-rails`, `recycler` (`DATA/quality/info.json:9`, `DATA/space-age/info.json:9`, `DATA/elevated-rails/info.json:9`, `DATA/recycler/info.json:9`) — and `space-age` depends on the other three (`DATA/space-age/info.json:8`). So "without" can mean (A) no expansion owned: none of the four can run, or (B) expansion owned, `space-age` disabled: `quality`, `elevated-rails`, `recycler` may stay on. This machine owns the expansion (`[LOG]` line 1: `… steam, space-age`; line 25: `FeatureFlag: expansion, expansion-shaders, freezing, quality, rail-bridges, segmented-units, space-travel, spoiling`), so only (B) can be load-tested here as such; (A) can only be approximated by disabling all four. Which meaning the spec needs is the map's open question, not this ticket's. **[P]**

## 6. Load-testing headlessly on this machine

### 6.1 The binary

`[LOG]` line 4 shows the path the game itself reports: `/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/MacOS/factorio`. Paths with spaces need quoting. **[P]**

### 6.2 There is no `--headless`; headless comes from the option you pick

- `[HELP]` (214 lines) has no `--headless` line; the word appears only inside two descriptions (lines 85 and 88). The binary's option table has no such entry and no standalone `headless` string exists in it. The wiki's command-line page reproduces the same table. **[P, S]**
- The game's changelog defines the term: "Only works with a headless server, i.e. one launched through the --start-server option." (`DATA/changelog.txt:17039`, 0.12.0). The wiki: "`--start-server SAVE` — Will start a Headless (Dedicated) server, with no GUI." (`https://wiki.factorio.com/Command_line_parameters#Multiplayer`). **[P, S]**

Options that matter (`[HELP]` line numbers in brackets):

| Option | What `[HELP]` says | Use for the skeleton |
| --- | --- | --- |
| `--create FILE` [23] | "create a new map" | Runs the settings and data stages, then writes a save. |
| `--start-server FILE` [76] | "start a multiplayer server" | Headless; runs the control stage until stopped. |
| `--test-scenario [MOD/]NAME` [87–94] | "load the specified scenario headless with a player and run it until a script calls script.finish_test(passed). Exits with 0 if the test passed, 1 if it failed or there was an error." | Bounded control-stage test with a pass/fail exit code. Added in 2.1.24 (`DATA/changelog.txt:100`). |
| `--test-save FILE` [95] | "like --test-scenario, but loads a save" | Same, on a save. |
| `--test-ticks N` [96–98] | "exit with 0 after this many ticks if the test hasn't finished before" | Time limit for the two above. |
| `--mod-directory PATH` [11] | "Mod directory to use" | Isolated mods folder. |
| `--server-settings FILE` [201] | "Path to file with server settings. See data/server-settings.example.json" | The user's scripts always pass one; whether `--start-server` requires it today was not checked. |
| `--dump-data` [124–125] | "dumps data.raw as JSON to the script output folder and exits." | Data-stage check with a browsable result. It has run on this machine: `USER/script-output/data-raw-dump.json` (28 MB) and `mod-settings-dump.json`, both dated 2026-11-03 20:18. |
| `--dump-prototype-locale` [128–130] | "dumps all prototypes name and description … to the script output folder and exits." | Checks that locale keys are found. |
| `--check-unused-prototype-data` [12–14] | "Print a warning for all prototype values that were not accessed." | Catches misspelled property names. |
| `--no-log-rotation` [10], `--config PATH` [9], `--disable-audio` [186] | "don't rotate log file"; "config file to use"; "Disable audio. Mainly for faster startup during development." | Keep the user's log intact; isolate the run; speed it up. |

Constraints embedded in the binary (`[BIN]`): `--until-tick requires --load-game`; `--load-game`, `--host`, `--host-interactive`, `--load-scenario` and `--benchmark-graphics` are refused "in headless mode"; `--instrument-mod cannot be used with servers`; `--enable-unsafe-lua-debug-api cannot be used with servers`. **[P]**

`script.finish_test` and `script.test_arg` are documented in `DOCS/classes/LuaBootstrap.html#finish_test` and `#test_arg`. **[P]**

### 6.3 What has worked here (precedent, not documentation)

`[SPT] tests/run.sh` and `tests/loadtest.sh` run this game build from a terminal:

- A temporary mods folder that contains only symlinks to the mods under test plus a hand-written `mod-list.json` that lists the five bundled mods and the test mods as enabled (`run.sh:57-71`). The bundled mods are not copied into that folder; they are found from the game's data folder.
- The data stage: `"$FACTORIO" --create "$WORK/test.zip" --mod-directory "$WORK/mods" > "$WORK/create.log" 2>&1` (`run.sh:115`), run in the foreground; the script goes on when the process returns and fails on a non-zero exit or on "error while" lines in the output. The script's README calls this step "validates the data stage".
- The control stage: `"$FACTORIO" --start-server "$map" --server-settings "$WORK/server-settings.json" --mod-directory "$moddir" > "$out.log" 2>&1 &`, then `sleep N; kill -TERM $pid` (`run.sh:88-98`). The driver mod's `log()` lines end up in the captured output.
- A minimal `server-settings.json` (`run.sh:73-81`): `name`, `description`, `visibility` (public and lan false), `require_user_verification: false`, `allow_commands: "true"`, `auto_pause: false`.
- The scripts refuse to run while another Factorio process exists, with the comment "Factorio holds an exclusive lock on its application-support directory" (`run.sh:109-114`, `loadtest.sh:32-33`). I found no first-party statement of such a lock; treat it as the user's experience.

`tests/README.md` records measured results from these runs (dated 2026-10-24), so the recipe did produce data. The temporary artifacts are gone; I could not read a `create.log`. **[X]**

### 6.4 Recipe for the slowing-laser skeleton (not yet executed)

Derived from 6.2 and 6.3. Paths under `$WORK` are a scratch folder; nothing in `USER` is written except the game's own log.

1. Folder: a project folder named `slowing-laser/` with `info.json`, `locale/en/slowing-laser.cfg` and whatever stage files exist. In the scratch mods folder, link it as `$WORK/mods/slowing-laser`.
2. `$WORK/mods/mod-list.json`, twice — once per configuration:

   ```json
   { "mods": [
     { "name": "base", "enabled": true },
     { "name": "elevated-rails", "enabled": true },
     { "name": "quality", "enabled": true },
     { "name": "recycler", "enabled": true },
     { "name": "space-age", "enabled": true },
     { "name": "slowing-laser", "enabled": true }
   ] }
   ```

   For the "without Space Age" run set `"enabled": false` on `space-age` (configuration B of section 5; for the approximation of A, on all four). `elevated-rails`, `quality` and `recycler` do not depend on `space-age` (`DATA/*/info.json:8`), so they may stay enabled. **[P + X]**
3. Data stage: `factorio --create "$WORK/test-with.zip" --mod-directory "$WORK/mods" --no-log-rotation > "$WORK/create-with.log" 2>&1`; then the same for the other `mod-list.json`. Pass criteria: exit code 0; the output contains `Loading mod settings slowing-laser <version> (settings.lua)`, `Loading mod slowing-laser <version> (data.lua)` and `Checksum of slowing-laser: <number>` (the forms at `[LOG]` lines 66, 246, 554). **[P]**
4. Control stage: `factorio --start-server "$WORK/test-with.zip" --server-settings "$WORK/server-settings.json" --mod-directory "$WORK/mods" > "$WORK/run-with.log" 2>&1 &`, wait, `kill -TERM`. Look for `Checksum for script __slowing-laser__/control.lua: <number>` (`[LOG]` line 683) and the mod's own `log()` lines. Once the mod has a test scenario in `scenarios/<name>/control.lua`, `--test-scenario slowing-laser/<name> --test-ticks N` gives a run that stops by itself with exit code 0 or 1. **[P + X]**
5. Failure texts to grep for: `Failed to load mod "__1__": __2__` (`core.cfg:154`), the `[gui-mod-load-error]` keys (`core.cfg:5158-5172`), and from the binary: `Mod %s dependency %s not matching pattern …`, `Directory name of mod %s doesn't match the expected …`, `Error while loading %s prototype "%s" (%s): %s` (`src/Data/PrototypeLoader.cpp`), `No loader found for "%s". "%s" is not a valid prototype type.` **[P]**

Not known, to settle at first use: whether `--create` and `--dump-data` show a window or a Dock icon on macOS (the sources only say `--start-server` and the `--test-*` options are headless); whether the game must be closed first (section 6.3); whether a startup with all four expansion mods disabled behaves like an install without the expansion. **Unknown**

## 7. What this machine has

- `USER/mods`: 238 entries — 233 zips, two `*.zip.bak` files, `mod-list.json`, `mod-settings.dat`, and one symlinked development folder (`space-power-transmitter`). No unpacked mod folders besides the symlink. **[P]**
- Zips by declared version: 208 for `2.1`, 25 for `2.0` (all 25 disabled). Loaded in the last session with a `data.lua`: 60 mods, all `2.1`. **[P]**
- Installed 2.1 mods in the same area as the slowing laser: `TwoMoreTurrets` 4.3.0 and `ArmouredBiters` 2.1.0 (enabled, loaded; `ArmouredBiters` uses `"? space-age"`), `smart-enemy-ai`, `enemy-alert`, `bullet-trails`, `flib` 0.17.2 (enabled), `Extended-Laser-Turrets` 2.0.2 (disabled). Relevant when a prototype is shown in the user's real game, not for an isolated load-test. **[P]**
- The symlinked dev mod's `info.json` (`[SPT] space-power-transmitter/info.json:1-13`) is a working local example of the 2.1 layout: `"factorio_version": "2.1"`, `"space_travel_required": true`, `"dependencies": ["base >= 2.1.22", "space-age >= 2.1.22"]` — a hard dependency, which is what the slowing laser must not have. **[P]**

## 8. Not determined from sources

1. The minimum `base` version (1.4) — waits for tickets 03–07.
2. Whether `quality` must also be an optional dependency. It is a separate mod in 2.1; it is needed only if the mod's data-stage code has to run after `quality` or touch quality prototypes. Depends on the slow-model tickets.
3. The default of "Automatically enable new mods" (2.1).
4. Whether the game on this Mac opens a window for `--create` and `--dump-data` (6.4), and whether `--create` ends by itself (documented only by the user's scripts).
5. Whether a second game instance may run while the GUI is open (6.3).
6. A direct observation of a `2.0`-declared mod being refused by 2.1.25; the refusal is documented and the GUI text exists, but no such mod is enabled here to show it in a log.
7. How versions are compared beyond the documented "first two numbers are the major version" — the comparison itself is compiled code I could not read.
8. The load-test recipe (6.4) was not executed.

## 9. Source index

First-party, shipped with the game (`DATA`, `DOCS`):

- `DOCS/auxiliary/mod-structure.html` — `#mod-folder-and-file-structure`, `#files`, `#subfolders`, `#info.json`, `#name`, `#version`, `#title`, `#author`, `#factorio_version`, `#dependencies`, `#Dependency`, `#quality_required` and the following flag sections, `#migrates_from` (file lines 2, 9, 18)
- `DOCS/auxiliary/data-lifecycle.html` — `#data-lifecycle`, `#game-startup`, `#settings-stage`, `#prototype-stage`, `#save-startup`
- `DOCS/auxiliary/changelog-format.html`; `DOCS/auxiliary/migrations.html`
- `DOCS/index-prototype.html` (main global objects of the data stage)
- `DOCS/prototypes/PrototypeBase.html#name`
- `DOCS/classes/LuaBootstrap.html` — `#active_mods`, `#feature_flags`, `#finish_test`, `#test_arg`; `DOCS/classes/LuaSettings.html#startup`
- `DATA/base/info.json`, `DATA/core/info.json`, `DATA/quality/info.json`, `DATA/space-age/info.json`, `DATA/elevated-rails/info.json`, `DATA/recycler/info.json`
- `DATA/core/lualib/dataloader.lua:1-46`; `DATA/core/lualib/data-duplicate-checker.lua:1-5`
- `DATA/core/locale/en/core.cfg` — lines 150–154, 287–290, 3744, 3889–3899, 5158–5172
- `DATA/base/locale/en/base.cfg` — lines 1–4, 43, 95, 570, 614, 810, 828, 945, 127, 657, 873, 1004, 1390–1394, 1454, 1460, 1620
- `DATA/space-age/locale/en/space-age.cfg` — lines 127–128, 515, 850–854
- `DATA/changelog.txt` — lines 1–5, 8, 100, 14612, 14841, 15136, 15189, 17039
- `DATA/base/migrations/` (file names)
- `BIN` string literals, with their embedded source paths (`src/Data/Mod.cpp`, `ModDependency.cpp`, `ModManager.cpp`, `PrototypeLoader.cpp`, `src/ModPortal/ModDependencyResolver.cpp`, `src/GlobalContext.cpp`)
- `[HELP]`: `factorio --help`, 2026-11-28

First-party, this install: `[LOG]` lines 1, 4, 7, 8, 25, 66, 85, 86, 96, 108, 112–114, 119, 124, 237, 246, 255, 554, 683; `USER/config/config.ini:1-11`; `USER/mods/mod-list.json:6-29, 1052-1053`; `USER/mods/space-power-transmitter` (symlink); `USER/script-output/data-raw-dump.json`, `mod-settings-dump.json`.

Secondary (official wiki, official portal): `https://wiki.factorio.com/Command_line_parameters`; `https://wiki.factorio.com/Application_directory#User_Data_directory`; `https://wiki.factorio.com/Tutorial:Mod_settings` (`#Location`, `#Creation`, `#The_name_property`, `#The_setting_type_property`, `#Reading_settings`, `#Locale`); `https://wiki.factorio.com/Tutorial:Localisation` (`#File_format`, `#Localising_simple_strings`); `https://mods.factorio.com/api/mods?version=2.1&page_size=3&sort=top`; `https://mods.factorio.com/api/mods/slowing-laser` (404).

Precedent: `[SPT] space-power-transmitter/info.json`, `[SPT] tests/run.sh` (lines 38, 57–71, 73–81, 88–98, 109–115), `[SPT] tests/loadtest.sh` (lines 32–33, 116–141), `[SPT] tests/README.md`.

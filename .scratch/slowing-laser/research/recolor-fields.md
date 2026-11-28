# Recolour fields: beam, turret body, icon, sticker

Ticket: [`../issues/07-recolor-fields.md`](../issues/07-recolor-fields.md) (type: research)
Data version: Factorio 2.1.25, local install. Every data path below is relative to
`/Users/versuffer/Library/Application Support/Steam/steamapps/common/Factorio/factorio.app/Contents/data`;
every doc page is relative to `.../factorio.app/Contents/doc-html` (the 2.1.25 docs shipped with the game).

Status: the research is complete. The only thing it cannot settle is the final in-game look, which the
map routes through the look prototype (see [Not verified](#not-verified--limits)).

## Coverage

| Source | Lines read |
|---|---|
| `base/prototypes/entity/beams.lua` | all (1–485) |
| `space-age/prototypes/entity/beams.lua` | all (1–358) |
| `base/prototypes/entity/turrets.lua` | 180–304 (the seven `laser_turret_*` helpers, 184–287) and 560–819 (laser-turret entity 590–735) |
| `space-age/prototypes/entity/turrets.lua` | 783–795 (`tesla-turret-slow`); whole-file greps for `tint`/`sprite_load` |
| `base/prototypes/item.lua` | 4618–4635 |
| `base/prototypes/technology.lua` | 3464–3479 |
| `base/prototypes/item-tints.lua` | all (1–11) |
| `base/prototypes/entity/entities.lua` | 8345–8374 |
| `core/lualib/util.lua` | 684–723 |
| API docs (`doc-html`) | 15 pages stripped and read: `prototypes/{BeamPrototype,ElectricTurretPrototype,TurretPrototype,StickerPrototype,AnimationPrototype}.html`, `types/{SpriteParameters,Sprite,Animation,Animation4Way,RotatedAnimation,RotatedAnimation8Way,AnimationParameters,SpriteSheet,BeamGraphicsSet,BeamAnimationSet,TurretGraphicsSet,TurretBaseVisualisation,IconData,Color}.html`, `concepts/Color.html` |
| Images | 24 vanilla PNGs sampled with a PIL script (method in [§5](#5-colour-values-and-recommended-tints)) |

plus whole-tree greps over every data `.lua`: `append_base_electric_beam_graphics`, `laser-beam-no-sound`,
`[^_]tint\s*=` (space-age turrets), `sprite_load` (util), and greps over all `doc-html` pages for
`multiplied` / `apply_runtime_tint` prose.

Image sampling method: PIL 13.0.0, script kept outside the repo
(`/private/var/folders/vx/yj9n6dy966l8h4vwlhd__l_h0000gn/T/opencode/sample_colors.py`).
Per image: `solid` = pixels with alpha ≥ 200, `faint` = alpha ≥ 16, `bright core` = top luminance quartile
of the solid pixels. Values are 8-bit sRGB read straight from the files; averages are per-channel means
over those pixels.

Every statement below is one of:

- **Verified** — read directly in a file cited by path and line (data) or on a doc page cited by page + anchor.
- **Inferred** — a conclusion drawn from verified lines (Lua scoping, arithmetic on measured values, or a
  data-stage recommendation); not observed in the running game.

## Summary — the ticket's five bullets, answered

1. **Beam.** The vanilla laser beam is rebuilt from sprites by hand (`make_laser_beam`); the tint-capable
   generic helper is `append_base_electric_beam_graphics`. Every beam graphics member (`start`, `ending`,
   `head`, `tail`, `body[i]`, `ground.*`) is an `Animation` / `AnimationVariations`
   ([§6](#6-api-documentation-2125-doc-html)) and accepts `tint`. In the laser beam the colourable layers
   are the *red* `laser-body.png`/`laser-end.png`; the light and ground layers are *white* sprites and the
   tint alone gives them their hue ([§1](#1-beam), [§5](#5-colour-values-and-recommended-tints)).
2. **Turret body.** The electric-turret `graphics_set` (type `TurretGraphicsSet`) holds five
   `RotatedAnimation8Way` animations plus `base_visualisation.animation` (`Animation4Way`); every layer of
   every one accepts `tint`. The seven vanilla `laser_turret_*` helpers accept no tint parameter, so a
   recoloured body means copying them (or the assembled tables) and adding `tint` per layer — tint the body
   layers, leave the shadow layers (`draw_as_shadow = true`, black pixels) and the mask layers
   (`apply_runtime_tint = true`, recoloured at runtime) alone ([§2](#2-turret-body)).
3. **Icon.** The tinted icon form is `IconData`: `tint :: Color` — "The tint to apply to the icon" — used
   via `icons = { { icon = …, tint = … } }` on the entity, the item and the technology alike
   ([§3](#3-icon)).
4. **Sticker.** `StickerPrototype.animation` is an `Animation` and accepts `tint`; the vanilla
   `slowdown-sticker` carries `tint = {1.000, 0.663, 0.000, 0.694}` over a near-white sprite, so a sky-blue
   indicator is the same table with the RGB channels replaced (keep the alpha)
   ([§4](#4-sticker-indicator)).
5. **Values.** Measured base-art RGB plus recommended sky-blue / winter grey-blue tints with the
   arithmetic shown ([§5](#5-colour-values-and-recommended-tints)).

## 1. Beam

### 1.1 `laser-beam`: no helper, no tint (verified)

`make_laser_beam(sound)` (`base/prototypes/entity/beams.lua:3-186`) builds the whole `graphics_set` by hand. Only `make_laser_beam(true)` is passed to `data:extend` (`beams.lua:188-192`), producing `laser-beam` (name set at `beams.lua:181`). The `else` branch names a `laser-beam-no-sound` (`beams.lua:183`), but it is not created in this file (see [§7](#7-supporting-details)).

Structure and keys, all under `graphics_set`:

| Path | Sprite file (`__base__/graphics/entity/laser-turret/`) | Keys set in vanilla | `tint` |
|---|---|---|---|
| `beam.head.layers[1]` | `laser-body.png` | `flags`, `line_length = 8`, `width = 64`, `height = 12`, `frame_count = 8`, `scale = 0.5`, `animation_speed = 0.5`, `blend_mode = "additive"` (`beams.lua:36-46`) | none |
| `beam.head.layers[2]` | `laser-body-light.png` | `draw_as_light = true`, `flags = {"light"}`, `line_length = 8`, `width = 64`, `height = 12`, `frame_count = 8`, `scale = 0.5`, `animation_speed = 0.5` (`beams.lua:47-57`) | none |
| `beam.tail.layers[1]` | `laser-end.png` | `flags`, `width = 110`, `height = 62`, `frame_count = 8`, `shift = util.by_pixel(11.5, 1)`, `scale = 0.5`, `animation_speed = 0.5`, `blend_mode = "additive"` (`beams.lua:64-74`) | none |
| `beam.tail.layers[2]` | `laser-end-light.png` | `draw_as_light = true`, `flags = {"light"}`, `width = 110`, `height = 62`, `frame_count = 8`, `shift = util.by_pixel(11.5, 1)`, `scale = 0.5`, `animation_speed = 0.5` (`beams.lua:75-85`) | none |
| `beam.body[1].layers[1]` | `laser-body.png` | same keys as `beam.head.layers[1]` (`beams.lua:93-103`) | none |
| `beam.body[1].layers[2]` | `laser-body-light.png` | same keys as `beam.head.layers[2]` (`beams.lua:104-114`) | none |
| `ground.head` | `laser-ground-light-head.png` | `draw_as_light = true`, `flags = {"light"}`, `line_length = 1`, `width = 256`, `height = 256`, `repeat_count = 8`, `scale = 0.5`, `shift = util.by_pixel(-32, 0)`, `animation_speed = 0.5` (`beams.lua:123-136`) | `{0.5, 0.05, 0.05}` (`beams.lua:135`) |
| `ground.tail` | `laser-ground-light-tail.png` | same, `shift = util.by_pixel(32, 0)` (`beams.lua:137-150`) | `{0.5, 0.05, 0.05}` (`beams.lua:149`) |
| `ground.body` | `laser-ground-light-body.png` | same, `width = 64`, `height = 256` (`beams.lua:151-163`) | `{0.5, 0.05, 0.05}` (`beams.lua:162`) |

Shape notes (verified):

- `head` and `tail` are single sprites with a `layers` array; `body` is an array with one element that has a `layers` array (`beams.lua:32-117`).
- `laser-beam` has no `start` or `ending` keys, unlike the electric beam (see 1.2).
- `"additive"` is the value of the file-level local `laser_beam_blend_mode` (`beams.lua:1`).

### 1.2 `append_base_electric_beam_graphics`: the tint-capable helper (verified)

Signature: `append_base_electric_beam_graphics(beam_table, blend_mode, beam_flags, beam_tint, light_tint)` (`beams.lua:197`). It is a global function (no `local`), as are the Tesla helpers in 1.3.

Defaults it falls back to: `beam_non_light_flags = { "trilinear-filtering" }` and `beam_blend_mode = "additive-soft"` (`beams.lua:194-195`).

It assigns `beam_table.graphics_set.beam` and `beam_table.graphics_set.ground` wholesale (`beams.lua:200`, `beams.lua:324`) on top of `beam_table.graphics_set or {}` (`beams.lua:198`), and returns `beam_table` (`beams.lua:369`).

Sprite files are in `__base__/graphics/entity/beam/`. Every beam sprite has `draw_as_glow = true` and `flags = beam_flags or beam_non_light_flags`.

| Path | Sprite file | Other keys | `tint` |
|---|---|---|---|
| `beam.start` | `tileable-beam-START.png` | `line_length = 4`, `width = 94`, `height = 66`, `frame_count = 16`, `shift = {0.53125, 0}`, `scale = 0.5` (`beams.lua:202-214`) | `beam_tint` (`beams.lua:212`) |
| `beam.ending` | `tileable-beam-END.png` | `line_length = 4`, `width = 91`, `height = 93`, `frame_count = 16`, `shift = {-0.078125, -0.046875}`, `scale = 0.5` (`beams.lua:216-228`) | `beam_tint` (`beams.lua:226`) |
| `beam.head` | `beam-head.png` | `line_length = 16`, `width = 45 - 7`, `height = 39`, `frame_count = 16`, `shift = util.by_pixel(-7/2, 0)`, `blend_mode = blend_mode or "additive-soft"` (`beams.lua:230-242`) | `beam_tint` (`beams.lua:240`) |
| `beam.tail` | `beam-tail.png` | `line_length = 16`, `width = 45 - 6`, `height = 39`, `frame_count = 16`, `shift = util.by_pixel(6/2, 0)`, `blend_mode = blend_mode or "additive-soft"` (`beams.lua:244-256`) | `beam_tint` (`beams.lua:254`) |
| `beam.body[1]` | `beam-body-1.png` | `line_length = 16`, `width = 32`, `height = 39`, `frame_count = 16`, `blend_mode = blend_mode or "additive-soft"` (`beams.lua:260-270`) | `beam_tint` (`beams.lua:268`) |
| `beam.body[2]` … `beam.body[6]` | `beam-body-2.png` … `beam-body-6.png` | same keys as `body[1]` (`beams.lua:271-320`) | none |
| `ground.head` | `__base__/graphics/entity/laser-turret/laser-ground-light-head.png` | `draw_as_light = true`, `flags = {"light"}`, `line_length = 1`, `width = 256`, `height = 256`, `repeat_count = 16`, `scale = 0.5`, `shift = util.by_pixel(-32, 0)`, `animation_speed = 0.5` (`beams.lua:326-339`) | hard-coded `{0.05, 0.5, 0.5}` (`beams.lua:338`) |
| `ground.tail` | `laser-ground-light-tail.png` | same, `shift = util.by_pixel(32, 0)` (`beams.lua:340-353`) | hard-coded `{0.05, 0.5, 0.5}` (`beams.lua:352`) |
| `ground.body` | `laser-ground-light-body.png` | same, `width = 64`, `height = 256` (`beams.lua:354-366`) | hard-coded `{0.05, 0.5, 0.5}` (`beams.lua:365`) |

What the parameters do and do not reach (verified):

- `beam_tint` is used at exactly five places: `beams.lua:212`, `226`, `240`, `254`, `268`.
- `light_tint` appears in the data only in the parameter lists of the three helpers (`base/.../beams.lua:197`, `space-age/.../beams.lua:55`, `160`); it is never read.
- `blend_mode` reaches `head`, `tail` and `body[1..6]`; `start` and `ending` get no `blend_mode`.

Its only live caller is `make_electric_beam(name, sound, damage)` (`beams.lua:372-407`), which passes `nil, nil` for the two tints (`beams.lua:406`) and creates `electric-beam` and `electric-beam-no-sound` (`beams.lua:410-414`). The second call site, `beams.lua:459`, is inside the commented-out `make_lightning_beam` block `--[[ … ]]` (`beams.lua:416-485`) — re-verified this session by reading the block boundaries. No other file calls the helper (whole-tree grep, see [§7](#7-supporting-details)).

### 1.3 Tesla beams (verified)

`make_tesla_electric_beam_graphics(blend_mode, beam_flags, beam_tint, light_tint, base_graphics_set)` (`space-age/prototypes/entity/beams.lua:55-158`) does not call the base helper; it re-declares the same `ground` block with the same hard-coded `{0.05, 0.5, 0.5}` (`space-age/.../beams.lua:128`, `141`, `154`). It starts from `base_graphics_set or {}` (`space-age/.../beams.lua:56`) and returns the table (`157`).

File-level locals: `beam_blend_mode = "additive"` (`space-age/.../beams.lua:1`), `beam_non_light_flags = { "trilinear-filtering"}` (`2`).

| Path | Source | `tint` |
|---|---|---|
| `beam.start` | `util.sprite_load("__space-age__/graphics/entity/beam/tesla-beam-START", {…})`, `frame_count = 20`, `draw_as_glow = true`, `animation_speed = 0.5`, `scale = 0.5` (`space-age/.../beams.lua:61-69`) | `beam_tint` (`66`) |
| `beam.ending` | `tesla-beam-END`, same keys (`71-79`) | `beam_tint` (`76`) |
| `beam.head` | `tesla-head`, plus `blend_mode = blend_mode or beam_blend_mode` (`81-90`) | `beam_tint` (`88`) |
| `beam.tail` | `tesla-tail`, same (`92-101`) | `beam_tint` (`99`) |
| `beam.body[1..6]` | `{layers = get_beam_sprite('1' … '6')}` (`103-111`) | set inside `get_beam_sprite`, see below |

`get_beam_sprite(token)` (`space-age/.../beams.lua:5-28`) returns two sprites: `tesla-body-<token>` (`frame_count = 20`, `repeat_count = 4`) and `lightning-loop-<token>` (`frame_count = 80`); both get `draw_as_glow = true`, `animation_speed = 0.5`, `scale = 0.5`, `tint = beam_tint` (`15`, `24`) and `blend_mode = blend_mode or beam_blend_mode` (`16`, `25`). `get_chain_sprite(token)` (`30-53`) has the same shape for the chain beam.

Vanilla passes no tint: `make_tesla_beam` calls the helper with `beam_blend_mode, beam_non_light_flags, nil, nil` and the base graphics set `{desired_segment_length = 1, randomize_animation_per_segment = true}` (`space-age/.../beams.lua:290-294`); `make_tesla_beam_chain` likewise (`339-343`). Four beams are created (`357-358`): `chain-tesla-turret-beam-start`/`-bounce` (damage 120) and `chain-tesla-gun-beam-start`/`-bounce` (damage 30).

### 1.4 Inferred from Lua scoping (not observed in game)

- **`get_beam_sprite` never sees `beam_tint` or `blend_mode`.** Its only parameter is `token` (`space-age/.../beams.lua:5`), and the file-level locals are `beam_blend_mode`, `beam_non_light_flags`, `space_age_sounds` (`1-3`). The names `beam_tint` and `blend_mode` exist only as parameters of the three helpers (grep: `base/.../beams.lua:197`, `space-age/.../beams.lua:55`, `160`), which are not in scope inside `get_beam_sprite`. They therefore resolve as globals, and no global definition exists in the data. Consequence: the Tesla body layers (12 sprites) stay untinted whatever `beam_tint` is passed to `make_tesla_electric_beam_graphics`.
- **`laser-beam`'s non-light layers have `flags = nil`.** `make_laser_beam` reads `beam_non_light_flags` at `base/.../beams.lua:38`, `66`, `95`, but the local is defined at line 195 and the call that builds `laser-beam` is at line 190. The grep shows no other definition of that name in the data. Whether this matters visually was not checked.

## 2. Turret body

### 2.1 The seven `laser_turret_*` helpers (verified)

All seven live in `base/prototypes/entity/turrets.lua:184-287`, above the laser-turret entity. All are global functions. **None accepts a tint** — `laser_turret_extension(inputs)` takes an inputs table for `frame_count`, `line_length` and `run_mode` only; the other six take no arguments at all.

| Function | Lines | Sprite file (`__base__/graphics/entity/laser-turret/`) | Marking |
|---|---|---|---|
| `laser_turret_extension(inputs)` | 184–198 | `laser-turret-raising.png` (187), `width = 130`, `height = 126`, `direction_count = 4` | — |
| `laser_turret_extension_shadow(inputs)` | 200–214 | `laser-turret-raising-shadow.png` (203), `width = 182`, `height = 96` | `draw_as_shadow = true` (210) |
| `laser_turret_extension_mask(inputs)` | 216–231 | `laser-turret-raising-mask.png` (219), `width = 86`, `height = 80` | `flags = {"mask"}` (220), `apply_runtime_tint = true` (226) |
| `laser_turret_shooting()` | 233–244 | `laser-turret-shooting.png` (236), `line_length = 8`, `width = 126`, `height = 120`, `direction_count = 64` | — |
| `laser_turret_shooting_glow()` | 246–258 | `laser-turret-shooting-light.png` (249), `width = 122`, `height = 116` | `blend_mode = "additive"` (255) |
| `laser_turret_shooting_mask()` | 260–273 | `laser-turret-shooting-mask.png` (263), `width = 92`, `height = 80` | `flags = {"mask"}` (264), `apply_runtime_tint = true` (268) |
| `laser_turret_shooting_shadow()` | 275–287 | `laser-turret-shooting-shadow.png` (278), `width = 170`, `height = 92`, `direction_count = 64` | `draw_as_shadow = true` (283) |

How the entity consumes them (verified, `turrets.lua:590-735`):

- `folded_animation` (621–629) and `preparing_animation` (630–638) are `layers = { laser_turret_extension{}, laser_turret_extension_shadow{}, laser_turret_extension_mask{} }`; `folding_animation` (651–659) repeats the set with `run_mode = "backward"` on each layer.
- `prepared_animation` (639–647) is `layers = { laser_turret_shooting(), laser_turret_shooting_shadow(), laser_turret_shooting_mask() }`.
- `energy_glow_animation` is `laser_turret_shooting_glow()` with `glow_light_intensity = 0.5` (`turrets.lua:649-650`).
- `graphics_set.base_visualisation.animation.layers[1]` is `laser-turret-base.png` (660–675) and `layers[2]` is `laser-turret-base-shadow.png` with `draw_as_shadow = true` (676–684).
- `water_reflection` uses `laser-turret-reflection.png` (720–734).
- The entity's `icon` is the plain string `"__base__/graphics/icons/laser-turret.png"` (`turrets.lua:593`).
- Beam selection: `attack_parameters` has `type = "beam"` (`turrets.lua:692`) and `ammo_type.action.action_delivery` with `type = "beam"`, `beam = "laser-beam"`, `max_length = 24`, `duration = 40`, `source_offset = {0, -1.31439}` (`turrets.lua:707-714`).

No `tint` appears anywhere in the entity.

### 2.2 Where a tint is valid, and what to tint (doc facts + recommendation)

Doc side (all in [§6](#6-api-documentation-2125-doc-html)): the turret animations are `RotatedAnimation8Way` = "struct or RotatedAnimation" with `north :: RotatedAnimation` mandatory and the other seven directions optional (`doc-html/types/RotatedAnimation8Way.html`); `RotatedAnimation` inherits `AnimationParameters « SpriteParameters « SpriteSource` (`doc-html/types/RotatedAnimation.html`), and `SpriteParameters` carries `tint :: Color`. So **every layer of every turret animation accepts `tint`**, as does each layer of `base_visualisation.animation` (`Animation4Way` = "struct or Animation").

Recommendation (inferred, data-stage):

- **Tint**: the body layer of each animation (`laser_turret_extension`, `laser_turret_shooting`), `graphics_set.base_visualisation.animation.layers[1]` (the base sprite), and optionally `energy_glow_animation` (its glow is near-black with a faint warm tint, [§5](#5-colour-values-and-recommended-tints)).
- **Do not tint**: the `_shadow` layers (pure black pixels; `draw_as_shadow = true` at `turrets.lua:210`, `283`, `681` — a tint on black does nothing) and the `_mask` layers (`apply_runtime_tint = true` at `turrets.lua:226`, `268` — the engine recolours them at runtime; the key is documented without prose, [§6](#6-api-documentation-2125-doc-html)).
- **Mechanics**: the helpers are plain globals returning tables (`turrets.lua:184-287`), so a mod can either define its own copies with `tint` added to the returned tables, or build the prototype table and insert `tint` into each non-shadow layer of the six animation fields + `base_visualisation.animation`. The map already requires copying the turret after Space Age's data-updates ([map.md, decisions](../../.scratch/slowing-laser/map.md)), so either shape works; there is no vanilla tinted electric turret to inherit from ([§7](#7-supporting-details)).

## 3. Icon

### 3.1 Vanilla definitions (verified)

- **Item** `laser-turret` (`base/prototypes/item.lua:4620-4632`): `type = "item"` (4621), `icon = "__base__/graphics/icons/laser-turret.png"` (4623) — a plain path with **no `icon_size`** and no `icons` array; `subgroup = "turret"` (4624), `place_result = "laser-turret"` (4629).
- **Technology** `laser-turret` (`base/prototypes/technology.lua:3466-3479`): `icon = "__base__/graphics/technology/laser-turret.png"` (3469), **`icon_size = 256`** (3470), effects unlock the `laser-turret` recipe (3471–3477), `prerequisites = {"laser", "military-science-pack"}` (3478).
- **Entity**: plain `icon` path string (`base/prototypes/entity/turrets.lua:593`, from the earlier pass).
- `base/prototypes/item-tints.lua:1-11` is vanilla's own named tint palette (`ice_blue = {0.9, 1.0, 1.0, 1.0}`, `iron_rust = {1.0, 0.95, 0.9, 1.0}`, …) — a style reference for how subtle item tints are kept; the laser turret item does not use it.

### 3.2 The tinted form (verified, doc)

`IconData` (`doc-html/types/IconData.html`) carries `tint :: Color` optional, default `{r=1, g=1, b=1, a=1}` — *"The tint to apply to the icon"* (anchor `#tint`; stated for both the icon form and the `icons` array element form). `icon_size :: SpriteSizeType` optional, default 64 (`#icon_size`). The page's "Type used in" list includes `EntityPrototype::icons`, `ItemPrototype::icons`, `ItemPrototype::dark_background_icons`, `TechnologyPrototype::icons` — the tinted form is available on the entity, the item and the technology alike. A plain `icon = "path"` string has no tint; tinting means switching to `icons = { { icon = <same path>, icon_size = …, tint = {…} } }` (inferred form from the documented structure).

### 3.3 The art files (measured)

- `base/graphics/icons/laser-turret.png` is a **120×64 sheet**: a 64×64 icon at the left (solid-avg RGB **(115, 93, 41)**, bright core **(215, 190, 69)**) and a smaller overlapping 64×64 region at the right edge (x 56–119, avg (111, 90, 39)) — the same warm-grey-with-gold art. The item uses it with the default icon size 64.
- `base/graphics/technology/laser-turret.png` is **480×256**: two overlapping 256×256 copies of the same art (avg (106, 87, 59) / (106, 88, 59), bright core (205, 177, 109)); the prototype declares `icon_size = 256`.
- The icon art is warm grey with **gold** highlights. A multiply-only tint cools the grey but turns gold olive, not blue ([§5](#5-colour-values-and-recommended-tints)) — if a blue icon matters, the look prototype should decide between accepting olive or generating a dedicated icon (which would break the tint-only premise).

## 4. Sticker indicator

### 4.1 `slowdown-sticker` (verified)

`base/prototypes/entity/entities.lua:8348-8366`:

```lua
{
  type = "sticker",
  name = "slowdown-sticker",
  hidden = true,
  animation =
  {
    filename = "__base__/graphics/entity/slowdown-sticker/slowdown-sticker.png",
    line_length = 5,
    width = 42,
    height = 48,
    frame_count = 50,
    animation_speed = 0.5,
    tint = {1.000, 0.663, 0.000, 0.694}, -- #ffa900b1
    shift = util.by_pixel(2, -0.5),
    scale = 0.5
  },
  duration_in_ticks = 30 * 60,
  target_movement_modifier = 0.25
},
```

The tint is at `entities.lua:8360`. `StickerPrototype` documents `animation :: Animation` optional and `render_layer :: RenderLayer` optional, default `"object"` (`doc-html/prototypes/StickerPrototype.html#animation`); `Animation` carries `tint` ([§6](#6-api-documentation-2125-doc-html)).

The sprite itself is **near-white**: `base/graphics/entity/slowdown-sticker/slowdown-sticker.png` (210×480, 5 columns × 10 rows of 42×48) solid-avg RGB **(144, 153, 144)**, bright core **(187, 195, 187)** — the orange the player sees can only come from the tint. A sky-blue indicator is the same table with the RGB channels replaced; keep the alpha (`0.694`) — e.g. `{0.55, 0.8, 1.0, 0.694}` ([§5](#5-colour-values-and-recommended-tints)).

### 4.2 `tesla-turret-slow` (verified)

`space-age/prototypes/entity/turrets.lua:786-794`: `type = "sticker"`, `flags = {"not-on-map"}`, `hidden = true`, `duration_in_ticks = 120`, `target_movement_modifier = 0.5`, `vehicle_speed_modifier = 0.75` — and **no `animation` at all**: an invisible sticker. So vanilla has exactly one visible slow sticker, the orange `slowdown-sticker`; the Tesla's own slow leaves no mark on the target. The sky-blue slow indicator must therefore be built the `slowdown-sticker` way: copy the prototype, replace the tint.

## 5. Colour values and recommended tints

Measured with the PIL script described under [Coverage](#coverage); "avg" = mean over solid pixels (alpha ≥ 200), "core" = mean over the brightest quartile of them. All 8-bit sRGB read from the files.

### 5.1 Base art

| Sprite (data-relative path) | Sheet geometry | avg RGB | core RGB | Note |
|---|---|---|---|---|
| `base/graphics/entity/laser-turret/laser-body.png` | 512×12 = 8 frames 64×12 | (255, 121, 96) | (255, 156, 125) | **red** beam core |
| `base/graphics/entity/laser-turret/laser-end.png` | 880×62 = 8 frames 110×62 | (255, 143, 112) | (255, 225, 196) | red muzzle flash |
| `laser-body-light.png` / `laser-end-light.png` | same shapes | (255, 255, 255) | — | pure **white** light layers |
| `laser-ground-light-{head,tail,body}.png` | 256×256 / 256×256 / 64×256 | (255, 255, 255) | — | pure **white** ground-glow layers |
| `base/graphics/entity/beam/beam-head.png` | 816×39, 16 frames | (0, 213, 213) | (0, 230, 230) | pure **cyan** (electric-beam helper) |
| `beam-tail.png` | 832×39 | (0, 215, 215) | (0, 235, 235) | cyan |
| `beam-body-1.png` / `beam-body-2.png` | 720×39 | (0, 215, 215) / (0, 219, 219) | (0, 231, 231) / (0, 239, 239) | cyan |
| `tileable-beam-START.png` | 376×264, 4 frames 94×66 | (9, 35, 47) | (25, 105, 133) | dark teal cap |
| `tileable-beam-END.png` | 364×372, 4 frames 91×93 | (16, 44, 48) | (49, 134, 143) | dark teal cap |
| `laser-turret-base.png` | 138×104 | (73, 67, 61) | (172, 162, 149) | **warm grey** body |
| `laser-turret-raising.png` | 1950×504 (15 frames × 4 dirs) | (107, 100, 92) | (217, 212, 205) | warm grey |
| `laser-turret-shooting.png` | 1008×960 (8 frames × 8 rows of dirs) | (111, 103, 93) | (222, 215, 205) | warm grey |
| `laser-turret-shooting-light.png` | 976×928 | (8, 3, 0) | (33, 11, 0) | near-black, faint warm glow |
| raising/shooting masks | — | (114, 114, 114) | (191, 191, 191) | neutral grey (runtime-tinted) |
| base/shooting shadows | — | (0, 0, 0) | — | black |
| `base/graphics/icons/laser-turret.png` (x 0–63) | 120×64 sheet | (115, 93, 41) | (215, 190, 69) | warm grey + **gold** |
| `base/graphics/technology/laser-turret.png` | 480×256 sheet | (106, 87, 59) | (205, 177, 109) | warm grey + gold |
| `base/graphics/entity/slowdown-sticker/slowdown-sticker.png` | 210×480, 50 frames | (144, 153, 144) | (187, 195, 187) | near-white, faint green |

### 5.2 Two multiplication facts

- **Tinting multiplies** — established from the data artifacts, not from the docs (the docs document `tint` without prose, [§6](#6-api-documentation-2125-doc-html)): the sticker sprite is near-white and its tint `{1.0, 0.663, 0.0, 0.694}` is the only colour source of the orange indicator; the white `laser-ground-light-*` sprites render red in game only via their `{0.5, 0.05, 0.05}` tint (`beams.lua:135`, `149`, `162`). Whether the engine composes in gamma or linear space, and how premultiplied alpha enters, was **not** verified (game not run).
- **Channels stay in the 0–1 scale only while every channel is ≤ 1.** `Color` is "float values between 0 and 1. Alternatively, values can be from 0-255, they are interpreted as such if at least one value is > 1" (`doc-html/concepts/Color.html`). Pitfall: a tint like `{1.5, 1, 0.5}` is read as 0–255 and comes out near-black. Per-channel values above 1 are not available, so **tinting can only darken each channel relative to the base art**.

### 5.3 Sky-blue beam (target ≈ sRGB #87CEEB = (135, 206, 235))

Sky blue has R ≈ 135 > G > B; the red laser sprites have R = 255 ≫ G = 121–156 > B = 96–125, so no per-channel ratio target is reachable directly — the recipe is *crush R, put G below B, keep B at 1* on the red layers, and tint the white layers the actual blue:

| Layer (sprite) | Vanilla | Recommended tint | Result on measured avg / core |
|---|---|---|---|
| `head.layers[1]`, `tail.layers[1]`, `body[1].layers[1]` (`laser-body.png`, `laser-end.png`) | none | `{0.15, 0.25, 1.0}` | (38, 30, 96) / (38, 39, 125) — deep blue, added on top (`blend_mode = "additive"`) |
| `head.layers[2]`, `tail.layers[2]`, `body[1].layers[2]` (`*-light.png`, white) | none | `{0.55, 0.8, 1.0}` | (140, 204, 255) — sky-blue light (`draw_as_light`) |
| `ground.{head,tail,body}` (white) | `{0.5, 0.05, 0.05}` (red) | `{0.55, 0.8, 1.0}` | (140, 204, 255) sky-blue ground glow |

Softer alternatives: body `{0.2, 0.3, 1.0}` → (51, 36, 96); the G channel must stay well below B (base G 121–156 ≥ base B 96) or the beam reads teal instead of blue.

### 5.4 Winter grey-blue body

| Layer set | Recommended tint | Result on avg / core |
|---|---|---|
| base sprite, extension layer, shooting layer (all warm grey ~(73–111, 67–103, 61–93)) | `{0.75, 0.82, 1.0}` | base (55, 55, 61), highlights (129, 133, 149) — clearly cool grey-blue |
| same, milder | `{0.85, 0.92, 1.0}` | (62, 61, 61), highlights (146, 149, 149) — neutral with a cold hint |
| `energy_glow_animation` (near-black, faint warm glow) | `{0.6, 0.8, 1.0}` | shifts the faint glow blue |

Masks and shadows stay untouched ([§2.2](#22-where-a-tint-is-valid-and-what-to-tint-doc-facts--recommendation)).

### 5.5 Icon, technology, sticker

| Target | Recommended tint | Result on avg / core |
|---|---|---|
| item + entity icon (warm grey + gold) | `{0.75, 0.85, 1.0}` | icon (86, 79, 41), core (161, 162, 69) — grey cools, **gold goes olive, not blue** |
| technology icon | `{0.75, 0.85, 1.0}` | (79, 74, 59), core (154, 150, 109) |
| stronger cooling | `{0.65, 0.75, 1.0}` | darker still; gold leans brown-olive |
| sticker (near-white sprite) | `{0.55, 0.8, 1.0, 0.694}` | solid (79, 122, 144), core (103, 156, 187) — muted sky blue |
| sticker, brighter | `{0.65, 0.9, 1.0, 0.694}` | core (121, 175, 187) |

### 5.6 Caveat

Every "result" above is arithmetic on measured 8-bit sRGB sprite values — not a rendered observation. In-game lighting, blend modes (`additive`, `additive-soft` on the beams), and whatever colour space the engine composes in will shift these numbers. The tint values are starting points for the look prototype, which is where the map routes look approval.

## 6. API documentation (2.1.25, doc-html)

All cited as `page#anchor`. Verified this session against the offline 2.1.25 docs.

- **`SpriteParameters.tint`** — `tint :: Color` optional, Default `{r=1, g=1, b=1, a=1}`; the property carries **no description prose** (`doc-html/types/SpriteParameters.html#tint`). `apply_runtime_tint :: boolean` optional, Default `false`, likewise **no property description** (`#apply_runtime_tint`). A sweep over every `doc-html/types` and `doc-html/prototypes` page for sentences mentioning `apply_runtime_tint` or "tinted at runtime" finds the key only in bare inherited-property listings plus one prose sentence, on `TreeVariation`: "Won't be tinted by the tree color unless `apply_runtime_tint` is set to true in the sprite definition." (`doc-html/types/TreeVariation.html`) — which shows the key hooks a sprite into a runtime colour source but does not describe its behaviour for turret masks.
- **`Animation`** — struct, "Inherits from `AnimationParameters` « `SpriteParameters` « `SpriteSource`"; its property list includes `tint :: Color` and `layers :: array[Animation]` (`doc-html/types/Animation.html`). Consequence: `tint` is valid on the beam's `start`/`ending`/`head`/`tail`/`body[i]` and inside any `layers` array.
- **`Sprite`** — struct, "Inherits from `SpriteParameters` « `SpriteSource`", child `LayeredSprite` (`doc-html/types/Sprite.html`).
- **`AnimationPrototype.tint`** — `Color`, Default `{1,1,1,1}`, "Only loaded if `layers` is not defined." (`doc-html/prototypes/AnimationPrototype.html#tint`)
- **`RotatedAnimation`** — struct, "Inherits from `AnimationParameters` « `SpriteParameters` « `SpriteSource`" (`doc-html/types/RotatedAnimation.html`) — so `tint` is valid on the turret's rotated animations.
- **`RotatedAnimation8Way`** — "struct or RotatedAnimation"; `north :: RotatedAnimation` mandatory + seven optional directions; its "Type used in" list is exactly the `TurretPrototype` animation fields (`doc-html/types/RotatedAnimation8Way.html`).
- **`Animation4Way`** — "struct or Animation"; if loaded as a single Animation it applies to all directions; `north :: Animation` mandatory (`doc-html/types/Animation4Way.html`) — `TurretBaseVisualisation.animation` accepts one layered Animation, exactly as vanilla uses for the laser turret base.
- **`BeamPrototype.graphics_set`** — `graphics_set :: BeamGraphicsSet`, mandatory (`doc-html/prototypes/BeamPrototype.html#graphics_set`).
- **`BeamGraphicsSet`** — `beam :: BeamAnimationSet`, `ground :: BeamAnimationSet`, `desired_segment_length :: float` Default 1 ("Must be larger than 0"), `random_end_animation_rotation` Default true, `transparent_start_end_animations` Default true, `randomize_animation_per_segment` Default false, `water_reflection` (`doc-html/types/BeamGraphicsSet.html`).
- **`BeamAnimationSet`** — `start :: Animation` "Start point of the beam", `ending :: Animation` "End point of the beam", `head :: Animation` "Head segment of the beam", `tail :: Animation` "Tail segment of the beam", `body :: AnimationVariations` "Body segment of the beam", `render_layer :: RenderLayer` optional (`doc-html/types/BeamAnimationSet.html`).
- **`TurretPrototype.graphics_set`** — `graphics_set :: TurretGraphicsSet`, mandatory (`doc-html/prototypes/TurretPrototype.html#graphics_set`); `folded_animation :: RotatedAnimation8Way` mandatory; `preparing_animation`, `prepared_animation`, `prepared_alternative_animation`, `starting_attack_animation`, `attacking_animation`, `energy_glow_animation`, `resource_indicator_animation`, `ending_attack_animation`, `folding_animation` all optional `RotatedAnimation8Way`; `glow_light_intensity :: float` optional — "The intensity of light in the form of `energy_glow_animation` drawn on top of `energy_glow_animation`" (wording as on the page); `integration`/`integration_patch` "May also be defined inside `graphics_set`".
- **`ElectricTurretPrototype`** — its own properties are `energy_source :: ElectricEnergySource or VoidEnergySource`; the `graphics_set :: TurretGraphicsSet` and the animation fields are inherited from `TurretPrototype` (`doc-html/prototypes/ElectricTurretPrototype.html`).
- **`TurretGraphicsSet`** — `base_visualisation :: TurretBaseVisualisation or array[TurretBaseVisualisation]` optional; `water_reflection :: WaterReflectionDefinition` optional (`doc-html/types/TurretGraphicsSet.html`).
- **`TurretBaseVisualisation`** — `animation :: Animation4Way` mandatory; `render_layer` Default `"lower-object"`; `secondary_draw_order` Default 0; `enabled_states :: array[TurretState]` — "If not defined, visualisation will be drawn in all states"; `draw_when_{has,no}_{energy,ammo}`, `draw_when_{,not_}frozen` booleans (`doc-html/types/TurretBaseVisualisation.html`).
- **`IconData`** — `tint :: Color` optional Default `{r=1, g=1, b=1, a=1}`: "The tint to apply to the icon" (`doc-html/types/IconData.html#tint`); `icon_size :: SpriteSizeType` optional Default 64 (`#icon_size`); "Type used in" includes `EntityPrototype::icons`, `ItemPrototype::icons`, `ItemPrototype::dark_background_icons`, `TechnologyPrototype::icons` and many more (`#tint` footer list).
- **`Color`** — "struct or `{float, float, float}` or `{float, float, float, float}`"; "Table of red, green, blue, and alpha float values between 0 and 1. Alternatively, values can be from 0-255, they are interpreted as such if at least one value is > 1"; shorthand arrays of exactly 3 or 4 numbers (r, g, b, optionally a); "The game usually expects colors to be in pre-multiplied form (color channels are pre-multiplied by alpha)"; defaults r = g = b = 0, a = 1 (`doc-html/concepts/Color.html`).
- **`StickerPrototype`** — `animation :: Animation` optional; `render_layer :: RenderLayer` optional Default `"object"`; `sticker_box :: BoundingBox` — "Used to specify the area where the sticker animation can appear for entities that can have stickers on them" (`doc-html/prototypes/StickerPrototype.html#animation`).
- **Explicitly not documented**: how `tint` combines with the sprite pixels. A search for "multiplied" across all `doc-html/types` and `doc-html/prototypes` pages matches only `premul_alpha` lines. The multiplicative behaviour is established from the data artifacts ([§5.2](#52-two-multiplication-facts)), not from the docs.

## 7. Supporting details

- **`util.sprite_load(path, table)`** (`core/lualib/util.lua:684-716`): `require`s the metadata Lua file shipped next to the PNG, then **mutates and returns the same `table` passed in** — no copy. From the metadata it sets `width`, `height`, `line_length`, `frames`; it merges `shift` as `{meta.shift * multiply_shift + original_shift}`; `frame_index` is resolved to `x`/`y` and nilled; `filename` becomes `path .. '.png'` (or `table.filenames` + `lines_per_file` when the metadata lists several files); `multiply_shift` is nilled at the end. Consequence for a mod: extra keys placed in the options table (`tint`, `blend_mode`, …) survive untouched; never reuse one options table for two sprites, since the metadata fields persist on it.
- **`laser-beam-no-sound` does not exist.** The name appears exactly once in the whole data tree, in `make_laser_beam`'s `else` branch (`base/prototypes/entity/beams.lua:183`), and only `make_laser_beam(true)` is extended (`beams.lua:188-192`). A silent laser-beam copy must be built by the mod itself; vanilla's own silent variant is `electric-beam-no-sound` (`beams.lua:410-414`).
- **Callers of `append_base_electric_beam_graphics`** — whole-tree grep finds exactly two call sites, both in `base/prototypes/entity/beams.lua`: `make_electric_beam` at line 406 (live) and `make_lightning_beam` at line 459, inside the comment block `--[[ … ]]` (lines 416–485, boundaries re-read this session). No space-age or other callers.
- **The Tesla turret's entity graphics are not a tinted example.** `space-age/prototypes/entity/turrets.lua` (name at 555, `icon` at 556) builds its head/base animations from `util.sprite_load` calls (lines ~100–290 and ~440–500); a grep for static `tint =` assignments over the whole file finds **none**. Its mask layers use `apply_runtime_tint = true` (lines 46, 87, 123, 176, 222, 493), like the laser turret's. So vanilla 2.1.25 contains no tinted electric-turret entity to copy — a recoloured body always means adding tints to a copy of the laser-turret (or Tesla) graphics tables.

## Not verified / limits

1. **In-game look.** Nothing was run (per ticket constraints). The [§5](#5-colour-values-and-recommended-tints) results are arithmetic on measured sprite files; engine colour space, lighting and blend-mode composition can shift them. The look prototype approves the real look — the tint values are its starting points.
2. **The exact tint combine formula** and its interaction with premultiplied alpha are not documented in the 2.1.25 docs ([§6](#6-api-documentation-2125-doc-html)); multiplication is established only from data artifacts.
3. **`apply_runtime_tint` behaviour** has one doc sentence, about tree colouring (`doc-html/types/TreeVariation.html`); nothing describes it for turret masks (in practice: force-colour tinting at runtime — an unverified reading). Only its presence on the vanilla mask layers is verified (`turrets.lua:226`, `268`).
4. **Icon sheet layout**: the 120×64 icon sheet and 480×256 technology sheet hold overlapping copies of the same art ([§3.3](#33-the-art-files-measured)); their intended sub-layouts are not documented in the data. The default `icon_size = 64` covers the item use.
5. **Tesla beam sprites** (`space-age/graphics/entity/beam/tesla-*`) were not sampled: the Tesla beam is irrelevant to this look (vanilla passes `nil` tints, and its body layers never receive `beam_tint` at all — [§1.3](#13-tesla-beams-verified), [§1.4](#14-inferred-from-lua-scoping-not-observed-in-game)).
6. **The two scoping inferences of the earlier pass** ([§1.4](#14-inferred-from-lua-scoping-not-observed-in-game)) remain inferences; they were re-checked against the sources but not observed in the running game.

## Follow-up checklist

- [x] Read the seven `laser_turret_*` helper definitions — done, [§2.1](#21-the-seven-laser_turret_-helpers-verified).
- [x] Read the laser-turret item and technology icon definitions — done, [§3.1](#31-vanilla-definitions-verified).
- [x] Read `slowdown-sticker` and `tesla-turret-slow` — done, [§4](#4-sticker-indicator).
- [x] Fetch and strip the API pages — done, [§6](#6-api-documentation-2125-doc-html) (15 pages; `tint`/`apply_runtime_tint` prose confirmed absent).
- [x] Sample the images and compute tints — done, [§5](#5-colour-values-and-recommended-tints) (Tesla sprites intentionally skipped, see [Not verified](#not-verified--limits) 5).
- [ ] Approve the real in-game look using the §5 values in the look prototype (per the map's "Graphics without new art" decision). This is a prototype ticket, not more research.

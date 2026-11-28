# Which fields recolour the beam, the turret body and the icon?

Type: research
Status: resolved
Blocked by: —

## Question

The look is tint-only: a sky-blue beam, a winter grey-blue body, a matching icon and a sky-blue indicator sticker, all from vanilla art. Which 2.1 fields and vanilla helpers do the tinting?

To find, with exact 2.1.25 facts:

- Beam: the vanilla beam graphics built from grey sprites (`append_base_electric_beam_graphics` and its relatives in `base/prototypes/entity/beams.lua`), their tint parameters, and how the Tesla beam uses them.
- Turret body: the structure of the laser turret's graphics in 2.1.25 (`graphics_set`, `base_visualisation`, animations), which layers accept `tint`, and how to tint everything except shadows.
- Icon: the `IconData` tint fields for entity, item and technology icons.
- Sticker indicator: the vanilla `slowdown-sticker` animation and its `tint`.
- Concrete tint values for "sky blue" and "winter grey-blue" that read well when multiplied into the vanilla art (tints multiply), with the RGB values of the base art they are multiplied into.

## Answer

**Complete.** The follow-up research is done: every "Not verified" item below was checked against the vanilla 2.1.25 data and the offline API docs, and all 24 relevant images were sampled. Full findings with citations: [../research/recolor-fields.md](../research/recolor-fields.md).

Data paths are relative to the vanilla `data` directory; doc pages to `doc-html`.

- **Beam.** `tint :: Color` (default white) is valid on every beam graphics member — documented `BeamAnimationSet`: `start`/`ending`/`head`/`tail :: Animation`, `body :: AnimationVariations` (`types/BeamAnimationSet.html`); `Animation` inherits `AnimationParameters « SpriteParameters « SpriteSource`, which carries `tint` (`types/Animation.html`, `types/SpriteParameters.html#tint`). `BeamPrototype.graphics_set` is a mandatory `BeamGraphicsSet` = `beam` + `ground` BeamAnimationSets plus defaults (`prototypes/BeamPrototype.html#graphics_set`, `types/BeamGraphicsSet.html`). The laser beam's coloured layers are the red `laser-body.png`/`laser-end.png`; its light and ground layers are **white** sprites — vanilla's red ground glow is exactly a tint (`{0.5, 0.05, 0.05}`, `beams.lua:135/149/162`).
- **Turret body.** Electric turret `graphics_set` is a mandatory `TurretGraphicsSet` = optional `base_visualisation` (`animation :: Animation4Way`, `render_layer` default `"lower-object"`) + `water_reflection` (`prototypes/TurretPrototype.html#graphics_set`, `types/TurretGraphicsSet.html`, `types/TurretBaseVisualisation.html`); the five animations are `RotatedAnimation8Way` (`types/RotatedAnimation8Way.html`) → `RotatedAnimation` → SpriteParameters, so **every layer accepts `tint`**. The seven `laser_turret_*` helpers (`turrets.lua:184-287`) take **no tint** — shadows are `draw_as_shadow = true` (210, 283; base shadow 681), masks are `flags = {"mask"}` + `apply_runtime_tint = true` (220/226, 264/268). Tint the body layers, leave shadows (black pixels) and masks (runtime-recoloured) alone.
- **Icon.** The tinted form is `IconData.tint :: Color` — "The tint to apply to the icon" — i.e. `icons = { { icon = …, tint = … } }`; it is available on `EntityPrototype::icons`, `ItemPrototype::icons` and `TechnologyPrototype::icons` alike (`types/IconData.html#tint`). Vanilla uses plain paths for all three (`turrets.lua:593`, `item.lua:4623`, `technology.lua:3469-3470`, `icon_size = 256`).
- **Sticker.** `StickerPrototype.animation :: Animation` accepts `tint` (`prototypes/StickerPrototype.html#animation`). Vanilla `slowdown-sticker` (`entities.lua:8348-8366`): `tint = {1.000, 0.663, 0.000, 0.694} -- #ffa900b1` over a **near-white** sprite — the orange comes only from the tint, so sky blue = same table, RGB replaced, alpha kept. The Tesla slow sticker has no animation at all — invisible.
- **Colour facts** (sampled with PIL; details and arithmetic in findings §5): beam core (255, 121, 96) red, light layers (255, 255, 255); turret body warm grey (73–111, 67–103, 61–93), highlights to (222, 215, 205); icon warm grey + gold (115, 93, 41)/(215, 190, 69); sticker near-white (144, 153, 144). Recommended: sky-blue beam = body `{0.15, 0.25, 1.0}` + white/light layers `{0.55, 0.8, 1.0}` (ground layers replace the vanilla red tint); winter grey-blue body = `{0.75, 0.82, 1.0}`; icon/technology `{0.75, 0.85, 1.0}` (gold goes olive, not blue — multiply-only limit); sticker `{0.55, 0.8, 1.0, 0.694}`. All arithmetic on measured 8-bit sRGB; the real look needs the look prototype.
- **Supporting details.** `util.sprite_load` mutates and returns the table passed in, no copy (`core/lualib/util.lua:684-716`). `laser-beam-no-sound` is **never created** (only named at `beams.lua:183`; single whole-tree grep match). `append_base_electric_beam_graphics` has exactly two call sites, both in `beams.lua`: 406 (live) and 459 (inside the `--[[ ]]` block 416–485). The Tesla turret's entity graphics carry **no tint** (grep over `space-age/prototypes/entity/turrets.lua`) — vanilla has no tinted electric turret to copy.
- **Docs gap, stated plainly:** the 2.1.25 docs document `tint` (type + default) but nowhere describe how it combines with the pixels; multiplication is established from data artifacts (white sprite × orange tint = the orange sticker), not from docs. `Color` values are 0–1 unless one channel is > 1 (then 0–255), so tints can only darken per channel (`concepts/Color.html`). In-game look and colour-space composition remain unverified — game was not run, per constraints.

Not verified (and not determinable without running the game or new art): the rendered in-game result of the recommended tints (colour space, lighting, blend-mode composition); `apply_runtime_tint`'s exact behaviour (no doc prose anywhere); the intended sub-layouts of the 120×64 icon / 480×256 technology sheets. The earlier partial answer's verified beam and entity facts stand unchanged in [../research/recolor-fields.md](../research/recolor-fields.md) §1–§2.

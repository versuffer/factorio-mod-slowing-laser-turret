# Charting round 2: range, the name and slow progression — what did the user settle?

Type: grilling
Status: resolved
Blocked by: —

## Question

The day the mod was built the user sent three changes to it:

1. The laser's range 1.5 times the regular laser's.
2. Rename "slowing laser" to "slowing laser turret".
3. A slow progression that comes with the Laser Weapons Damage research.

Each contradicts the approved spec (range as the regular laser's; the name; upgrades out of scope), and each leaves decisions open: how the range is derived; whether the internal names change with the visible ones and what that does to existing saves; by which rule the slow grows and whether the cap holds; and whether three small changes need a round of tickets at all.

## Answer

The user's choices, put in one round of four questions on 28.11.2026, each with a recommendation:

**Range — 36, derived.** The turret's range is the regular laser's range × 1.5, computed at the data stage from the copied prototype rather than hard-coded: 24 → 36 with vanilla 2.1.25. The beam delivery's `max_length` (24 in vanilla too) is scaled by the same factor, or the beam would end at 24. For scale in 2.1.25: tesla turret 30, rocket turret 36, railgun turret 40. (The recommendation, accepted as it was.)

**The name — everywhere.** The recommendation was to rename only what the player sees and keep the internal names, because a renamed mod is a different mod to a save that already has the turret placed. The user chose to rename everything: "меняем везде, все внутренние наименования и имена в игре".

- In-game: the turret, its item, recipe and technology are "Slowing laser turret"; the mod's title is "Slowing Laser Turret".
- Internal names: the mod `slowing-laser-turret`; the entity, item, recipe and technology `slowing-laser-turret`; the beam `slowing-laser-turret-beam`; the stickers `slowing-laser-turret-slow-NN`; the beam's script effect `slowing-laser-turret-hit`; the setting `slowing-laser-turret-damage-share`. The effort folder `.scratch/slowing-laser/`, the tickets and the repository folder keep their names: they are records, not the mod.
- Consequences, stated in the question and so accepted: to an existing save the renamed mod is another mod — the save reports `slowing-laser` missing and its placed turrets stay as markers of a missing mod; no migration is written (the mod was at 0.1.0 with test saves). The installed link and the mod-list entry are replaced (the old uninstall, the new install, the game closed). A value of the old damage-share setting, if one was ever changed from the default, is not carried over.

**Slow progression — the laser damage bonus.** The slow power grows by the same percentage as the turret's force's laser damage bonus, the number the Laser Weapons Damage research raises the turret's own damage by:

    slow power = 187.5 × (1 + laser damage bonus)
    slow of one turret on a unit = min(90%, slow power / max HP)

Vanilla's own curve is reused as it stands (2.1.25, the same with and without Space Age for the laser category): +20, +40, +70, +110, +160, +230, +300% after levels 1–7, then +70% per infinite level. The cap stays 90% (the anti-goal "no full freeze" holds), stacking and the 1-second contribution lifetime do not change, and the bonus is read when a hit lands, so a contribution keeps the slow it was given. One sentence in the turret's description tells the player. What one turret does:

| Laser Weapons Damage | Laser damage bonus | Slow power | Big biter (375 HP) | Behemoth (3 000 HP) |
| -------------------- | ------------------ | ---------- | ------------------ | ------------------- |
| not researched       | 0%                 | 187.5      | 50%                | 6.25%               |
| level 1              | +20%               | 225        | 60%                | 7.5%                |
| level 2              | +40%               | 262.5      | 70%                | 8.75%               |
| level 3              | +70%               | 318.75     | 85%                | 10.6%               |
| level 4              | +110%              | 393.75     | 90% (the cap)      | 13.1%               |
| level 5              | +160%              | 487.5      | 90%                | 16.25%              |
| level 6              | +230%              | 618.75     | 90%                | 20.6%               |
| level 7              | +300%              | 750        | 90%                | 25%                 |
| level 10             | +510%              | 1 143.75   | 90%                | 38.1%               |

Played back before the choice: a big biter is capped by one turret from level 4, and a behemoth only from level 22, so the progression keeps the turret useful against large enemies without turning it into a freeze. A gentler law (half the bonus) was offered and not taken.

**Process — built in the charting session.** The way is short enough to see whole, so there is no round of tickets to work through one per session: decisions → tickets and glossary → build with tests → the revised spec, all in one session, the version 0.2.0. The map's Notes carry this override. The working rules stay those of `handoff.md`, section 6: this session launches the game for tests and only while the user's game is closed; subagents never launch it.

Feeds [How does the control stage read a force's Laser Weapons Damage research?](20-laser-damage-bonus-readout.md), [Revise the spec for round 2](21-revise-spec-round-2.md) and [Build 0.2.0: the rename, range 36 and slow progression](22-build-0-2-0.md).

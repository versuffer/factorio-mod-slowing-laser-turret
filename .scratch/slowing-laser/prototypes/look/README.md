# PROTOTYPE: slowing-laser look

A throwaway mod that shows the slowing laser next to the vanilla laser turret in game, so
the colours can be picked. It builds a display next to your starting position in a **NEW
game**: a row of three turrets (the vanilla laser, then variants A and B), each powered and
indestructible, shooting at four big biters about 15 tiles south that are kept alive by
healing. The sky-blue frosty effect on the left biter is the slow indicator (the sticker the
real mod puts on slowed enemies); here it is pinned on that one biter so it can be seen.

## Second round

The first round tinted the vanilla sprites. A tint only darkens, so the gold accents of the
head stayed orange and the beam went thin and pale. This round uses **recoloured copies of
the game's own sprites** in `graphics/` (made by a script: hue shifted, shading untouched):

- `a` **winter**: the head's gold accents turned grey-blue, its metal cooled a little.
- `b` **vivid**: the head's gold accents turned saturated sky blue.
- Both fire the vanilla beam recoloured sky blue: same brightness and volume, white-hot core.

## What you do

1. **Close Factorio completely** (the mod folder is linked into the game; a running game
   keeps the old files loaded).
2. Start Factorio and begin a **new default game**. The display builds itself right next to
   where your character appears; the chat prints which turret is which, left to right.
3. Look at the turret row and at the two icons in your inventory (`E`) next to the regular
   laser turret icon.
4. Send a screenshot and say **which head you prefer (A winter or B vivid)**.

The mod is installed by `./install.sh` (run once, game closed) and removed by
`./uninstall.sh` (game closed). It adds no technology and changes nothing outside the
throwaway save you look at.

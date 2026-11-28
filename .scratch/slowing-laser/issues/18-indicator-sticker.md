# Slow indicator: keep the frost effect, change it or remove it?

Type: grilling
Status: resolved
Blocked by: —

## Question

In the look prototype the sky-blue indicator sticker on a biter reads as a frost effect. Keep it as the sign of a slowed enemy, change it, or remove it?

## Answer

The user's choice (charting): **keep it, and it must disappear when the slow ends.** The indicator is shown exactly while a unit is slowed and is gone the moment the slow is gone.

The mechanism already does this: the end-to-end prototype refreshes the sticker's remaining life with every hit and destroys it when the last contribution expires ([Does an end-to-end slowing laser apply slow from real beam hits?](10-end-to-end-prototype.md)); a sticker also expires by itself if the mod stops refreshing it. In the look prototype the sticker is pinned on one biter on purpose, only to be seen.

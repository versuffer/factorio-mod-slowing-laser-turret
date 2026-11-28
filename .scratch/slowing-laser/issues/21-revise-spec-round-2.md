# Revise the spec for round 2

Type: task
Status: resolved
Blocked by: 19, 20

## Question

The spec at `.scratch/slowing-laser/spec.md` (Russian, authoritative) and its English copy `spec.en.md` still describe 0.1.0. Bring both in line with the three changes the user settled in [charting round 2](19-charting-round-2-decisions.md), keeping the document's structure: the decisions table, the turret's numbers, the slow model with the progression table, the reference values, the packaging names, and what the tests must show. The vocabulary follows the revised `GLOSSARY.md` (the turret is the *slowing laser turret*; *laser damage bonus* and *slow progression* are terms).

## Answer

Both files were revised in structure-preserving edits: the title and the status line (second edition, mod 0.2.0); the term replaced throughout (*slowing laser turret*); the goals and non-goals; a sixth constraint row (the progression); the decisions table (the slow curve, a new slow-progression row, the range row split from "as the regular laser's"); 5.1 (five differences, the range bullet); 5.2 (the base slow power, the slow-progression bullet with the eleven-row table, the contribution keeps the slow computed at its hit); 5.4, 5.6 (range 36) and 5.8; section 6 (the measured range-and-progression bullet); section 8 (the Laser Weapons Damage reference values, a third warning about `max_length`); section 9 (the new names, the renaming paragraph and its consequence for saves made with 0.1.0); section 10 (what the tests show); section 11 (the new prefix, when the bonus is read); section 12. Vocabulary per the revised `GLOSSARY.md`.

# Daily husbandry

One sheet for all animals: weights, water and health. Press **Husbandry…**
(Ctrl+H).

## Fill in the sheet

Each row is an animal that has no endpoint event. It shows its latest weight,
when that was, and its baseline weight if it has one. You type in the four
columns on the right: **Weight (g)**, **Water (ml)**, **Health status** and
**Notes**.

- Leave the row of an animal blank if there is nothing to record for it.
- Numbers use a period: `71.9`.
- The date and time at the top count for every row. They start as now.
- **Measure** at the top says what was measured, normally *weight*.

## Orange and red weights

A weight is compared with the animal's baseline as you type it.

| Colour | Meaning |
|---|---|
| orange | below 85% of the baseline |
| red | 80% of the baseline or lower |

The comparison is exact: 85% itself is not orange. An animal without a baseline
is never coloured. The baseline is the variable *baseline weight* of the animal:
set it with **Variables…** on the Subjects tab. The forms page uses the same
rule: see [Baseline weight](https://github.com/dstolz/CarasLabDB/wiki/Baseline-Weight).

## Save the sheet

Press **Save** (Ctrl+S). The app checks every cell and names those it cannot
read. It then lists exactly what will be written, one line per animal, with any
weight an animal already has that day. **Save** writes all of them together, or
none.

**Cancel** (Esc) asks before it discards what you typed.

## If saving reports an error

Press **Save** again. The sheet is stored once, however often you press it. The
message says what the database holds of it.

If the sheet is stored already and the screen differs from it, the app shows both.
Correct a stored weight on the Events tab with **Edit / Supersede** (Ctrl+D), not
here. **Save those not stored** writes only the readings that are missing.

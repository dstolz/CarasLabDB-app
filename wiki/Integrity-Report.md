# The integrity report

**Integrity…** (Ctrl+I) asks the database to check itself and lists what it finds,
errors first. An empty list means it found nothing. The checks are explained in
the [CarasLabDB wiki](https://github.com/dstolz/CarasLabDB/wiki/Integrity-Report).

## Read a finding

Select a row to read the whole finding in the box below, where the id can be
copied, for example into a column filter of the main window. The window can stay
open while you work. **Refresh** (Ctrl+R) runs the checks again.

## Do something about it

| The finding | What helps |
|---|---|
| a file is missing or changed | select it and press **Find files…** (Ctrl+F). With no such row selected, all of them are looked for |
| a file is gone on purpose | select it and press **File disposition…** (Ctrl+Shift+F) |
| a retracted event still has current files | [retract](Correcting-and-Retracting#retract) those files too, if they are wrong as well |
| anything else | tell the administrator, with the text of the finding |

The report itself changes nothing.

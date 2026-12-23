# Correcting and retracting

Nothing in the database is ever deleted. There are two ways to put something
right, and which one you need depends on what is wrong.

| What is wrong | What to do |
|---|---|
| the event happened, but a value is wrong | [correct it](#correct-an-event) |
| it should never have been recorded: entered twice, a file registered by mistake | [retract it](#retract) |
| the file was moved, deleted or overwritten since | neither: see [File disposition](Files-on-Lab-Storage#file-disposition) |
| an animal was put on the wrong protocol | [withdraw the assignment](Colony-and-Protocols#withdraw-an-assignment) |

Both keep the original, so anyone can later see what was recorded, what was
changed, when, and by whom.

## Correct an event

1. On the **Events** tab, select the event and press **Edit / Supersede**
   (Ctrl+D).
2. The form shows what is recorded. Its first line names the event. Change what
   is wrong.
3. Press **Save** (Ctrl+S), check the list of changes, press **Save** again.

A corrected version now takes the place of the original. What you did not change
is carried over as it was. The original leaves the list while **Active only** is
ticked, and is grey without it.

Only the newest version of an event can be corrected. If someone corrected it
already, the app says so.

A birth or an endpoint is neither corrected nor retracted here
[while the master log is in use](Colony-and-Protocols#while-the-master-log-is-in-use).

## Retract

1. Select the row on the **Events** or **Files** tab and press **Retract…**
   (Ctrl+Delete).
2. Check that the first line names the right row.
3. Give the reason. It is required.
4. Press **Retract** (Ctrl+S).

The row stays in the database with your reason and your name, and no longer
counts as current. A retraction is permanent. The files an event made are not
retracted with it; the window says how many there are.

## Undo a retraction

Untick **Active only**, select the retracted event and press
**Edit / Supersede** (Ctrl+D). The correction is a current event again. If you
change nothing, the app offers to restore it as it was.

A form entry (type observation) is different: once withdrawn it stays withdrawn,
and the app does not open it for a correction. If the session should stand after
all, enter it as a new entry.

Form entries are corrected and withdrawn on the forms page: see
[Correcting and withdrawing an entry](https://github.com/dstolz/CarasLabDB/wiki/Correcting-and-Withdrawing).

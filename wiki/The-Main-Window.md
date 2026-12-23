# The main window

From top to bottom: three rows of buttons, the filters on the left with the
tabs beside them, and the status line.

Rest the pointer on a button to read what it does and its shortcut. A grey
button does not apply on the tab you are on; its tooltip says why and where it
works.

A coloured line above the tabs says that colony records are entered in the lab's
master log for now. The buttons for them are then grey: see
[While the master log is in use](Colony-and-Protocols#while-the-master-log-is-in-use).

## Add

Makes a new record, in the order of the tabs: **Add Project**, **Add Subject**,
**Add Session**, **Add Event**, **Add colony record…**. See
[Adding and editing records](Adding-and-Editing-Records) and
[The colony and protocols](Colony-and-Protocols).

**Husbandry…** is the sheet for the day's weights and water: see
[Daily husbandry](Daily-Husbandry).

## Selected row

Acts on the row you selected in the table. Without one it says
*Select a row first.*

| Button | What it does |
|---|---|
| **Edit / Supersede** | changes a project, animal, session or colony record; corrects an event |
| **Tags…**, **Variables…** | the row's [tags and named values](Tags-and-Variables) |
| **Locate file…**, **Copy of…**, **File disposition…** | the [file](Files-on-Lab-Storage) of a row on the Artifacts tab |
| **Retract…** | [takes back](Correcting-and-Retracting#retract) an event or file that should never have been recorded; on the Assignments tab it reads **Withdraw…** |

## Tools

**Copy / move files…** ([files](Files-on-Lab-Storage#copy-or-move-files)),
**Scan directories…** ([which folders are searched](Scan-Directories)),
**Integrity…** ([the report](Integrity-Report)) and **Ask…**
([questions in plain language](Ask-the-Database)).

At the right end is what acts on the tab shown: **Refresh** reads it again (and
where colony records are entered),
**Export → WS** puts its table in the MATLAB workspace, and **Active only**
shows current rows only.

## The tabs

| Tab | One row is |
|---|---|
| **Projects** | a project of the lab |
| **Subjects** | an animal |
| **Sessions** | a recording or behavior session of an animal |
| **Events** | something that was done: a birth, surgery, recording, weight, analysis, … |
| **Artifacts** | a file on lab storage, with the event that made it |
| **Protocols** | an IACUC protocol, and whether it is expired |
| **Assignments** | which protocol an animal is on |
| **Protocol use** | animals used against the approved number, per protocol and species |
| **Breeder pairs** | a pair of the breeding colony |
| **Litters** | a litter of a pair |
| **Custom SQL** | your own query (see [Export and custom SQL](Export-and-Custom-SQL)) |

Click a column's heading to sort by it. On the Events tab the type is coloured;
on the Subjects tab each project shows its badge.

## The status line

The line at the bottom says how many rows the tab shows and which filters are
applied, and after an action what was done. A tab shows 5000 rows at most and
says when more match.

## Help

**Shortcuts** (Ctrl+?) lists the keys of the window you are in. **Help** (F1)
opens the page about it in your web browser. Only the address of a page is
opened: nothing about your data is in it.

On a computer without internet access, switch the pages off. **Help** then
shows the address instead of opening it:

```matlab
CarasLabDBApp.helpSettings(Enabled=false)
```

`Enabled=true` switches them on again, and `BaseURL="https://…"` uses a copy
of this wiki kept elsewhere.

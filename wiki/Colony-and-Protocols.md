# The colony and protocols

Breeder pairs, litters, pups, IACUC protocols and which animal is on which one.
What the records mean is explained in the
[CarasLabDB wiki](https://github.com/dstolz/CarasLabDB/wiki/Colony-and-Protocols); the
forms page changes the same records in a browser.

**Add colony record…** (Ctrl+Shift+B) adds the kind of record of the tab you are
on. On another tab, and on the Protocols tab with a protocol selected, it asks
which. **Edit / Supersede** (Ctrl+D) changes the
selected one. A date the record does not give is left empty.

## While the master log is in use

The lab's master log, a Google Sheet, can be the place where colony records are
entered; the database then has a copy of it. The main window says so in a line
above the tabs. Until the lab ends this (the cut-over), the database refuses these
entries, and the app does not offer them:

- a new animal, also as a pup, and an animal's project, sex, date of birth and
  notes;
- breeder pairs, litters and protocols, and which protocol an animal is on;
- births and endpoints: adding, correcting and retracting them;
- the variables *marking*, *lab member*, *slide box* and *housed with which
  non-littermates* of an animal, and *data log number* of a project.

Enter them in the master log. They are here after the next copy:
[The master log during the transition](https://github.com/dstolz/CarasLabDB/wiki/Master-Log-for-Members).

Everything else is entered here as usual, the
[approved numbers](#approved-numbers) too. If the window still shows the line
after the cut-over, press **Refresh** (Ctrl+R).

## Breeder pairs

On the **Breeder pairs** tab. Give the **Pair code** as the colony writes it, the
dam and the sire (their subject ids) and the day the pair was set up. When the
pair is retired, edit it and fill in **Retired on**. The code cannot be changed
later.

## Litters

On the **Litters** tab. Give the **Litter id**, the pair, the number of the litter
of that pair, the day it was born, how many pups the record counts, and the
planned wean date.

## Pups

The lower part of the litter form registers pups. It works for a new litter and,
with **Edit / Supersede**, for a recorded one.

1. Type **How many**.
2. Check the ids. The database gives the next ones in sequence, for example
   `SUBJ-ID-0123` and `SUBJ-ID-0124`, and they cannot be typed.
3. Fill in sex and birth weight if you know them, and choose the project.
4. Press **Save**.

Each pup becomes an animal with its birth event. The date of birth and the
parents come from the litter and its pair. The litter's own pup count is not
changed.

If someone else registered animals in the meantime, the app shows the ids that
are next now and asks you to look again.

## Protocols

On the **Protocols** tab: code, title, description, the day it was approved and the
last day it is in force. Whether it is expired is worked out by the database.

## Approved numbers

On the **Protocols** tab, select the protocol, press **Add colony record…**
(Ctrl+Shift+B) and choose **Approved number**. This also works for a protocol
that has no number and no animal yet, which the **Protocol use** tab does not
list. On the **Protocol use** tab, select a row of the protocol and press
**Edit / Supersede**. Either way, choose the species and give the approved number. A number
is never removed; a species that is no longer allowed is set to 0. The tab shows
how many animals were used and how many remain.

## Put an animal on a protocol

On the **Subjects** tab, select the animal and press **Add colony record…**
(Ctrl+Shift+B). Choose the protocol and, if the record gives it, the date.

To move an animal to another protocol, do the same with the new one. The earlier
assignment stays in its history.

## Withdraw an assignment

Only for one entered in error. On the **Assignments** tab, select it, press
**Withdraw…** (Ctrl+Delete) and say why. It stays in the log, marked withdrawn, and
the assignment before it counts again. A withdrawal is permanent.

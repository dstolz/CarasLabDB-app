# Adding and editing records

## How the forms work

- Nothing is written while you type. **Save** (Ctrl+S) saves; **Cancel** (Esc)
  writes nothing. A form that only asks you to choose something, such as the
  type of a new event, has **OK** instead.
- A change first shows a list, *old value → new value*. **Save** writes it;
  **Go back** returns to the form with everything you typed.
- A field you empty is cleared. A field you do not touch is not written again.
- Numbers use a period: `71.9`. A comma is refused, never guessed.
- If the database refuses something, the form stays open and shows its reason.
- A change never overwrites what another person saved while your form was open:
  see [Someone else changed it](When-a-Save-Fails#someone-else-changed-it).

Projects, animals, sessions and colony records are changed in place, and the
database keeps every earlier value. An event is not changed: it is
[corrected](Correcting-and-Retracting).

## Projects

**Add Project** (Ctrl+Shift+P), or **Edit / Supersede** (Ctrl+D) on the Projects
tab, opens one window with three parts.

- *Details*: name, protocol IDs, start date, description, notes. **Save details**
  (Ctrl+S) writes them. Untick **offered for new subjects** when the project is
  finished: it stays in the database and is no longer offered.
- *People*: choose a person, pick or type a role, press **Set**.
- *Links and files*: give a title and an address, press **Save link**. **New**
  empties the boxes for another one. **Open** shows a web link in the browser.

**Remove** takes a person or a link off the project, after asking. The document
itself is not touched. A new project can have people and links once its details
are saved.

## Subjects

**Add Subject** (Ctrl+Shift+S). The **Subject id** is written the way the lab
writes it, for example `SUBJ-ID-0123`. It is permanent: only an administrator
can rename an animal. Choose the project and the species; sex is M, F or U
(not determined).

To change an animal, select it and press **Edit / Supersede** (Ctrl+D).

While colony records are entered in the lab's master log, **Add Subject** is grey,
and an animal's project, sex, date of birth and notes are shown but cannot be
changed here: see
[While the master log is in use](Colony-and-Protocols#while-the-master-log-is-in-use).

Pups of a recorded litter are better added
[with the litter](Colony-and-Protocols#pups): their ids, date of birth and
parents are then filled in for you.

## Sessions

**Add Session** (Ctrl+Shift+N). A session belongs to one animal and has a
**Label**, the id of the storage location its folder is on (**Storage root id**)
and the folder below it (**Relative path**). The animal of a session cannot be
changed afterwards.

## Events

**Add Event** (Ctrl+Shift+E) first asks for the type: birth, surgery, recording,
behavior, husbandry, endpoint, histology or analysis. The form then has the
fields every event has (when, animal, session, notes) and those of that type.

**Occurred at** starts as now. Set it to when it happened.

Birth and endpoint are not in the list
[while the master log is in use](Colony-and-Protocols#while-the-master-log-is-in-use).

Weights of many animals are quicker in [Daily husbandry](Daily-Husbandry).
Observations made on a lab form are entered on the forms page in the browser:
see [Entering a session](https://github.com/dstolz/CarasLabDB/wiki/Entering-a-Session).

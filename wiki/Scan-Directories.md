# Scan directories

Some folders on lab storage are searched for new files by themselves, and what is
new is registered or reported. **Scan directories…** (Ctrl+Shift+D) lists those
folders. How the search works: [Files on the NAS](https://github.com/dstolz/CarasLabDB/wiki/Files-on-the-NAS).

## The list

Each row is a folder: where it is, how it is laid out, how often it is searched,
the last run, when the next is due, and how many files wait or are held. A
folder that is overdue is shaded; one that is off is grey.

Select a row to see its runs and its held files below, each with the reason. A
held file is one the search was not sure about; it waits for a person.

## Add or change a directory

Only the administrator, or someone given that right, can change the list. For
everyone else it is read only, and a line at the top says so.

- **New** (Ctrl+N) empties the form. Choose the storage location and give the path
  below it.
- **Every** is how often it is searched, **Hours** when it may be. Leave both hours
  empty for any time.
- **Min. age** is how long files must be unchanged before they are registered.
- **Mode**: **report** searches and registers nothing, **register** registers what is
  new and clear, **off** does not search. Start with **report**.
- **Save** (Ctrl+S) writes it.

A folder that has been searched keeps its place, layout and time zone. To change
those, turn it off and add another.

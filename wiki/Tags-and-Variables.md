# Tags and variables

A tag is a short label on a row, such as `stage:raw` or `auditory_cortex`. A
variable is a named value, such as *probe depth* = 1200 um. Projects, subjects,
sessions, events and artifacts can have both. The rows of the colony's tabs have
neither.

The rules of tags and variables are the database's:
[tagging.md](https://github.com/dstolz/CarasLabDB/blob/master/design_docs/tagging.md) and
[variables.md](https://github.com/dstolz/CarasLabDB/blob/master/design_docs/variables.md).

## Tags

Select a row and press **Tags…** (Ctrl+T). The first line names the row. Choose
the kind of tag on the left and pick or type the value.

| Button | What it does |
|---|---|
| **Add** (Ctrl+Enter) | adds the tag |
| **Set** (Ctrl+S) | replaces the value, for a kind that has one value at a time |
| **Remove** (Delete) | removes the tag selected in the list |

Typing alone writes nothing. The line under the boxes says what the chosen kind
allows: some take only values from a list, and some cannot be changed once set.
Tick **History** to see every tag ever added or removed.

## Variables

Select a row and press **Variables…** (Ctrl+L). Choose a variable, or select one
in the list to see its value, then type the new value and press **Save**
(Ctrl+S). A note is optional.

**Unset** (Delete) clears the value on this row, after asking. Tick **History**
to see every value it ever had.

A few variables cannot be set or cleared here
[while the master log is in use](Colony-and-Protocols#while-the-master-log-is-in-use);
the line below the boxes then says so.

The type and the units of a variable are fixed when it is defined and shown
beside the value.

## New variable

**New…** (Ctrl+N) defines a variable the lab does not have yet and sets its first
value on this row. Give a name, say whether it is a number or text, and give the
units. Look through the list first: two variables for one thing are hard to
compare later.

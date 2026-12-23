# Browsing and filtering

The filters are in the panel **Search & Filter**, left of the tabs. They all
apply together, and they stay when you change tabs. **Apply** (Enter) runs them;
**Clear** (Esc) empties them all.

## Quick subject search

Type part of an animal's id, for example `0123`. Tick **regex** to have it read
as a regular expression. It looks at the animal of a session, event, file or
assignment, and at both parents of a breeder pair. Tabs without an animal
ignore it.

## Tags filter

Tags separated by spaces must all be on the row. A minus in front excludes.

| You type | Shows |
|---|---|
| `stage:raw` | rows with that tag |
| `stage:raw -qc:fail` | rows with the first and without the second |
| `topic:*` | rows with any tag of that kind |
| `auditory_cortex` | rows with that plain tag |

A tag the database does not know is refused with a message, so a typing error
cannot quietly hide or show the wrong rows. The rows of the colony's tabs carry
no tags; the filter is not applied there and the status line says so. The full
rules are in
[tagging.md](https://github.com/dstolz/CarasLabDB/blob/master/design_docs/tagging.md).

## Column filters

Four rows, each with a column, a way to compare and a value.

| Mode | Finds |
|---|---|
| **Exact** | the value itself |
| **Contains** | the text anywhere, upper or lower case |
| **Regex** | a regular expression, upper or lower case |
| **Range** | from the first value to the second |

The columns are chosen by their headings. Where the table shows a name, such as a
project, a person or a storage root, **Exact**, **Contains** and **Regex** find
the name, or the id behind it. **Range** compares the stored value.

A date is written `2026-12-01` and means that whole day, also as the end of a
range. Times are those of your computer's time zone.

## Headings and names

The tables head their columns in words, and a column that points at another record
shows its name: a project, a species, a storage root, a person, a session. A name
the database no longer gives is shown as the id.

Only what you see changes. **Export → WS** gives the columns under the database's
own names (`project_id`, `date_of_birth`, …) with the ids in them.

## Active only

With **Active only** ticked, the Events, Files and Assignments tabs show
what counts now. Without it they show everything that was ever recorded: earlier
versions, retracted rows and withdrawn assignments are there too, in grey.

## When a tab is cut off

A tab shows 5000 rows at most. The status line says *capped* when more match.
Narrow the filters to see or export all of them.

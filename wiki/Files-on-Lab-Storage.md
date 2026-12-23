# Files on lab storage

The database does not hold the files. It records where each one is, its size and
its checksum, a fingerprint of its contents. A file is recognised by that
fingerprint, never by its name alone. More about the files themselves:
[Files on the NAS](https://github.com/dstolz/CarasLabDB/wiki/Files-on-the-NAS).

**Locate file…**, **Copy of…** and **File disposition…** work on the row selected on
the **Artifacts** tab.

A *storage location* is a place such as a network drive. The app takes where it is
on your computer from the settings of the lab's programs. If that is empty or
wrong, type it or press **Browse…**.

## Locate a file

**Locate file…** (Ctrl+O) says whether the file is where it is recorded. It calls a
file missing only when the storage location can be reached and the folder can be
read. A drive that is not connected is said to be that, not a missing file.

If the file is missing, press **Find this file** (Ctrl+F). If you connected the
drive meanwhile, press **Check again** (Ctrl+R).

## Find missing files

Opened from *Locate a file* or from the [integrity report](Integrity-Report).

1. Check the storage location and the folder to look in. **Look in folder above**
   (Ctrl+Up) widens it.
2. Press **Search** (Ctrl+F). Searching only reads.
3. Read the result.

| Result | Meaning |
|---|---|
| **Verified match** | the same contents as the recording |
| **Multiple matches** | several identical copies: you choose which one counts |
| **Possible match** | could be it, but it was not read to the end; it cannot be used |
| **Different file** | the recording's name, other contents |
| **No match** | the whole folder was searched |
| **Search incomplete** | part of the folder could not be searched, so it may still be there |

4. Select a verified match and press **Update location…** (Ctrl+S). The app looks at
   the file once more and asks before it writes.

Only the database's record changes. The file itself is not touched.

A file recorded without its size is looked for by a name pattern: give one in
**Name pattern (optional)**.

## Copy or move files

**Copy / move files…** (Ctrl+M) copies or moves files, and their records follow.

1. *Find files*: choose the storage location and folder. **File names** takes a
   pattern of the whole name, and **Tags (optional)** finds only recorded files with
   those tags. Press **Find** (Ctrl+F).
2. *Where to*: choose the destination. **Create folder** (Ctrl+N) makes a new one.
   Choose **Copy** or **Move**.
3. Tick the files, then press **Copy files…** or **Move files…** (Ctrl+S) and check the
   question.

| In a name | Stands for |
|---|---|
| `*` | any text |
| `?` | one character |
| `#` | one digit |
| `[abc]`, `[!abc]` | one of these, none of these |
| `;` | or: `*.dat; *.mat` |

Every file is checked by its fingerprint after it was copied. Nothing is ever
overwritten, and the original of a moved file goes only once its copy is checked
and recorded. **Stop** (Esc) undoes the file being worked on and starts no other.
If a record cannot be written, that file's copy or move is undone.

A file the database does not know is taken only with
**Include files not in CarasLabDB**, and gets no record.

## Copies of a file

**Copy of…** (Ctrl+Shift+C) shows what the selected file is a copy of and which
copies were made of it. If two recorded files have the same contents, select the
other one, say which is the copy and press **Mark as copy…** (Ctrl+S). That record is
permanent. *Copy or move files* records its copies by itself.

## File disposition

**File disposition…** (Ctrl+Shift+F) records what became of a file. The row stays,
since it is still true that the file was made.

| Choose | When |
|---|---|
| **deleted** | the file is gone |
| **moved** | it is somewhere else, and has a row there: give that row's id |
| **replaced** | another file is at its place now |
| **restored** | the same file is back |

Give when it happened, and a note if you like. To look for a moved file and record
its new place in one step, use *Find missing files* instead.

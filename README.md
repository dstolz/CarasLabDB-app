# CarasLabDB-app

The MATLAB desktop app for the Caras Lab database: browse subjects, sessions,
events and artifacts; add and correct events; edit tags, variables, projects and
husbandry weights; check integrity; find and record missing files; copy or move
files with their records kept in step; manage the NAS directory searches. It is a person's tool (a programmatic `uifigure` app,
`@CarasLabDBApp`); it does not record anything through an outbox.

It needs the lab's PostgreSQL server (repository `CarasLabDB`) and the MATLAB
client of it (repository `CarasLabDB-client`, which this one holds as a git
submodule). MATLAB R2024b or later with the Database Toolbox.

## Clone

```
git clone --recurse-submodules https://github.com/dstolz/CarasLabDB-app.git
```

In a clone made without `--recurse-submodules`: `git submodule update --init`.

## Start

In MATLAB, in this folder (or with it on the path):

```matlab
startCarasLabDBApp
```

It puts this repository and the client on the path and opens the app, which asks
for the server and your login. `startCarasLabDBApp(db)` uses a `CarasLabDB`
connection you already have. See `examples/carasLabDBApp_demo.m`.

## Tests

```matlab
addpath("tests"); run_matlab_tests
```

On Windows, `tests\Run-MatlabTests.ps1` runs them in a MATLAB on a desktop that
is never shown (`-Visible` to watch; `-PrefDir` for the MATLAB preferences
folder):

```
tests\Run-MatlabTests.ps1 -Admin postgres TagGuiTests FileRecoveryTests FileTransferTests
```

The GUI tests need a database: set `CARASLABDB_MTEST_ADMIN` (or pass `-Admin`);
the scratch database is created and dropped by the client's `LabScratchDb`, with
`schema.sql` and `grants.sql` from the CarasLabDB checkout named by
`CARASLABDB_SERVER_DIR` (default: a folder `CarasLabDB` beside this repository).
`python tests/check_matlab_syntax.py` parses the files with Octave.

## Working on it

See [CLAUDE.md](CLAUDE.md) (the app's rules and the boundary with the server and
the client) and `external/CarasLabDB-client/docs/architecture.md`.

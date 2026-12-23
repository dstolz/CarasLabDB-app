# CarasLabDB-app

The MATLAB desktop app for the Caras Lab database: browse subjects, sessions,
events and artifacts; add and correct events; edit tags, variables, projects and
husbandry weights; check integrity; find and record missing files; copy or move
files with their records kept in step; manage the NAS directory searches; ask
the database questions in plain language in a chat that only reads. It is a person's tool (a programmatic `uifigure` app,
`@CarasLabDBApp`); it does not record anything through an outbox.

It needs the lab's PostgreSQL server (repository `CarasLabDB`) and the MATLAB
client of it (repository `CarasLabDB-client`, which this one holds as a git
submodule). MATLAB R2024b or later with the Database Toolbox. The chat also
uses the [MATLAB AI Agent SDK](https://github.com/matlab/matlab-ai-agent-sdk)
(a second submodule, `external/matlab-ai-agent-sdk`; a Research Preview,
pinned to one commit) and the server's MCP server on the computer (below).

The code version is in [VERSION](VERSION) and in the Explorer window's title:
the last two digits of the year and a capital letter, **27A** first, then 27B,
and 28A the first of 2028 (`CarasLabDBApp.Version`). The server and the client
use the same scheme.

How to use it, task by task, is in the
[wiki](https://github.com/dstolz/CarasLabDB-app/wiki); **Help** (F1) in any window
of the app opens the page about that window. The pages are the files of
[`wiki/`](wiki/Home.md).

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

## Ask the database (chat)

**Ask…** (Ctrl+Shift+A) opens a window where a language model answers
questions about the database. It only reads, and every tool call it makes is
listed beside the conversation with the arguments sent and the result exactly
as the database returned it. An answer is the model's account of those
results: check its values there.

What it needs on the computer:

1. The server's MCP server, which serves the read-only tools: Python 3.10 or
   later, then `pip install <CarasLabDB checkout>\mcp-server` (in a virtual
   environment if you like). Its command is `caraslabdb-mcp`, or the full path
   of `caraslabdb-mcp.exe` in that environment. See the CarasLabDB repository's
   `design_docs/mcp-server.md`, section 5, *A desktop agent on a workstation*.
2. A login that inherits `lab_ro` and nothing more (the administrator creates
   it; never your own `lab_rw` login). Its password goes in your password file,
   `%APPDATA%\postgresql\pgpass.conf`
   (`host:port:database:login:password`), never in the app.
3. An API: OpenAI's, any API compatible with OpenAI's (give its base URL), or
   a local Ollama. **Your questions and the rows the tools return are sent to
   that API** (the window's status line names it); with Ollama they stay on the
   computer. The API key is kept in your MATLAB vault (**API key…**, which uses
   `setSecret`), never in the app's settings.

**Settings…** holds the API, the model (none is chosen for you), the base URL,
the server's command, the read-only connection (e.g. `host=labserver
dbname=lab user=lab_chat`), the time-out and how many rounds of tool calls one
question may take. The chat starts the server with `--require-read-only-role`,
so a login that can write is refused, and it starts only when every tool the
server lists says that it only reads.

## Tests

```matlab
addpath("tests"); run_matlab_tests
```

CI runs them on Linux (`TagGuiTests` on R2025a for a pull request, on all three
releases for `main`), and the database-free ones on Windows too.

On Windows, `tests\Run-MatlabTests.ps1` runs them in a MATLAB on a desktop that
is never shown (`-Visible` to watch; `-PrefDir` for the MATLAB preferences
folder):

```
tests\Run-MatlabTests.ps1 -Admin postgres TagGuiTests FileRecoveryTests FileTransferTests ChatTests
```

In CI the Linux R2025a job also prints pictures of the app's windows into its
log; `python tests/screen_to_log.py --decode LOG FOLDER` writes them out as PNGs.

The GUI tests need a database: set `CARASLABDB_MTEST_ADMIN` (or pass `-Admin`);
the scratch database is created and dropped by the client's `LabScratchDb`, with
`schema.sql` and `grants.sql` from the CarasLabDB checkout named by
`CARASLABDB_SERVER_DIR` (default: a folder `CarasLabDB` beside this repository).
`python tests/check_matlab_syntax.py` parses the files with Octave.

## Working on it

See [CLAUDE.md](CLAUDE.md) (the app's rules and the boundary with the server and
the client) and `external/CarasLabDB-client/docs/architecture.md`.

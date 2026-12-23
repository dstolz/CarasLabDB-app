# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) and other coding agents
working in this repository. `AGENTS.md` points here.

## What this repo is

`CarasLabDB-app`: the MATLAB desktop app (`@CarasLabDBApp`) for the Caras Lab
database. It was split from `dstolz/CarasLabDB` on 2026-12-15; the contract of
the split is `external/CarasLabDB-client/docs/architecture.md` (read it first;
where another document disagrees with it, that one is right). The server is not
live yet, so nothing here keeps backward compatibility.

Layout:

- `startCarasLabDBApp.m`: the one entry function. It puts this repository and
  the client (through `useLabClient`, never `genpath`) on the path and opens the
  app; with the submodule missing it says to run `git submodule update --init`.
  `startCarasLabDBApp(Open=false)` only sets the path (the tests use it).
- `@CarasLabDBApp/`: the app, a class folder.
- `CarasLabDBChatTool.m`: the chat's tool class (a subclass of the SDK's
  `aisdk.tool.MCPTool`; below).
- `external/CarasLabDB-client/`: the client, a git submodule (`@CarasLabDB`,
  `+labclient`, the Python and R packages, the shared test fixtures).
- `external/matlab-ai-agent-sdk/`: the MATLAB AI Agent SDK (MathWorks, a
  Research Preview), a git submodule pinned to one commit, used only by the
  chat. `startCarasLabDBApp` puts its root on the path when it is there
  (never `genpath`); without it everything but the chat works.
- `tests/`: `tests/matlab` (`TagGuiTests`, `FileRecoveryTests`, `FileTransferTests`,
  `ChatTests`, `InterfaceTests`, `VersionTests`, `alertSpy/`), `tests/gallery` (pictures of the
  windows, below),
  `run_matlab_tests.m`, `Run-MatlabTests.ps1`, `setup_test_paths.m`,
  `check_matlab_syntax.py`, `screen_to_log.py`.
- `examples/carasLabDBApp_demo.m`.
- `VERSION`, `tools/code_version.py`: the code version (below).

## Code version

The app's code has a version: the last two digits of the year and one capital
letter. **27A** is the first (the launch, January 2027), then 27B, 27C, ...,
and 28A the first of 2028. The server and the client use the same scheme,
each with a version of its own.

- `VERSION` at the root states it and `CarasLabDBApp.Version` repeats it (the
  Explorer window shows it in its title); `python tools/code_version.py` (CI)
  fails when the two differ, `--set 27B` writes both, and `VersionTests`
  holds the constant to the file in MATLAB.
- **It is advanced only when the repository's owner says so**, never as part
  of another change and never by an agent on its own.
- It is not the interface version of the client the app asks for (`needed` in
  `startCarasLabDBApp`, the client's `labclient.Api.Version`), and the app
  decides nothing by it.

## Boundary rules

- **CarasLabDB (the server) is never a submodule, a subtree, a copy or a path
  here.** Nothing in this repository looks for a checkout of it, except the
  tests, which take `schema.sql` and `grants.sql` from the folder named by
  `CARASLABDB_SERVER_DIR` (default: a folder `CarasLabDB` beside this
  repository) through the client's `LabScratchDb`. That is a test input only.
- The client is used only as the submodule `external/CarasLabDB-client`, put on
  the path by `useLabClient` (one copy of `+labclient` per MATLAB). Never edit
  inside the submodule and never add it with `genpath`.
- The app holds no SQL of its own beyond what it sends through `CarasLabDB`
  and its read methods, and no table or column name that the client does not
  already expose; a need the client cannot meet is a change to the client.
- **A missing client method is added in `dstolz/CarasLabDB-client` by its own
  pull request**, and only then the pin of the submodule moves here (a commit
  that updates `external/CarasLabDB-client` and, where needed, raises `needed`
  in `startCarasLabDBApp`). Never customize the client for the app: no
  app-specific method or option there.
- The app is a person's tool, not a tool that records through an outbox: it
  registers no tool with `labclient.Sync` and writes nothing to the client's
  outbox. It reads the computer's client settings and storage roots
  (`labclient.Settings`, `labclient.Roots`) only to find a mounted file.
- Tests are run on Windows 11; no other platform is added unasked. CI runs the
  Octave syntax check, the MATLAB tests on Linux and the database-free ones on
  Windows too. `TagGuiTests` runs on R2025a for a pull request and on all three
  releases for a push to `main`. CI takes the server's schema from the server
  branch named like the branch under test when there is one.
- The SDK is used only as the submodule `external/matlab-ai-agent-sdk`. Never
  edit inside it; its pin moves by a commit of its own here, after
  `ChatTests` pass with the new commit (its APIs may change between commits).
  The chat subclasses `aisdk.tool.MCPTool` and relies on `aisdk.AIAgent`
  handing a string tool result to the model as it is; a new SDK commit is
  checked against both (`ChatTests` does).
- The chat starts the server's MCP server (`caraslabdb-mcp`) as a program, by
  the command its user sets; it never looks for a checkout of the server. It
  relies on that server's `--require-read-only-role` and `--conninfo`, on
  every tool carrying `readOnlyHint`, and on the result's text content being
  the exact JSON of the rows (the server's `design_docs/mcp-server.md` §5, *A
  desktop agent on a workstation*). The chat does not use the app's own
  connection or the client.
- The server's documents named in the rules below (`design_docs/forms.md` and
  the like) are in the `CarasLabDB` repository.

## The MATLAB interface of the app (`@CarasLabDBApp`)

Rules moved from the CarasLabDB repository's CLAUDE.md, in their wording
there. `CarasLabDB` in them is the class of the client, `lab.*` the server's
schema.

- The GUI (`@CarasLabDBApp`, a programmatic `uifigure` app, not App
  Designer) has a Projects browse tab and a project editor
  (`showProjectEditor`: Add Project, Ctrl+Shift+P, or Edit, Ctrl+D, on a
  project row) that holds a project's details, its people with their roles
  and its links in one window: Save details (Ctrl+S) adds the project or
  writes the changed details after `confirmChanges`; Set and Save link write
  one person or one link (an edit is confirmed, an add is not); Remove asks
  first; a new project gets people and links once its details are saved;
  Open hands only http(s) links to the browser. It adds per-row editors for tags (Ctrl+T) and variables (Ctrl+L), a
  retract action (Ctrl+Delete), a file-disposition dialog (Ctrl+Shift+F), a
  daily husbandry entry grid (Ctrl+H; a typed weight orange below 85% of
  the subject's baseline, red at 80% or lower, exactly, by
  `CarasLabDBApp.weightBand`), a NAS-directory dialog (Ctrl+Shift+D,
  toolbar "Scan directories…", `showScanDirectoriesDialog`: the list with its
  schedule, a form for `addScanDirectory` / `updateScanDirectory` (an existing
  directory's update sends only the fields edited since the form was loaded,
  never a stored value the form shows trimmed) -- interval and minimum age as
  number and unit, hours `HH:mm`, root / path / layout / time zone disabled
  once the directory has runs -- and tabs of its runs and held files; Ctrl+S,
  Ctrl+N, Ctrl+R, Esc; read-only unless `canEditScanDirectories`) and an
  integrity view (Ctrl+I) with File disposition… (Ctrl+Shift+F) and Find files… (Ctrl+F,
  `showFindFileDialog`, window "Find missing files": lists a mounted
  storage root folder by folder, reads only candidates -- files of a
  missing file's size, narrowed by an optional file-name regex, which is
  also how a file with no recorded size is looked for -- matches by
  checksum only, shows a progress window with counts, bytes, time and Stop
  for every phase, and records a move or an `ok` check after a
  confirmation). Missing-file recovery is one path, in plain language:
  Locate file… (Ctrl+O, Files tab, `showFileAccessDialog`) says
  whether the selected file is where it is recorded, by
  `CarasLabDBApp.fileAccess` (database-free: "missing" only when the
  storage root is reachable, not empty, not another root's marker, and the
  file's folder can be listed; otherwise `unavailable` / `root_empty` /
  `wrong_root` / `folder_unreadable` / `access_denied`, never "missing"),
  follows recorded moves, and its Find this file opens the same
  `showFindFileDialog(MountPath=, SearchFolder=)` in the deepest folder
  still there. Rules a change must keep: a result is classed by
  `CarasLabDBApp.recoveryVerdict` (Verified / Multiple / Possible /
  Search incomplete / No match; a name or size alone is never a match,
  and a search with an unlistable folder, a Stop, or the root gone during
  it is never "No match"); only a verified match can be recorded; with
  several identical copies the confirmation's answer is "Use this copy";
  the file is looked at again (exists, same size and modification time
  as when it was hashed) before anything is written, and that look is
  repeated after the person confirms; the modification time kept as "when
  it was hashed" is the one taken before the read, and a read during which
  the size or modification time changed is refused (`changedWhileRead`); the
  confirmation and
  the summary say that only the database's record changes, never the
  file; what the file's recorded checks say is `CarasLabDBApp.checkHistory`'s
  (database-free): a row of `getArtifactVerifications` is one result, its
  `verified_at` when that result was first found and `last_verified_at` the
  latest check that found it again, so "latest check" and "last found" (the
  note a move starts with too) are `last_verified_at` / `last_verified_login`
  and only "not found from" is `verified_at`; a listed file's size is taken
  one per entry (`CarasLabDBApp.entryBytes`: an entry `dir` gives no size
  is never a candidate and is never taken). Copy or move files (Ctrl+M, toolbar "Copy / move files…",
  `showFileTransferDialog`, window "Copy or move files") finds files below a
  folder of a mounted storage root (optionally its subfolders) by a
  simplified name pattern (`CarasLabDBApp.namePattern`: `*`, `?`, `#`,
  `[abc]`, `[!abc]`, `;` between alternatives, the whole name; or a regular
  expression) and/or the browse tabs' tag grammar (recorded files only), and
  copies or moves the ticked ones into a destination folder, which it can
  create; it never deletes and never overwrites. Rules a change must keep:
  every file goes through `CarasLabDBApp.transferFile` (database-free): a
  copy is written to a hidden temporary name, read back and renamed into
  place only when its checksum is the original's and, for a recorded file,
  the recorded one; a move within one volume is a rename followed by a read
  of the file at its new place; the record is written (through the
  caller's function) only once the bytes are verified at the destination,
  and if it fails the transfer is undone; a move to another volume removes
  the original only after its copy is verified and recorded, and only if
  the original is unchanged. Records: a move is `recordArtifactMove` and a
  copy `recordArtifactCopy` (each one transaction: the row at the new place
  copied as stored from the source's, the `ok` check, the `moved`
  disposition or the `lab.artifact_copy` record, and the source's tags and
  variables carried onto it, overwriting nothing there; what was not
  carried is shown in the file's Status, not in the Command Window); a record whose size is not
  the file's, whose checksum is blake3, or that shares its file with another
  record is not taken; a file not in CarasLabDB gets no record, and its move
  is undone if CarasLabDB records those bytes at its place after all. A
  destination where CarasLabDB has an active record is refused. The
  destination's storage root is judged as the searched one is
  (`CarasLabDBApp.destinationRootProblem`, database-free, on `fileAccess`):
  a folder that cannot be reached, is empty or holds another root's marker
  is refused with its reason before anything is copied, and is looked at
  again before each file; a destination folder below it that does not exist
  yet may still be made. The records the window reads are the current ones
  whatever "Active only" is (`ActiveOnly=true` with every `PresentOnly=true`).
  Progress (bytes, speed, time taken and left, Stop) is shown in the window;
  a Stop ends the run with its summary wherever it lands, the file not
  started left "Not started". Copy
  of… (Ctrl+Shift+C, Files tab, `showArtifactCopyDialog`, window
  "Copies of a file") shows what the selected file is a copy of and the
  copies made of it (`getArtifactCopies`), lists the other current records
  of the same bytes (same checksum and algorithm) at other places, and marks
  one pair a copy and its source (`markArtifactCopy`, either direction)
  after a confirmation; the database's refusal is shown as it is. In the tag editor the Delete key removes only a tag selected in the
  list (the Remove button also takes the typed one). `fileChecksum(ProgressFcn=)`
  reports bytes read per chunk, and a file not read whole to the size it had
  when the read began is `CarasLabDB:fileReadIncomplete`. Ctrl+? lists the shortcuts. Its settings persist
  through `getpref`/`setpref` (`loadPrefs`/`savePrefs`).
- **How the windows are laid out.** The main window has three named rows of
  actions above the filters and the tabs: *Add* (Project, Subject, Session,
  Event, colony record, in the order of the tabs; then Husbandry…, and
  Shortcuts and Help at the end), *Selected row* (Edit / Supersede, Tags…, Variables…; *Its file*:
  Locate file…, Copy of…, File disposition…; Retract… last, apart from the
  everyday ones) and *Tools* (Copy / move files…, Scan directories…;
  Integrity…, Ask…; and, directly above the tabs, *This tab*: Refresh, Export →
  WS, Active only). Rules a change must keep: a new action goes into the row of
  what it acts on. A button that has no row to act on, on the tab shown, is
  disabled and its tooltip says why and where it works: `CarasLabDBApp.rowAction`
  (database-free) is the one place, by the tab and never by the selection, and
  the shortcut still answers in an alert; on Assignments Retract… reads
  Withdraw…. What holds for the whole window is a notice row directly above the
  tabs, which has no height while there is nothing to say. Every button says its shortcut in its tooltip. The
  foot of a window is: its own tools, Refresh, Shortcuts, Help, Close or
  Cancel, and at the far right the main button, in bold (where the main button
  belongs to a form, as Save in the variables editor, it stays beside its
  fields, bold too). A shortcut added to a
  window's `KeyPressFcn` is added to `showShortcutHelp` (`InterfaceTests`
  compares the two).
- **What the tables and labels say.** A registered file is a **file** on the
  screen (the tab reads Files); "artifact" is the database's word and stays
  in column names, the client's methods, the app's internal keys (the tab
  "artifacts") and, where a message quotes an `artifact_id`, it says "file
  record" (`CarasLabDBApp.kindWord`). A browse tab's headings and its Column
  filters drop-downs are words from `CarasLabDBApp.columnHeading`, the one
  table (a column it does not know keeps its name; the drop-down's value stays
  the column's name). A reference to another record shows that record's name
  (`referenceColumn`, `displayRows`; one read per kind, never one per row, a
  name that cannot be read leaves the id). Only the display changes: the
  table's `UserData` keeps the rows as read, which Export -> WS gets (column
  names and ids), a tab's own key is never replaced, and a filter on such a
  column takes the name or the id. A form's main button (`pFormDialog`) reads
  Save when its answer is written, OK only when it just chooses.
- **Colours.** No colour of text or background is written outside
  `CarasLabDBApp.themeColors(fig)`, which gives them for the window's light or
  dark theme (R2024b has none: light). A window keeps the colours it was opened
  with. A new one is added there for both themes, with its contrast pair in
  `InterfaceTests`.
- **Help.** Every window has **Shortcuts** (Ctrl+?, `showShortcutHelp`: a window
  of its own over the one it belongs to, the list as a table of two columns, the
  keys and what they do, by `CarasLabDBApp.shortcutRows` from the lines kept in
  `showShortcutHelp`; never an alert, which is too narrow for it) and
  **Help** (F1, `CarasLabDBApp.openHelp(topic, fig)`), which opens that window's
  section of the app's wiki in the browser. The wiki is the folder `wiki/`, exactly
  what the GitHub wiki holds; `wiki/help-topics.json` maps each topic (`app.husbandry`)
  to a page and a heading's anchor, and `CarasLabDBApp.helpUrl` reads it. Rules a
  change must keep: a new window gets a topic, a section in the wiki and an entry in the
  map, a form through `pFormDialog`'s last argument; a change of a label, a shortcut or
  of what a window does is made in the wiki in the same change; a heading the map
  names keeps its text, or the map moves with it. In the wiki bold is for texts of
  the app only, examples are gerbils and ids like `SUBJ-ID-0123`, nothing planned is
  described, what the database is stays in the server's wiki (a link), and no real
  person, protocol, host or path is named: the wiki is public. `python
  tests/check_wiki.py` (CI) checks it; `--write-shortcuts` writes the shortcut page
  from `showShortcutHelp`. Only https addresses made by `helpUrl` are opened, with
  nothing of the data in them. `CarasLabDBApp.helpSettings(Enabled=false)` switches it
  off for a computer without internet access; it and `BaseURL=` are in the app's
  preferences. A test never opens a browser (`alertSpy/web`).
- **Icons** are the app's own drawings, `@CarasLabDBApp/icons/<name>.svg`: plain
  shapes, 16 by 16 pixels, no text, in mid-tone colours that show on a light
  and on a dark window. A button gets one with `CarasLabDBApp.withIcon(b, name)`
  and keeps its text; a missing file leaves the button without one. One action
  has one icon in every window; Close and Cancel have none. No third-party icon
  set. Every file there is used and every name used has its file
  (`InterfaceTests`).
- **A failed save and another person's change.** An error does not mean that
  nothing was stored. The event editor mints the event's id once per form
  (`EventId=`; a correction passes it in `EventOverrides.event_id`), asks the
  database for that id before saying anything, and says "Nothing was saved"
  only when it is not there (`CarasLabDBApp.saveOutcome`). The husbandry grid
  mints one event id per row when it opens and every Save sends the whole
  grid, blank rows too, with those ids (`EventIds=`), so a sheet is stored
  once however often Save is pressed; an id is never minted again, not even
  for the rows saved by themselves. After an error it says that the outcome
  is not known, what the database holds of the sheet and that Save can be
  pressed again (`batchOutcome`), never "Nothing was saved". A stored sheet
  that differs from the screen (`CarasLabDB:idConflict`) is shown against it
  (`batchConflict`): a stored reading is corrected in the event editor, never
  from the grid, and only the readings not stored may be saved, once the
  person says so. The confirmation lists the husbandry
  weights already recorded that day, as information. Every edit in place
  (subject, session, colony records and approved numbers, a project's
  details, roles and links, scan directories) is sent with the client's
  `Expect=`: for every column it writes, the value the form was loaded with,
  made by `CarasLabDBApp.expectedValues` from the row as the getter read it
  (never from a converted copy, in which NULL and "" look alike), and the
  database writes only while the row holds them. That is what protects the
  write; a new edit in place passes it too (`InterfaceTests`). Its refusal
  (`CarasLabDB:rowChanged`) is shown in one place, `CarasLabDBApp.tellStale`:
  loaded, held now and typed for each column that differs, Reload form or
  Keep editing, never a retry without the person. An approved number is
  expected too where the species has none yet, so the second of two first
  numbers is refused. Before the confirmation's answer is written the row is
  also read again (`checkUnchanged`, `rowConflicts`): the early check, which
  catches most cases with its own message, and protects nothing by itself.
- **The colony** (database-design.md §3.11): the browse tabs Protocols
  (with `is_expired`, read through `lab.fn_protocol_expired`), Assignments
  (`protocol_assignment_current`, or `protocol_assignment_history` when
  Active only is off, earlier and withdrawn rows greyed), Protocol use
  (`lab.protocol_usage`), Breeder pairs and Litters, read as the client's
  colony getters read them (a tab's `Source` is an internal FROM item, never
  text a user typed; the quick subject search looks in a tab's
  `SubjectCols`, a pair's dam and sire). `showColonyEditor`: Add colony
  record… (Ctrl+Shift+B, of the tab shown, else asked; on Subjects it puts
  the selected subject on a protocol; on Protocols with a protocol selected
  it asks: a new protocol or an approved number of that one), Edit (Ctrl+D)
  of a pair, litter, protocol or approved number, and Withdraw (Ctrl+Delete
  on Assignments). The approved-number form is one, reached from both tabs, so
  that a protocol with no number and no animal (no row on Protocol use) can
  get its first.
  Rules a change must keep: an edit writes only the fields changed, clears
  an emptied one, and is confirmed with old and new values before anything
  is written, as the subject editor does; the key of a pair, litter or
  protocol is set only when adding; an approved number is never removed; an
  assignment is never edited (a move is a new assignment, an assignment
  entered in error is withdrawn with its reason); a date the record does
  not give is left empty, never made up; "expired" and the counts are the
  database's. The litter form (add and edit) also registers pups
  (`pPupsSection`, the forms page's pups part): a new litter's in one step
  with it (`addLitter(Pups=)`), a recorded one's after its changes
  (`addLitterPups`; when the pups are refused the form stays open and says
  that the litter's changes are saved). Their date of birth, parents and
  default species are the database's, and so are their ids (`CarasLabDB.nextPupIds`; the app holds no
  rule about ids and puts none together): never typed, shown before anything
  is written and looked up again at the save (when they are taken by then the
  rows get the ones that are next now and the user is asked to look); the
  litter's own pup count is never worked out from them. The rows of these tabs carry no tags or variables: the Tags
  field is not applied there (the status line says so), and Ctrl+T / Ctrl+L
  say why. The forms page (the server's `web/forms`, Colony tab) changes the
  same records; the dashboards show them.
- **Where the colony is entered** (`lab.colony_entry`, the server's
  `design_docs/master-log-sync.md`): while `CarasLabDB.getColonyEntry` is
  `"master_log"` the database refuses what the lab's master log holds, and the
  app says so before anyone types. Rules a change must keep:
  `CarasLabDBApp.colonyOffers(enteredIn, action, what)` (database-free) is the
  one list of what is not offered then, and follows the server's
  `lab.fn_colony_entry_guard`; what it does not name is offered, the approved
  numbers above all (so Add colony record… stays on the Protocols tab, where
  it opens only the approved-number form). `rowAction` asks it for the main
  window's buttons
  (disabled, the reason in the tooltip; the shortcut gives it in an alert,
  `pEnteredElsewhere`), the event editor for births and endpoints (not among
  the types, not corrected), the retract dialog for them, the subject editor
  for the four fields it shows disabled (a spec's `Editable` and `Why`), the
  variables editor for five variables. A label above the tabs (Tag
  `colony:notice`) says it once. It is read when the app opens, at Refresh
  (Ctrl+R) and after a refusal, never on a timer, and an answer that cannot be
  read closes nothing: the database decides. It is the same for every login,
  the owner's too, who is not refused elsewhere. A write refused with
  `CarasLabDB:colonyInMasterLog`, or a correction with
  `CarasLabDB:entryWithdrawn`, is shown by `pTellRefusal`: one alert with the
  database's sentence and hint (`CarasLabDBApp.refusalText`), never "Nothing
  was saved: …", the form left open; a new write of anything on that list hands its
  error to it first. A form entry (`observation`) that was withdrawn is not
  opened for a correction: it stays withdrawn.
- **Ask the database** (Ctrl+Shift+A, toolbar "Ask…", `showChatWindow`, window
  not modal, closed with the app): a language model answers questions with the
  read-only tools of the server's MCP server, through the MATLAB AI Agent SDK
  (an OpenAI-compatible API or Ollama). Rules a change must keep:
  - **It cannot write.** The server is started with
    `--require-read-only-role --conninfo <the read-only login>`
    (`CarasLabDBApp.chatServerCommand`); the connection is refused with a
    password in it or without a login (`chatConnectionProblem`); the chat
    starts only when every listed tool has `readOnlyHint: true`
    (`chatReadOnlyProblem`) and a first call (the first tool that needs no
    argument, `limit` 1) is answered. Tools are called without asking
    (`ApprovalRequest` never) because of those checks. The model gets no
    SQL, and the app's connection is not used.
  - **The model is given the server's text, never a re-encoding.** Every
    tool is a `CarasLabDBChatTool`, whose result is the text content of the
    server's answer (`chatResultText`), passed to `aisdk.AIAgent` as a
    string. The SDK's own `MCPTool` result is the answer as `jsondecode`
    gave it, which `AIAgent` encodes again: keys renamed (`probe depth` to
    `probeDepth`), one-element lists unwrapped, integers above 2^53 rounded;
    `structuredContent` is never used. A result the server marks as an
    error, or one with content that is not text, is thrown, never passed on
    as a result.
  - **Every call is shown as it was made.** The list beside the
    conversation has each call's number, tool, rows and whether it was
    `TRUNCATED`; a selected call shows the arguments as `MCPClient.callTool`
    encodes them and the result as the server returned it; the conversation
    marks where each call was made; Export (Ctrl+E) gives `chatResults` and
    `chatConversation`. Only `row_count` and `truncated` are read from a
    result (for that list); values are always shown as the server's text.
  - **A stopped or failed question is taken out** of the agent's messages
    (they are put back as they were before it) and marked in the window. So
    is one stopped after the model's last text. Stop (Esc) acts when the
    model next sends text or before the next tool call. Reaching
    `MaxIterations` is said in the answer.
  - The API key is in the MATLAB vault (`setSecret` / `getSecret`, name
    "CarasLabDBApp chat API key"), never in prefs; the settings
    (`obj.Prefs.Chat`: Api, Model, BaseURL, ServerCommand, Connection,
    TimeOut, MaxIterations, Geometry) choose no model; the status line says
    where questions and results are sent.
  - The instructions are `chatSystemPrompt`: only from the results, every
    value as returned, a truncated result said to be one and never counted
    as a total, computations shown, tools named.

## MATLAB coding conventions (enforced, not optional)

- Target **MATLAB R2024b or later** (developed on R2025a; the database-free code and GUI were checked on R2024b).
- Parse all function inputs with the `arguments` block syntax (Name=Value
  style throughout this codebase).
- `arguments` default values are validated eagerly (R2024b and later), so
  `double {mustBeInteger} = NaN` fails even when the argument is omitted —
  use `double {mustBeInteger, mustBeScalarOrEmpty} = []` for optional
  integer scalars (see `NChannels` in multiple files for the pattern).
- Split large methods into their own file under `@CarasLabDB/`, signature
  declared in `CarasLabDB.m`'s `methods` block — do not grow
  `CarasLabDB.m` itself with large method bodies.
- Any official MathWorks toolbox may be assumed available (this project
  relies on Database Toolbox).
- Use `getpref` and `setpref` to store user-specific configuration for all GUIs.
- All GUIs should be efficient and intuitive --- avoid unnecessary clicks.
- All GUIs should include keyboard shortcuts for common actions (e.g., Ctrl+S to save), including Ctrl+? to display a help dialog with the current keyboard shortcuts. Use similar keyboard shortcuts across all GUIs for consistency.
- Use `uidatepicker​` entry fields in the Matlab GUI.

(In the bullet about large methods, `@CarasLabDB/` is the client's class
folder, in its own repository; the same rule holds for `@CarasLabDBApp/` here.)

## Running things

- **MATLAB tests**: `addpath("tests"); run_matlab_tests`
  (`Exclude="TagGuiTests"` leaves a class out), or, on Windows,
  `tests\Run-MatlabTests.ps1 [-Admin <login>] [-PrefDir <folder>] [Class[/methodPattern] ...]`:
  MATLAB then runs on a desktop that is never shown (`-Visible` to watch), with
  its own preferences folder, a log, a timeout, and exit 3 with an `ACTION
  NEEDED` block if a dialog waits for a person. `TagGuiTests` (the app's browse
  filters, tag editor, variables editor, scan-directories and project dialogs,
  driven with `matlab.uitest`), `FileRecoveryTests`, `FileTransferTests`, `ChatTests` (the
  chat's rules, with the SDK's request seam in place of a model: no database, network or
  display), `InterfaceTests` (icons, tooltips, shortcut lists, read from the source: no
  database, no display) and `VersionTests` (the code version) live here; `LabScratchDb`,
  `RecordingConnection` and the other shared fixtures come from
  `external/CarasLabDB-client/tests/matlab` (`setup_test_paths`). The database
  tests are opt-in through `CARASLABDB_MTEST_ADMIN` (see `LabScratchDb`; the
  server's files come from `CARASLABDB_SERVER_DIR`); without it only the
  database-free tests run. The GUI tests drive modal windows from a timer
  callback, where `matlab.uitest` does not wait for the app: steps there use
  `typeIn`/`pressOn`/`chooseIn`/`dismissAlert`, not the plain gestures. A window a
  test opens from inside a modal window's callback cannot be driven (the gesture
  never returns), which is why the project editor edits people and links in the
  window itself instead of in a form of their own. A test that would open a
  dialog nobody can answer must answer it itself (a timer, the `alertSpy` doubles).
  The app's progress dialogs are stood in for by one that shows nothing
  (`alertSpy/TagGuiTestsProgress`): on R2025a a window in which a real one had
  opened and closed sometimes took no gesture afterwards. A gesture that does
  not complete reports the windows and keeps its screen, which CI also prints
  into the job's log (`tests/screen_to_log.py`; `--decode` writes it back).
- **Pictures of the windows**: CI (R2025a, Linux) ends with
  `tests/gallery/make_gallery.m`, which opens the main window and the most used
  dialogs on made-up rows and copies the screen, and `python
  tests/screen_to_log.py --gallery DIR` prints them into the job's log in
  colour. To look at them, save the log and run `python tests/screen_to_log.py
  --decode LOG FOLDER`. They check nothing and never fail the job. A new
  window worth seeing gets a method in `AppGallery`.
- **The wiki**: `python tests/check_wiki.py` (and `--self-test`); standard library, no
  network.
- **Syntax check without MATLAB**: `python tests/check_matlab_syntax.py` (needs
  Octave; a parse only; the client is not parsed here).
- **Start the app**: `startCarasLabDBApp`; `examples/carasLabDBApp_demo.m` is the
  walkthrough.

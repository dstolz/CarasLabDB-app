%% CarasLabDBApp demo — launching the GUI
%
% The GUI is a thin front end over the CarasLabDB class of the client (the
% submodule external/CarasLabDB-client). startCarasLabDBApp, at the root of
% this repository, puts both on the MATLAB path and opens it; a reachable
% Postgres instance with the server's schema is required. There are two ways
% to start it.
%
% This is a walkthrough script, not an automated test.

%% Option A — let the app open a login dialog
% Non-secret fields (server/port/username/database/person email) are remembered
% between sessions via setpref; the password is never stored and is prompted
% each launch.
app = startCarasLabDBApp();

%% Option B — reuse an already-open CarasLabDB connection
% Useful when you are already scripting against the database and want to browse
% the same session interactively. Connect with your own login (IN ROLE lab_rw;
% lab_rw itself cannot log in).
startCarasLabDBApp(Open=false);   % the path only, so CarasLabDB is visible
db = CarasLabDB( ...
    Username="dstolz", ...
    Password="change-me", ...
    Server="nas-main.lab", ...
    DatabaseName="lab", ...
    PersonEmail="dstolz@umd.edu");
app = startCarasLabDBApp(db);   %#ok<NASGU>

%% What you can do in the window
%  * Browse Projects / Subjects / Sessions / Events / Artifacts and the colony's
%    tabs in sortable tables.
%  * The actions are in three rows above the tabs: Add (a project, a subject,
%    a session, an event, a colony record; the day's husbandry), Selected row
%    (edit, tags, variables, its file, retract) and Tools (copy or move files,
%    directory searches, integrity, the chat, and refresh / export of the tab
%    shown). Rest the pointer on a button to read what it does and its
%    shortcut; Shortcuts (Ctrl+?) lists them, and Help (F1) opens the page of the
%    window in the app's wiki.
%  * Quick subject search (substring or regex) plus up to four column filters
%    with Exact / Contains / Regex / Range modes (regex uses Postgres ~*).
%  * Toggle "Active only" to switch between the *_active views and full history.
%  * "Export → WS" copies the currently displayed table into the base workspace
%    for further analysis.
%  * "Add Event" opens a type-aware form; select a row and "Edit / Supersede"
%    to correct an event (append-only correction) or edit a subject/session in
%    place.
%  * The "Custom SQL" tab runs read-only SELECT/WITH queries (enforced by both a
%    syntactic guard and a Postgres READ ONLY transaction), remembers a recall
%    history, and lets you edit and re-run queries.

%% Closing
% Closing the window (or deleting the handle) persists preferences. If the app
% opened its own connection (Option A), it is closed too; an injected
% connection (Option B) is left open for you to manage.
delete(app);

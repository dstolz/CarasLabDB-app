classdef CarasLabDBApp < handle
%CARASLABDBAPP Interactive GUI for browsing and editing the CarasLabDB database.
%
%   CarasLabDBApp is a uifigure-based front end over the CarasLabDB class. It
%   lets you search and browse projects, subjects, sessions, events and
%   artifacts (including by tag: stage:raw -qc:fail topic:*); add and correct
%   events; add/edit subjects and sessions; add a project and edit its
%   details, its people and its links (Ctrl+Shift+P, or Edit on the Projects
%   tab); view and edit the tags (Ctrl+T) and the
%   user-defined variables (Ctrl+L) of any row; retract an event or artifact
%   that should never have been recorded (Ctrl+Delete); enter the day's
%   weights and water for all animals at once (Ctrl+H); show the database's
%   integrity report (Ctrl+I), from which a missing file is looked for by
%   its checksum and its new place recorded; check whether the selected
%   file is where it is recorded and, if it is missing, find it by its
%   contents (Locate file…, Ctrl+O); copy or move files found by name
%   pattern and tags to another folder, with their records updated to
%   match and nothing overwritten or deleted (Copy / move files…, Ctrl+M);
%   see and record which file the selected artifact's file is a copy of
%   (Copy of…, Ctrl+Shift+C);
%   browse the breeding colony and the IACUC protocols (the Protocols,
%   Assignments, Protocol use, Breeder pairs and Litters tabs), add or edit
%   a pair, a litter (with its pups) or a protocol, set a protocol's approved number per
%   species, put a subject on a protocol and withdraw an assignment entered
%   in error (Add colony record…, Ctrl+Shift+B; Edit, Ctrl+D; Withdraw,
%   Ctrl+Delete), except while these records are entered in the lab's master
%   log, which the window then says above the tabs;
%   list the NAS directories that
%   are searched for new files, and how often (Ctrl+Shift+D; editable by the
%   schema owner or a login granted it); export any filtered table to the base
%   workspace; run vetted read-only custom SQL with history recall; and ask
%   the database questions in plain language in a chat that only reads, with
%   every tool call and its result listed beside it (Ask…, Ctrl+Shift+A).
%   The actions are in three rows above the tabs: Add, Selected row (a
%   button that does not apply on the tab shown is disabled, and its tooltip
%   says why), and Tools. Shortcuts (Ctrl+?) lists the keys, and Help (F1)
%   opens the page of the window in the app's wiki, as in every window.
%   Window geometry, connection (minus password), the active view toggle,
%   and SQL history persist between sessions.
%
%   Because the lab schema is append-only, "editing" an event creates a
%   *superseding correction* (the original is retained and hidden by the
%   *_active views). Projects, subjects and sessions are mutable and are
%   edited in place. Every edit and correction first shows what will change
%   (old value and new value) and writes nothing until that is confirmed.
%
%   Launch:
%       app = CarasLabDBApp();          % opens a login dialog
%       app = CarasLabDBApp(db);        % reuse an open CarasLabDB handle
%
%   Requires MATLAB R2024b or later and the Database Toolbox.
%
%   See also CARASLABDB.

    properties (SetAccess = private)
        Db                          % CarasLabDB handle (may be empty until connected)
        Fig                         % main uifigure
    end

    properties (Access = private)
        UI      struct = struct()   % component handles
        Prefs   struct = struct()   % live preferences (persisted on close)
        OwnsDb  (1,1) logical = false   % delete Db on close only if we opened it
        TabKeys string = strings(1,0)   % ordered browse-tab keys
        DisplaySel struct = struct()    % per tab: DisplaySelection of the last selection event
        Capped  struct = struct()       % per tab: true when the last query hit RowLimit
        ColonyEntry string = "database" % where colony records are entered (pReadColonyEntry)
        BadgeDir string = ""            % folder of this app's project badge files ("" until used)
        BadgeFiles = []                 % containers.Map: project_id -> badge file ("" if unreadable)
    end

    properties (Constant)
        Version = "27A"             % code version of the app: year and letter (the file VERSION)
        HelpBase = "https://github.com/dstolz/CarasLabDB-app/wiki"  % the app's wiki (helpUrl)
        ShortcutsTag = "CarasLabDBApp_shortcuts"    % Tag of the window that lists the shortcuts
    end

    properties (Constant, Access = private)
        PrefGroup = "CarasLabDBApp"
        HelpBasePattern = "^https://[A-Za-z0-9.-]+(:[0-9]+)?(/[A-Za-z0-9._~/-]*)?$"
        NumFilterRows = 4
        RowLimit = 5000             % safety cap on browse queries
    end

    % ------------------------------------------------------------------
    % Externally-defined methods (see @CarasLabDBApp/<name>.m)
    % ------------------------------------------------------------------
    methods (Access = public)
        buildUI(obj)
        refreshActiveTab(obj)
        applyFilters(obj)
        exportToWorkspace(obj)
        showEventEditor(obj, mode, eventType, eventId)
        showSubjectEditor(obj, mode, subjectId)
        showSessionEditor(obj, mode, sessionId)
        showProjectEditor(obj, mode, projectId)
        showTagEditor(obj, kind, entityId)
        showVariableEditor(obj, kind, entityId)
        showRetractDialog(obj, kind, entityId)
        saved = showFileDispositionDialog(obj, artifactId)
        nRecorded = showFindFileDialog(obj, artifactIds, findings, opts)
        nRecorded = showFileAccessDialog(obj, artifactId)
        nDone = showFileTransferDialog(obj)
        nMarked = showArtifactCopyDialog(obj, artifactId)
        showHusbandryEntry(obj)
        showIntegrityReport(obj)
        showScanDirectoriesDialog(obj)
        showColonyEditor(obj, kind, mode, key)
        showChatWindow(obj)
        runCustomSQL(obj)
    end

    methods (Access = private)
        db = loginDialog(obj)
        loadPrefs(obj)
        savePrefs(obj)
        w = buildWhere(obj, tabDef, rows, quickText, quickRegex, tagText, refs)
        readFcn = pPupsSection(obj, parent)
    end

    methods (Static, Access = private)
        out = pFormDialog(titleText, specs, headerText, acceptFcn, extraFcn, extraHeight, topic, button)
    end

    methods (Static)
        specs = eventFieldSpecs(eventType)
        h = columnHeading(tabKey, column)
        kind = referenceColumn(tabKey, column)
        T = displayRows(T, tabKey, names)
        s = kindWord(kind, withId)
        c = themeColors(where)
        showShortcutHelp(fig, context)
        rows = shortcutRows(lines, always)
        f = iconFile(name)
        url = helpUrl(topic, base)
        ok = openHelp(topic, fig)
        s = helpSettings(opts)
        b = withIcon(b, name)
        [enabled, tip, label, closed] = rowAction(action, entity, enteredIn)
        [offered, why] = colonyOffers(enteredIn, action, what)
        s = refusalText(message)
        [action, v] = fieldChange(f, raw, isEdit, opts)
        [v, err] = parseNumber(txt)
        [band, pctText] = weightBand(weightText, baselineText)
        t = wallClockTime(day, hh, mm, opts)
        a = fileAccess(mount, rel, opts)
        why = destinationRootProblem(mount, rootName)
        h = checkHistory(status, firstAt, lastAt)
        sizes = entryBytes(d)
        [kind, label, text] = recoveryVerdict(c)
        [re, why] = namePattern(pattern, opts)
        out = transferFile(src, dst, opts)
        s = formatValue(v)
        tf = confirmChanges(fig, what, changes, note)
        o = saveOutcome(errorText, eventId, found)
        o = batchOutcome(errorText, found)
        o = batchConflict(typed, stored)
        lines = sameDayWeightLines(readings, subjects)
        [conflicts, gone] = rowConflicts(loaded, now, cols)
        msg = conflictText(what, conflicts, changes)
        answer = checkUnchanged(fig, what, loaded, readFcn, changes, opts)
        e = expectedValues(loadedRow, columns)
        held = rowChangedColumns(message, columns)
        msg = staleText(what, message, changes, opts)
        answer = tellStale(fig, ME, what, changes, opts)
        s = describeRow(db, kind, entityId)
        [text, isError] = chatResultText(result)
        problem = chatReadOnlyProblem(tools)
        problem = chatSettingsProblem(s)
        problem = chatConnectionProblem(conninfo)
        cmd = chatServerCommand(s)
        prompt = chatSystemPrompt()
    end

    % ==================================================================
    % Construction / lifecycle
    % ==================================================================
    methods
        function obj = CarasLabDBApp(db)
            %CARASLABDBAPP Construct the app, optionally reusing an open CarasLabDB.
            arguments
                db = []
            end

            obj.loadPrefs();

            if ~isempty(db)
                if ~isa(db, "CarasLabDB")
                    error("CarasLabDBApp:badArg", ...
                        "Input must be a CarasLabDB handle.");
                end
                obj.Db = db;
                obj.OwnsDb = false;
            else
                obj.Db = obj.loginDialog();
                if isempty(obj.Db)
                    error("CarasLabDBApp:cancelled", "Connection cancelled.");
                end
                obj.OwnsDb = true;
            end

            obj.pReadColonyEntry();
            obj.buildUI();
            obj.refreshActiveTab();
        end

        function delete(obj)
            %DELETE Persist preferences, close window, close owned connection.
            try
                obj.savePrefs();
            catch
            end
            if ~isempty(obj.Fig) && isvalid(obj.Fig)
                delete(obj.Fig);
            end
            try
                % The integrity report and the chat are the windows that are
                % not modal, so they can outlive the main window: the report
                % would then hold a closed connection, and the chat the
                % process of its database tools (closed with its window).
                delete(findall(groot, "Type", "figure", "Tag", "CarasLabDBApp:integrity"));
                delete(findall(groot, "Type", "figure", "Tag", "CarasLabDBApp:chat"));
            catch
            end
            obj.pClearBadges();
            if obj.OwnsDb && ~isempty(obj.Db) && isvalid(obj.Db)
                delete(obj.Db);
            end
        end
    end

    % ==================================================================
    % Browse-tab definitions (single source of truth for columns / typing)
    % ==================================================================
    methods (Access = ?CarasLabDBApp)
        function defs = pTabDefs(obj)
            %PTABDEFS Struct array describing each browse tab.
            %   Fields: Key, Title, Table (full history), ActiveTable ("" if
            %   none), Source (an internal FROM item read in place of Table,
            %   "" for none), Columns, DateCols, NumCols, SubjectCols (the
            %   columns the quick subject search looks in; none for a tab
            %   without a subject), OrderBy, Entity
            %   (project|subject|session|event|artifact for editor dispatch,
            %   and pair|litter|protocol|assignment|usage on the colony tabs).
            %
            %   Full history of events and artifacts is read from the
            %   event_version / artifact_version views, which add
            %   superseded_by, is_current and is_retracted to every row, so a
            %   superseded or retracted row cannot be mistaken for a current
            %   one. Columns lists the columns offered in the filter
            %   dropdowns; it holds only columns that both views of a tab
            %   have.
            %
            %   The colony tabs read what CarasLabDB's colony getters read
            %   (lab.breeder_pair, lab.litter, lab.protocol with
            %   lab.fn_protocol_expired, lab.protocol_assignment_history /
            %   _current, lab.protocol_usage), so "expired" and the counts
            %   are the database's. Protocol assignments follow Active only:
            %   the current assignment of each subject, or the whole log,
            %   where a withdrawn or earlier row is greyed (is_current).
            defs = struct( ...
                "Key", {}, "Title", {}, "Table", {}, "ActiveTable", {}, "Source", {}, ...
                "Columns", {}, "DateCols", {}, "NumCols", {}, ...
                "SubjectCols", {}, "OrderBy", {}, "Entity", {});
            none = strings(1,0);

            defs(end+1) = struct( ...
                "Key", "projects", "Title", "Projects", ...
                "Table", "project", "ActiveTable", "", "Source", "", ...
                "Columns", ["project_id","name","description","protocol_ids","started_on", ...
                            "is_active","notes","created_at","created_by"], ...
                "DateCols", ["started_on","created_at"], "NumCols", none, ...
                "SubjectCols", none, "OrderBy", "name", "Entity", "project");

            defs(end+1) = struct( ...
                "Key", "subjects", "Title", "Subjects", ...
                "Table", "subject", "ActiveTable", "", "Source", "", ...
                "Columns", ["subject_id","project_id","species_code","sex","strain", ...
                            "genotype","source","date_of_birth","notes","created_at"], ...
                "DateCols", ["date_of_birth","created_at"], "NumCols", none, ...
                "SubjectCols", "subject_id", "OrderBy", "subject_id", "Entity", "subject");

            defs(end+1) = struct( ...
                "Key", "sessions", "Title", "Sessions", ...
                "Table", "session", "ActiveTable", "", "Source", "", ...
                "Columns", ["session_id","subject_id","label","storage_root_id", ...
                            "relative_path","started_at","ended_at","rig","notes","created_at"], ...
                "DateCols", ["started_at","ended_at","created_at"], ...
                "NumCols", "storage_root_id", ...
                "SubjectCols", "subject_id", "OrderBy", "started_at DESC", "Entity", "session");

            defs(end+1) = struct( ...
                "Key", "events", "Title", "Events", ...
                "Table", "event_version", "ActiveTable", "event_active", "Source", "", ...
                "Columns", ["event_id","event_type","subject_id","session_id", ...
                            "occurred_at","recorded_at","recorded_by","recorded_login", ...
                            "supersedes","notes"], ...
                "DateCols", ["occurred_at","recorded_at"], "NumCols", none, ...
                "SubjectCols", "subject_id", "OrderBy", "occurred_at DESC", "Entity", "event");

            defs(end+1) = struct( ...
                "Key", "artifacts", "Title", "Files", ...
                "Table", "artifact_version", "ActiveTable", "artifact_active", "Source", "", ...
                "Columns", ["artifact_id","produced_by_event_id","storage_root_id", ...
                            "relative_path","checksum","checksum_algo","size_bytes", ...
                            "role","format","subject_id","session_id","supersedes","created_at"], ...
                "DateCols", "created_at", "NumCols", ["storage_root_id","size_bytes"], ...
                "SubjectCols", "subject_id", "OrderBy", "created_at DESC", "Entity", "artifact");

            % ---- the breeding colony and the IACUC protocols ----
            defs(end+1) = struct( ...
                "Key", "protocols", "Title", "Protocols", ...
                "Table", "protocol", "ActiveTable", "", ...
                "Source", "(SELECT p.*, " + obj.pQualify("fn_protocol_expired") + ...
                    "(p.expires_on) AS is_expired FROM " + obj.pQualify("protocol") + ...
                    " p) AS protocol", ...
                "Columns", ["code","title","description","approved_on","expires_on", ...
                            "is_expired","created_at","created_by"], ...
                "DateCols", ["approved_on","expires_on","created_at"], "NumCols", none, ...
                "SubjectCols", none, "OrderBy", "code", "Entity", "protocol");

            defs(end+1) = struct( ...
                "Key", "assignments", "Title", "Assignments", ...
                "Table", "protocol_assignment_history", ...
                "ActiveTable", "protocol_assignment_current", "Source", "", ...
                "Columns", ["assignment_id","subject_id","protocol_code","assigned_on", ...
                            "note","attributes","assigned_at","assigned_by","assigned_login"], ...
                "DateCols", ["assigned_on","assigned_at"], "NumCols", "assignment_id", ...
                "SubjectCols", "subject_id", "OrderBy", "subject_id, assignment_id", ...
                "Entity", "assignment");

            defs(end+1) = struct( ...
                "Key", "usage", "Title", "Protocol use", ...
                "Table", "protocol_usage", "ActiveTable", "", "Source", "", ...
                "Columns", ["protocol_code","species_code","approved_n","n_ever_assigned", ...
                            "n_current_alive","n_remaining","limit_note"], ...
                "DateCols", none, ...
                "NumCols", ["approved_n","n_ever_assigned","n_current_alive","n_remaining"], ...
                "SubjectCols", none, "OrderBy", "protocol_code, species_code NULLS LAST", ...
                "Entity", "usage");

            defs(end+1) = struct( ...
                "Key", "pairs", "Title", "Breeder pairs", ...
                "Table", "breeder_pair", "ActiveTable", "", "Source", "", ...
                "Columns", ["pair_code","dam_subject_id","sire_subject_id","arrived_on", ...
                            "retired_on","notes","created_at","created_by"], ...
                "DateCols", ["arrived_on","retired_on","created_at"], "NumCols", none, ...
                "SubjectCols", ["dam_subject_id","sire_subject_id"], "OrderBy", "pair_code", ...
                "Entity", "pair");

            defs(end+1) = struct( ...
                "Key", "litters", "Title", "Litters", ...
                "Table", "litter", "ActiveTable", "", "Source", "", ...
                "Columns", ["litter_id","pair_code","litter_number","born_on","n_pups", ...
                            "scheduled_wean_on","claimed_by","notes","created_at","created_by"], ...
                "DateCols", ["born_on","scheduled_wean_on","created_at"], ...
                "NumCols", ["litter_number","n_pups"], ...
                "SubjectCols", none, "OrderBy", "pair_code, litter_number, litter_id", ...
                "Entity", "litter");
        end

        function d = pCurrentTabDef(obj)
            %PCURRENTTABDEF Definition for the currently selected browse tab, or [].
            defs = obj.pTabDefs();
            sel = obj.UI.TabGroup.SelectedTab;
            key = string(sel.Tag);
            idx = find(strcmp([defs.Key], key), 1);
            if isempty(idx)
                d = [];
            else
                d = defs(idx);
            end
        end

        function files = pProjectBadgeFiles(obj, projectIds)
            %PPROJECTBADGEFILES Files holding the badges of PROJECTIDS.
            %   FILES(i) is an SVG file with project PROJECTIDS(i)'s badge,
            %   written byte for byte from the text lab.project_badge stores
            %   (CarasLabDB.getProjectBadge, File=), or "" when it could not
            %   be read. The database draws every badge; the app only shows
            %   the file (uistyle Icon). Each badge is read once per app
            %   session, into a folder of the app's own that is deleted when
            %   the app closes; Refresh (Ctrl+R) reads them again.
            projectIds = string(projectIds);
            files = strings(size(projectIds));
            if isempty(obj.Db) || ~isvalid(obj.Db)
                return
            end
            if ~isa(obj.BadgeFiles, "containers.Map")
                obj.BadgeFiles = containers.Map("KeyType", "char", "ValueType", "any");
            end
            for i = 1:numel(projectIds)
                pid = projectIds(i);
                if ismissing(pid) || strlength(pid) == 0
                    continue
                end
                key = char(pid);
                if isKey(obj.BadgeFiles, key)
                    files(i) = obj.BadgeFiles(key);
                    continue
                end
                f = "";
                try
                    if strlength(obj.BadgeDir) == 0 || ~isfolder(obj.BadgeDir)
                        obj.BadgeDir = string(tempname);
                        mkdir(obj.BadgeDir);
                    end
                    f = string(fullfile(obj.BadgeDir, key + ".svg"));
                    obj.Db.getProjectBadge(pid, File=f);
                catch
                    f = "";     % no badge shown; a missing badge is not an error here
                end
                obj.BadgeFiles(key) = f;
                files(i) = f;
            end
        end

        function pClearBadges(obj)
            %PCLEARBADGES Forget the badge files read so far and delete them.
            obj.BadgeFiles = [];
            d = obj.BadgeDir;
            obj.BadgeDir = "";
            if strlength(d) > 0 && isfolder(d)
                try
                    rmdir(d, "s");
                catch
                end
            end
        end

        function names = pReferenceNames(obj, tabKey, columns)
            %PREFERENCENAMES The names of the records the COLUMNS of tab TABKEY refer to.
            %   One read per kind of record among them (CarasLabDBApp.referenceColumn),
            %   never one per row. NAMES is what CarasLabDBApp.displayRows takes;
            %   a kind that cannot be read has no field, and its ids are shown.
            names = struct();
            kinds = strings(1, 0);
            for col = reshape(string(columns), 1, [])
                kinds(end+1) = CarasLabDBApp.referenceColumn(tabKey, col); %#ok<AGROW>
            end
            % a row, also when empty: a 0-by-1 would run the loop once
            for kind = reshape(unique(kinds(strlength(kinds) > 0)), 1, [])
                try
                    switch kind
                        case "project"
                            R = obj.Db.getProjects();
                            ids = string(R.project_id);
                            text = string(R.name);
                        case "species"
                            R = obj.Db.getSpecies();
                            ids = string(R.code);
                            text = string(R.common_name) + " (" + ids + ")";
                        case "root"
                            R = obj.Db.getStorageRoots();
                            ids = string(R.root_id);
                            text = string(R.name);
                        case "person"
                            R = obj.Db.getPersons();
                            ids = string(R.person_id);
                            text = string(R.full_name);
                            % two people of one name are told apart by their id
                            [~, ~, k] = unique(text);
                            many = accumarray(k(:), 1) > 1;
                            text(many(k)) = text(many(k)) + " (" + ids(many(k)) + ")";
                        case "session"
                            R = obj.Db.getSessions();
                            ids = string(R.session_id);
                            text = string(R.label);
                    end
                    ids = reshape(ids, [], 1);
                    text = reshape(text, [], 1);
                    keep = ~ismissing(ids) & ~ismissing(text);
                    names.(char(kind)) = struct("Id", ids(keep), "Name", text(keep));
                catch
                    % a name is a convenience: the column then shows its ids
                end
            end
        end

        function pStatus(obj, msg)
            %PSTATUS Update the status bar text.
            if isfield(obj.UI, "Status") && isvalid(obj.UI.Status)
                obj.UI.Status.Text = string(msg);
            end
        end

        function tf = pActiveOnly(obj)
            %PACTIVEONLY Current state of the active-only toggle.
            tf = obj.UI.ActiveOnly.Value;
        end

        function ref = pQualify(obj, tableName)
            %PQUALIFY Schema-qualified table reference, e.g. "lab.subject".
            ref = obj.Db.Schema + "." + string(tableName);
        end
    end

    % ==================================================================
    % Toolbar / widget callbacks (small; heavy logic lives in file methods)
    % ==================================================================
    methods (Access = ?CarasLabDBApp)
        function onRefresh(obj, ~, ~)
            obj.refreshActiveTab();
        end

        function onReload(obj, ~, ~)
            %ONRELOAD Refresh (Ctrl+R): read the tab again, project badges too.
            %   A badge is read once per app session (pProjectBadgeFiles);
            %   the owner may give a project another one, which this reads.
            %   So is where colony records are entered now.
            obj.pClearBadges();
            obj.pReadColonyEntry();
            obj.pUpdateActions();
            obj.refreshActiveTab();
        end

        function onKeyPress(obj, ~, evt)
            %ONKEYPRESS Keyboard shortcuts mirroring the toolbar/filter buttons.
            %   Ctrl+R Refresh · Ctrl+E Export→WS · Ctrl+Shift+E Add Event ·
            %   Ctrl+Shift+S Add Subject · Ctrl+Shift+N Add Session ·
            %   Ctrl+Shift+P Add Project ·
            %   Ctrl+D Edit/Supersede · Ctrl+T Tags, Ctrl+L Variables and
            %   Ctrl+Delete Retract for the selected row ·
            %   Ctrl+Shift+F File disposition of the selected artifact ·
            %   Ctrl+O Locate the selected artifact's file ·
            %   Ctrl+Shift+D Scan directories (tested before Ctrl+D) ·
            %   Ctrl+H Daily husbandry · Ctrl+I Integrity report ·
            %   Ctrl+M Copy or move files · Ctrl+Shift+C Copies of the selected artifact ·
            %   Ctrl+Shift+A Ask the database (read-only chat) ·
            %   Ctrl+Shift+B Add a colony record (of the colony tab shown) ·
            %   Enter Apply filters (browse tabs) ·
            %   Ctrl+Enter Run (Custom SQL tab) · Escape Clear filters ·
            %   Ctrl+? Shortcut list · F1 Help (web page). Keep CarasLabDBApp.showShortcutHelp
            %   ("main") in step with this list.
            mods  = string(evt.Modifier);
            ctrl  = any(mods == "control") || any(mods == "command");
            shift = any(mods == "shift");
            key   = string(evt.Key);

            sel = obj.UI.TabGroup.SelectedTab;
            onSqlTab = ~isempty(sel) && string(sel.Tag) == "sql";

            % "?" is Shift+/, and which of these the event reports varies by
            % keyboard layout, so accept every spelling.
            if ctrl && (ismember(key, ["slash", "questionmark", "help"]) || ...
                    string(evt.Character) == "?")
                CarasLabDBApp.showShortcutHelp(obj.Fig, "main");
            elseif key == "f1"
                obj.onHelp();
            elseif key == "return" && ctrl
                if onSqlTab, obj.runCustomSQL(); end
            elseif key == "return"
                if ~onSqlTab, obj.onRefresh(); end
            elseif key == "escape"
                obj.onClearFilters();
            elseif key == "e" && ctrl && shift
                obj.onAddMenu("event");
            elseif key == "s" && ctrl && shift
                obj.onAddMenu("subject");
            elseif key == "n" && ctrl && shift
                obj.onAddMenu("session");
            elseif key == "p" && ctrl && shift
                obj.onAddMenu("project");
            elseif key == "f" && ctrl && shift
                obj.onFileDisposition();
            elseif key == "c" && ctrl && shift
                obj.onArtifactCopies();
            elseif key == "d" && ctrl && shift
                obj.onScanDirectories();
            elseif key == "a" && ctrl && shift
                obj.onChat();
            elseif key == "b" && ctrl && shift
                obj.onColonyAdd();
            elseif key == "e" && ctrl
                obj.onExport();
            elseif key == "d" && ctrl
                obj.onEditSelected();
            elseif key == "t" && ctrl
                obj.onEditTags();
            elseif key == "l" && ctrl
                obj.onEditVariables();
            elseif key == "delete" && ctrl
                obj.onRetract();
            elseif key == "o" && ctrl
                obj.onLocateFile();
            elseif key == "h" && ctrl
                obj.onHusbandry();
            elseif key == "i" && ctrl
                obj.onIntegrity();
            elseif key == "m" && ctrl
                obj.onCopyMoveFiles();
            elseif key == "r" && ctrl
                obj.onReload();
            end
        end

        function pUpdateActions(obj)
            %PUPDATEACTIONS Fit the tab-dependent buttons to the tab shown (CarasLabDBApp.rowAction).
            %   And to where colony records are entered, with the notice above
            %   the tabs while that is the master log.
            d = obj.pCurrentTabDef();
            entity = "";
            if ~isempty(d), entity = string(d.Entity); end
            names = fieldnames(obj.UI.Actions);
            for k = 1:numel(names)
                [enabled, tip, label] = CarasLabDBApp.rowAction(names{k}, entity, obj.ColonyEntry);
                b = obj.UI.Actions.(names{k});
                b.Text = label;
                b.Tooltip = tip;
                b.Enable = matlab.lang.OnOffSwitchState(enabled);
            end
            closed = obj.ColonyEntry == "master_log";
            obj.UI.Notice.Visible = matlab.lang.OnOffSwitchState(closed);
            if closed
                obj.UI.NoticeGrid.RowHeight = {38, '1x'};
            else
                obj.UI.NoticeGrid.RowHeight = {0, '1x'};
            end
        end

        function pReadColonyEntry(obj)
            %PREADCOLONYENTRY Ask where colony records are entered: "database" or "master_log".
            %   Read when the app opens, at Refresh (Ctrl+R) and after a
            %   refusal (pTellRefusal). When it cannot be read, what was
            %   known stays: the database refuses what it must in any case.
            try
                obj.ColonyEntry = obj.Db.getColonyEntry();
            catch
            end
        end

        function closed = pEnteredElsewhere(obj, action, alertTitle)
            %PENTEREDELSEWHERE Whether ACTION is not offered on the tab shown until cut-over; an alert if so.
            %   ACTION is CarasLabDBApp.rowAction's. For the shortcuts: the
            %   button is disabled then, and its tooltip gives the same reason.
            d = obj.pCurrentTabDef();
            entity = "";
            if ~isempty(d), entity = string(d.Entity); end
            [~, ~, ~, why] = CarasLabDBApp.rowAction(action, entity, obj.ColonyEntry);
            closed = strlength(why) > 0;
            if closed
                uialert(obj.Fig, why, alertTitle);
            end
        end

        function told = pTellRefusal(obj, ME, fig, more)
            %PTELLREFUSAL Show a refusal the database explains to a person, as one alert on FIG.
            %   TOLD is true when ME is one of these; the caller then says
            %   nothing more and keeps its form open. Nothing was written.
            %     CarasLabDB:colonyInMasterLog  colony records are entered in
            %         the master log. That may have changed while the window
            %         was open, so it is read again for the main window.
            %     CarasLabDB:entryWithdrawn     a withdrawn form entry takes
            %         no correction.
            %   MORE is added below the database's words.
            arguments
                obj (1,1) CarasLabDBApp
                ME (1,1) MException
                fig (1,1) matlab.ui.Figure
                more (1,1) string = ""
            end
            told = true;
            switch string(ME.identifier)
                case "CarasLabDB:colonyInMasterLog"
                    alertTitle = "Entered in the master log";
                    obj.pReadColonyEntry();
                    obj.pUpdateActions();
                case "CarasLabDB:entryWithdrawn"
                    alertTitle = "Entry withdrawn";
                otherwise
                    told = false;
                    return
            end
            text = CarasLabDBApp.refusalText(ME.message);
            if strlength(more) > 0
                text = text + newline + newline + more;
            end
            uialert(fig, text, alertTitle);
        end

        function onHelp(obj, ~, ~)
            %ONHELP Open the help page of the main window, or of the tab shown (F1).
            d = obj.pCurrentTabDef();
            topic = "app.main";
            if isempty(d)
                topic = "app.sql";
            elseif ismember(d.Entity, ["protocol", "assignment", "usage", "pair", "litter"])
                topic = "app.colony";
            end
            if CarasLabDBApp.openHelp(topic, obj.Fig)
                obj.pStatus("Opened the help page in the web browser.");
            end
        end

        function onTabChanged(obj, ~, ~)
            obj.pUpdateActions();
            obj.pPopulateFilterColumns();
            obj.refreshActiveTab();
        end

        function onAddMenu(obj, entity)
            switch entity
                case "event",   obj.showEventEditor("add", "", "");
                case "subject"
                    if ~obj.pEnteredElsewhere("subject", "Add subject")
                        obj.showSubjectEditor("add", "");
                    end
                case "session", obj.showSessionEditor("add", "");
                case "project", obj.showProjectEditor("add", "");
            end
        end

        function onEditSelected(obj, ~, ~)
            %ONEDITSELECTED Edit (project, subject, session) or supersede (event) the selected row.
            if obj.pEnteredElsewhere("edit", "Edit")
                return
            end
            [d, id] = obj.pRequireSelection("Edit", "Editing is not available on this tab.");
            if ismissing(id)
                return
            end
            switch d.Entity
                case "event",   obj.showEventEditor("supersede", "", id);
                case "subject", obj.showSubjectEditor("edit", id);
                case "session", obj.showSessionEditor("edit", id);
                case "project", obj.showProjectEditor("edit", id);
                case {"pair", "litter", "protocol"}
                    obj.showColonyEditor(d.Entity, "edit", id);
                case "usage"
                    obj.showColonyEditor("limit", "edit", id);   % id: the protocol code
                case "assignment"
                    uialert(obj.Fig, "An assignment is not edited: the log keeps each one. " + ...
                        "To move the subject to another protocol, assign that one (Add colony " + ...
                        "record…, Ctrl+Shift+B); to withdraw one entered in error, use " + ...
                        "Withdraw (Ctrl+Delete).", "Edit");
                otherwise
                    uialert(obj.Fig, "A file record cannot be edited here. To withdraw one " + ...
                        "that should not have been registered, use Retract (Ctrl+Delete).", "Edit");
            end
        end

        function onEditTags(obj, ~, ~)
            %ONEDITTAGS Open the tag editor for the selected row (Ctrl+T).
            [d, id] = obj.pRequireSelection("Tags", "Tags are edited on the browse tabs.");
            if ismissing(id)
                return
            end
            if ~obj.pTaggable(d, "Tags")
                return
            end
            obj.showTagEditor(d.Entity, id);
        end

        function onEditVariables(obj, ~, ~)
            %ONEDITVARIABLES Open the variables editor for the selected row (Ctrl+L).
            [d, id] = obj.pRequireSelection("Variables", ...
                "Variables are edited on the browse tabs.");
            if ismissing(id)
                return
            end
            if ~obj.pTaggable(d, "Variables")
                return
            end
            obj.showVariableEditor(d.Entity, id);
        end

        function onRetract(obj, ~, ~)
            %ONRETRACT Retract the selected event or artifact (Ctrl+Delete).
            %   Only events and artifacts can be retracted; the dialog asks
            %   for the reason and writes nothing until it is confirmed.
            d = obj.pCurrentTabDef();
            if ~isempty(d) && d.Entity == "assignment"
                % the protocol log's own withdrawal, with its reason
                if obj.pEnteredElsewhere("retract", "Withdraw an assignment")
                    return
                end
                [~, id] = obj.pRequireSelection("Withdraw an assignment", "Select a row first.");
                if ~ismissing(id)
                    obj.showColonyEditor("withdraw", "edit", id);
                end
                return
            end
            if isempty(d) || ~ismember(d.Entity, ["event", "artifact"])
                uialert(obj.Fig, "Only events and files can be retracted: select a " + ...
                    "row on the Events or Files tab. Projects, subjects and " + ...
                    "sessions are edited in place.", "Retract");
                return
            end
            [d, id] = obj.pRequireSelection("Retract", "Select a row first.");
            if ismissing(id)
                return
            end
            obj.showRetractDialog(d.Entity, id);
        end

        function onFileDisposition(obj, ~, ~)
            %ONFILEDISPOSITION Record what became of the selected artifact's file (Ctrl+Shift+F).
            %   Replaced, moved, deleted or restored: the artifact row stays
            %   active, and the file leaves lab.artifact_present.
            d = obj.pCurrentTabDef();
            if isempty(d) || d.Entity ~= "artifact"
                uialert(obj.Fig, "Select a file on the Files tab: what became of a " + ...
                    "file is recorded for that file.", "File disposition");
                return
            end
            [~, id] = obj.pRequireSelection("File disposition", "Select a row first.");
            if ismissing(id)
                return
            end
            obj.showFileDispositionDialog(id);
        end

        function onLocateFile(obj, ~, ~)
            %ONLOCATEFILE Is the selected artifact's file where it is recorded? Find it if not (Ctrl+O).
            d = obj.pCurrentTabDef();
            if isempty(d) || d.Entity ~= "artifact"
                uialert(obj.Fig, "Select a file on the Files tab to see whether it is " + ...
                    "where CarasLabDB expects it.", "Locate file");
                return
            end
            [~, id] = obj.pRequireSelection("Locate file", "Select a row first.");
            if ismissing(id)
                return
            end
            try
                obj.showFileAccessDialog(id);
            catch accessErr
                uialert(obj.Fig, string(accessErr.message), "Locate file");
            end
        end

        function onHusbandry(obj, ~, ~)
            %ONHUSBANDRY Open the daily husbandry entry table (Ctrl+H).
            obj.showHusbandryEntry();
        end

        function onIntegrity(obj, ~, ~)
            %ONINTEGRITY Show the database integrity report (Ctrl+I).
            obj.showIntegrityReport();
        end

        function onArtifactCopies(obj, ~, ~)
            %ONARTIFACTCOPIES Which file the selected artifact's file is a copy of; mark one (Ctrl+Shift+C).
            d = obj.pCurrentTabDef();
            if isempty(d) || d.Entity ~= "artifact"
                uialert(obj.Fig, "Select a file on the Files tab to see or record what it " + ...
                    "is a copy of.", "Copies of a file");
                return
            end
            [~, id] = obj.pRequireSelection("Copies of a file", "Select a row first.");
            if ismissing(id)
                return
            end
            try
                obj.showArtifactCopyDialog(id);
            catch copyErr
                uialert(obj.Fig, string(copyErr.message), "Copies of a file");
            end
        end

        function onCopyMoveFiles(obj, ~, ~)
            %ONCOPYMOVEFILES Copy or move files, with their records (Ctrl+M).
            try
                obj.showFileTransferDialog();
            catch transferErr
                uialert(obj.Fig, string(transferErr.message), "Copy or move files");
            end
        end

        function onColonyAdd(obj, ~, ~)
            %ONCOLONYADD Add a colony record of the tab shown (Ctrl+Shift+B).
            %   Protocols: a protocol, or, with a row selected, asked which:
            %   a protocol or an approved number of that one (only the number
            %   until cut-over). Protocol use: an approved number of
            %   the selected row's protocol. Assignments: put a subject on a
            %   protocol. Subjects: put the selected subject on one. Breeder
            %   pairs / Litters: a pair / a litter. Elsewhere it asks which.
            %   Until cut-over only the approved number is offered.
            if obj.pEnteredElsewhere("colony", "Add colony record")
                return
            end
            d = obj.pCurrentTabDef();
            entity = "";
            if ~isempty(d), entity = d.Entity; end
            switch entity
                case "protocol", obj.pAddOnProtocols(d);
                case "pair",     obj.showColonyEditor("pair", "add", "");
                case "litter",   obj.showColonyEditor("litter", "add", "");
                case "assignment", obj.showColonyEditor("assign", "add", "");
                case "subject"
                    [id, problem] = obj.pSelectedId(d);
                    if ismissing(id) && strlength(problem) > 0
                        uialert(obj.Fig, problem, "Assign a protocol");
                        return
                    end
                    if ismissing(id), id = ""; end
                    obj.showColonyEditor("assign", "add", id);
                case "usage"
                    [~, id] = obj.pRequireSelection("Approved numbers", ...
                        "Select the row of a protocol first.");
                    if ~ismissing(id)
                        obj.showColonyEditor("limit", "edit", id);
                    end
                otherwise
                    choice = uiconfirm(obj.Fig, "Which colony record do you want to add? " + ...
                        "(On a colony tab, Ctrl+Shift+B adds one of that tab's kind.)", ...
                        "Add colony record", "Options", ...
                        {'Protocol assignment', 'Protocol', 'Breeder pair', 'Litter', 'Cancel'}, ...
                        "DefaultOption", 1, "CancelOption", 5);
                    switch choice
                        case 'Protocol assignment', obj.showColonyEditor("assign", "add", "");
                        case 'Protocol',     obj.showColonyEditor("protocol", "add", "");
                        case 'Breeder pair', obj.showColonyEditor("pair", "add", "");
                        case 'Litter',       obj.showColonyEditor("litter", "add", "");
                    end
            end
        end

        function pAddOnProtocols(obj, d)
            %PADDONPROTOCOLS Add colony record… on the Protocols tab D.
            %   With no protocol selected: a new protocol. With one: asked,
            %   a new protocol or an approved number of the selected one (the
            %   form of the Protocol use tab). While protocols are entered in
            %   the master log only the number is offered.
            [id, problem] = obj.pSelectedId(d);
            if ismissing(id) && strlength(problem) > 0
                uialert(obj.Fig, problem, "Add colony record");
                return
            end
            [offered, why] = CarasLabDBApp.colonyOffers(obj.ColonyEntry, "add", "protocol");
            if ismissing(id)
                if offered
                    obj.showColonyEditor("protocol", "add", "");
                else
                    uialert(obj.Fig, why, "Add colony record");
                end
                return
            end
            if ~offered
                obj.showColonyEditor("limit", "edit", id);
                return
            end
            choice = uiconfirm(obj.Fig, "Add an approved number to protocol " + id + ...
                ", or a new protocol?", "Add colony record", "Options", ...
                {'Approved number', 'New protocol', 'Cancel'}, ...
                "DefaultOption", 1, "CancelOption", 3);
            switch choice
                case 'Approved number', obj.showColonyEditor("limit", "edit", id);
                case 'New protocol',    obj.showColonyEditor("protocol", "add", "");
            end
        end

        function tf = pTaggable(obj, d, alertTitle)
            %PTAGGABLE Whether the rows of tab D carry tags and variables; an alert if not.
            tf = ismember(d.Entity, ["project", "subject", "session", "event", "artifact"]);
            if ~tf
                uialert(obj.Fig, "The rows of the " + d.Title + " tab carry no tags or " + ...
                    "variables. They are kept on projects, subjects, sessions, events and " + ...
                    "files.", alertTitle);
            end
        end

        function onScanDirectories(obj, ~, ~)
            %ONSCANDIRECTORIES The directories searched for new files (Ctrl+Shift+D).
            obj.showScanDirectoriesDialog();
        end

        function onChat(obj, ~, ~)
            %ONCHAT Ask the database questions in plain language; read-only (Ctrl+Shift+A).
            try
                obj.showChatWindow();
            catch chatErr
                uialert(obj.Fig, string(chatErr.message), "Ask the database");
            end
        end

        function [d, id] = pRequireSelection(obj, alertTitle, noTabMessage)
            %PREQUIRESELECTION The browse tab and the id of its selected row, or an alert.
            %   [d, id] = pRequireSelection(obj, alertTitle, noTabMessage).
            %   ID is <missing> when there is nothing to act on, and the user
            %   has then been told why in an alert titled ALERTTITLE: this is
            %   not a browse tab (NOTABMESSAGE), no row is selected, or the
            %   selected row could not be identified (see PSELECTEDID). D is
            %   the tab definition ([] off the browse tabs).
            id = string(missing);
            d = obj.pCurrentTabDef();
            if isempty(d)
                uialert(obj.Fig, noTabMessage, alertTitle);
                return
            end
            [id, problem] = obj.pSelectedId(d);
            if ismissing(id)
                if strlength(problem) == 0
                    problem = "Select a row first.";
                end
                uialert(obj.Fig, problem, alertTitle);
            end
        end

        function onTableSelection(obj, key, evt)
            %ONTABLESELECTION Remember where a selection sits in the sorted display.
            %   SelectionChangedFcn of the browse tables. The event's
            %   DisplaySelection (the selection as displayed, after a column
            %   sort) is kept per tab so PSELECTEDID can cross-check the row
            %   it is about to act on. [] when the event carries none.
            ds = [];
            try
                if (isstruct(evt) && isfield(evt, "DisplaySelection")) ...
                        || (isobject(evt) && isprop(evt, "DisplaySelection"))
                    ds = evt.DisplaySelection;
                end
            catch
                ds = [];
            end
            obj.DisplaySel.(char(key)) = ds;
        end

        function [id, problem] = pSelectedId(obj, d)
            %PSELECTEDID Primary-key value of the selected row on tab D, or <missing>.
            %   [id, problem] = pSelectedId(obj, d). ID is <missing> when no
            %   row is selected (PROBLEM "") or when the selected row cannot
            %   be identified with certainty (PROBLEM says why, for an alert).
            %
            %   An edit, a correction or a tag must never land on a guessed
            %   row. While the table is unsorted, the Selection index and the
            %   Data row are the same thing. Once the user has sorted a
            %   column, the id read from Data at Selection is accepted only if
            %   the id read from DisplayData at the DisplaySelection of the
            %   last selection event is the same row; otherwise nothing is
            %   returned and the caller tells the user.
            id = string(missing);
            problem = "";
            t = obj.UI.Tables.(d.Key);
            sel = t.Selection;
            if isempty(sel) || isempty(t.Data)
                return
            end
            r = sel(1);
            data = t.Data;
            idCol = char(d.Columns(1));          % PK is always the first column
            if ~istable(data) || ~ismember(idCol, data.Properties.VariableNames) ...
                    || r < 1 || r > height(data)
                return
            end
            idData = string(data.(idCol)(r));

            shown = [];
            try
                shown = t.DisplayData;
            catch
            end
            sorted = false;
            if istable(shown) && height(shown) > 0 ...
                    && ismember(idCol, shown.Properties.VariableNames)
                sorted = ~isequal(reshape(string(shown.(idCol)), [], 1), ...
                                  reshape(string(data.(idCol)), [], 1));
            end
            if ~sorted
                id = idData;
                return
            end

            ds = [];
            if isfield(obj.DisplaySel, char(d.Key))
                ds = obj.DisplaySel.(char(d.Key));
            end
            if ~isempty(ds) && isnumeric(ds) && ds(1) >= 1 && ds(1) <= height(shown)
                idDisp = string(shown.(idCol)(ds(1)));
                if isscalar(idDisp) && isscalar(idData) && ~ismissing(idData) ...
                        && idDisp == idData
                    id = idData;
                    return
                end
            end
            problem = "The selected row could not be identified with certainty " + ...
                "while the table is sorted, so nothing was opened. Click the row " + ...
                "again; if this message comes back, press Refresh (Ctrl+R) to " + ...
                "clear the sort and select the row in the unsorted table.";
        end

        function onExport(obj, ~, ~)
            obj.exportToWorkspace();
        end

        function pRecallSql(obj, src, ~)
            %PRECALLSQL Load a history entry into the SQL editor.
            v = string(src.Value);
            if v == "(history)" || strlength(v) == 0
                return
            end
            obj.UI.SqlEditor.Value = cellstr(splitlines(v));
            src.Value = "(history)";   % reset the picker
        end

        function pRefreshSqlHistory(obj)
            %PREFRESHSQLHISTORY Rebuild the recall dropdown from prefs.
            items = ["(history)"; obj.Prefs.SqlHistory(:)];
            obj.UI.SqlHistory.Items = cellstr(items);
            obj.UI.SqlHistory.Value = "(history)";
        end

        function pOnClose(obj, ~, ~)
            %PONCLOSE Window close request -> tidy up via delete().
            delete(obj);
        end
    end

    % ==================================================================
    % Filter-panel helpers (shared across browse tabs)
    % ==================================================================
    methods (Access = ?CarasLabDBApp)
        function pPopulateFilterColumns(obj)
            %PPOPULATEFILTERCOLUMNS Refresh the per-row column dropdowns for the tab.
            d = obj.pCurrentTabDef();
            if isempty(d)
                % The Custom SQL tab has no browse columns. Blanking the
                % dropdowns here would orphan the filter values the user has
                % typed — they stay visible but stop being applied — so leave
                % the browse filters exactly as they are.
                return
            end
            % The words shown are the headings; the value is the column's name.
            items = ["(none)", d.Columns];
            words = ["(none)", CarasLabDBApp.columnHeading(d.Key, d.Columns)];
            for i = 1:obj.NumFilterRows
                w = obj.UI.Filter(i);
                prev = string(w.Col.Value);
                set(w.Col, "Items", cellstr(words), "ItemsData", cellstr(items));
                if ismember(prev, items)
                    w.Col.Value = char(prev);
                else
                    w.Col.Value = '(none)';
                end
            end
        end

        function rows = pReadFilterRows(obj)
            %PREADFILTERROWS Collect the non-empty filter rows as a struct array.
            rows = struct("Col", {}, "Mode", {}, "Val", {}, "Val2", {});
            for i = 1:obj.NumFilterRows
                w = obj.UI.Filter(i);
                col = string(w.Col.Value);
                if col == "(none)" || col == ""
                    continue
                end
                rows(end+1) = struct( ...
                    "Col", col, "Mode", string(w.Mode.Value), ...
                    "Val", string(w.Val.Value), "Val2", string(w.Val2.Value)); %#ok<AGROW>
            end
        end

        function onClearFilters(obj, ~, ~)
            for i = 1:obj.NumFilterRows
                w = obj.UI.Filter(i);
                w.Col.Value = '(none)';
                w.Mode.Value = 'Exact';
                w.Val.Value = '';
                w.Val2.Value = '';
            end
            obj.UI.QuickSearch.Value = '';
            obj.UI.TagFilter.Value = '';
            obj.refreshActiveTab();
        end
    end
end

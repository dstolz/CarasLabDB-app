function nDone = showFileTransferDialog(obj)
%SHOWFILETRANSFERDIALOG Copy or move files to another folder, and keep CarasLabDB's records in step.
%
%   n = showFileTransferDialog(obj)
%
%   Opened by "Copy / move files…" on the toolbar (Ctrl+M). Returns the
%   number of files copied or moved. The window "Copy or move files" has
%   three parts.
%
%   1. Find files. A storage location (storage root), the folder it is at on
%   this computer (from this computer's CarasLabDB client settings,
%   labclient.Settings, or typed) and a folder below it; "Include
%   subfolders" (on by default) looks in every folder below it too. File
%   names: a simplified pattern of the whole name -- * any characters, ?
%   one character, # one digit, [abc] one of, [!abc] none of, ; between
%   alternatives ("*.dat; *.mat") -- or, with "Regular expression", a MATLAB
%   regular expression (CARASLABDBAPP.NAMEPATTERN); empty: every file.
%   "Ignore case" (on by default). Tags: the grammar of the browse tabs'
%   Tags field ("stage:raw -qc:fail topic:*"): with tags, only files
%   CarasLabDB records with those tags are listed. A storage location that
%   cannot be reached, looks empty or holds another root's marker is
%   refused before anything is listed (CARASLABDBAPP.FILEACCESS). Find
%   (Ctrl+F) lists the files on disk and reads which of them CarasLabDB
%   records there now (CarasLabDB.getArtifacts, ActiveOnly=true,
%   PresentOnly=true: the current records, whatever "Active only" is). Nothing
%   is read or written by a search but the listing.
%
%   The list shows each file, whether CarasLabDB records it, where it would
%   go and what happened to it. A file is taken when its Use box is ticked;
%   a recorded file is ticked, one not recorded only with "Include files
%   not in CarasLabDB". A file that cannot be taken says why: several
%   records describe it, its size is not the recorded size, or its checksum
%   (blake3) cannot be computed here.
%
%   2. Where to. A storage location, the folder it is at on this computer,
%   a folder below it, and "Keep subfolders" (files found in subfolders go
%   to the same subfolders below the destination; otherwise all go directly
%   into it). The destination's storage location is judged as the searched
%   one is (CARASLABDBAPP.DESTINATIONROOTPROBLEM): one that cannot be
%   reached, looks empty or holds another root's marker is refused, with
%   its reason, before anything is copied, and it is looked at again before
%   each file. "New folder" + Create folder (Ctrl+N) makes a folder in the
%   destination and makes it the destination; a destination that does not
%   exist yet is created after asking. Operation: Copy or Move. A note,
%   kept with the record of each copy or move.
%
%   3. Copy files… / Move files… (Ctrl+S). Each ticked file is checked
%   first: nothing may be at its destination on disk (nothing is ever
%   overwritten), two files may not go to one place, and CarasLabDB may not
%   record a file at the destination already. A confirmation says how many
%   files and bytes go where, what is recorded, and what is skipped and why;
%   nothing happens until it is accepted. Then file by file
%   (CARASLABDBAPP.TRANSFERFILE):
%     * the file is copied and the copy read back; its checksum must be the
%       one CarasLabDB records (a recorded file) and the original's. A move
%       within one volume renames the file, which changes no byte, and then
%       reads it once to check it;
%     * the records: a copy of a recorded file is
%       CarasLabDB.recordArtifactCopy, in one transaction: a new record of
%       the same file at its new place (the source record's event,
%       checksum, algorithm, size, role, format, animal, session and
%       attributes, as stored), the 'ok' check just made of it, and the
%       record that it is a copy of the source (lab.artifact_copy); a move
%       is CarasLabDB.recordArtifactMove, in one transaction: the record at
%       the new place, the check, and a 'moved' entry in the file's history
%       (the old record keeps its path).
%       Both end by carrying the source record's tags and variables onto
%       the record at the new place, overwriting nothing recorded there; what
%       could not be carried (a retired tag, a single-valued tag or a
%       variable that record already has otherwise) is listed in the file's
%       Status and the summary. A file not recorded is
%       copied or moved without a record; a move of one is refused if
%       CarasLabDB records those bytes at its place after all (a path spelled
%       with other letter case, a record added since the search);
%     * if writing the record fails, the transfer is undone, so files and
%       records never disagree;
%     * a move to another volume removes the original only after its copy
%       is verified and recorded, and only if it is unchanged.
%   Nothing is deleted by this window: the only files it removes are its own
%   unfinished copies and, for a move, the original once its verified copy
%   is recorded.
%
%   Progress is shown in the window: a bar of the bytes processed (a copy
%   counts twice its size: the copy and the check of it), the file being
%   worked on, files and bytes done, the speed, the time taken and an
%   estimate of the time left. Stop (or Esc) stops between two chunks; the
%   file being worked on is then undone and the rest are not started. The
%   list says what happened to every file, and a summary follows.
%
%   The search settings, the operation and the window's place are kept
%   between sessions (getpref/setpref, through the app's preferences).
%
%   See also CARASLABDBAPP.TRANSFERFILE, CARASLABDBAPP.NAMEPATTERN,
%   CARASLABDB/RECORDARTIFACTMOVE, CARASLABDB/RECORDARTIFACTCOPY, CARASLABDBAPP.FILEACCESS.

    arguments
        obj (1,1) CarasLabDBApp
    end

    db = obj.Db;
    nDone = 0;
    busy = false;
    stopRequested = false;
    files = local_noFiles();
    searched = struct("RootId", NaN, "Mount", "", "Folder", "", "Recursive", false);

    roots = db.getStorageRoots();
    rootIds = reshape(double(roots.root_id), [], 1);
    rootNames = local_text(roots.name);
    P = obj.Prefs.Transfer;
    if ~ismember(P.Mode, ["copy", "move"])
        P.Mode = "copy";
    end

    % ---- window -------------------------------------------------------------
    f = uifigure("Name", "Copy or move files", ...
        "Position", local_geometry(P.Geometry, 1220, 840), "WindowStyle", "modal", ...
        "KeyPressFcn", @(~,e) onKey(e), "CloseRequestFcn", @(~,~) onClose());
    look = CarasLabDBApp.themeColors(f);        % the window's theme: light or dark
    GREY = look.Hint;
    g = uigridlayout(f, [7 1]);
    g.RowHeight = {20, 160, 34, '1x', 160, 96, 30};
    g.ColumnWidth = {'1x'};
    g.Padding = [12 12 12 12];
    g.RowSpacing = 6;

    uilabel(g, "FontColor", GREY, "Text", ...
        "Find files, choose where they go, then copy or move them. CarasLabDB's records follow " + ...
        "each file. Nothing is overwritten and nothing is deleted.");

    % ---- 1. find --------------------------------------------------------------
    findPanel = uipanel(g, "Title", "1. Find files");
    fg = uigridlayout(findPanel, [4 6]);
    fg.ColumnWidth = {130, 190, 130, '1x', 130, 200};
    fg.RowHeight = {26, 26, 26, 26};
    fg.Padding = [8 6 8 6];
    fg.RowSpacing = 6;
    local_at(uilabel(fg, "Text", "Storage location"), 1, 1);
    srcRootDd = local_rootDropdown(fg, rootIds, rootNames, "srcroot", ...
        "The storage location (storage root) the files are in", @(~,~) onSrcRootChanged());
    local_at(srcRootDd, 1, 2);
    local_at(uilabel(fg, "Text", "On this computer at", "HorizontalAlignment", "right"), 1, 3);
    srcMountEf = uieditfield(fg, "text", "Tag", "mount", ...
        "Placeholder", "the folder this storage location is on this computer", ...
        "Tooltip", "Where this storage location is on this computer, e.g. Z:\ or /mnt/nas-main");
    local_at(srcMountEf, 1, 4);
    local_at(CarasLabDBApp.withIcon(uibutton(fg, "Text", "Browse…", "Tooltip", "Choose the folder of the storage location", ...
        "ButtonPushedFcn", @(~,~) onBrowse(srcMountEf, srcMountEf)), "browse"), 1, 5);
    findBtn = CarasLabDBApp.withIcon(uibutton(fg, "Text", "Find", "Tag", "find", "FontWeight", "bold", ...
        "Tooltip", "List the files (Ctrl+F)", "ButtonPushedFcn", @(~,~) onFind()), "find");
    local_at(findBtn, 1, 6);
    local_at(uilabel(fg, "Text", "Folder"), 2, 1);
    srcFolderEf = uieditfield(fg, "text", "Tag", "folder", ...
        "Placeholder", "the whole storage location, or a folder below it", ...
        "Tooltip", "Files in this folder are listed; empty: the whole storage location");
    local_at(srcFolderEf, 2, [2 4]);
    local_at(CarasLabDBApp.withIcon(uibutton(fg, "Text", "Browse…", "Tooltip", "Choose a folder below the storage location", ...
        "ButtonPushedFcn", @(~,~) onBrowse(srcFolderEf, srcMountEf)), "browse"), 2, 5);
    recursiveCb = uicheckbox(fg, "Text", "Include subfolders", "Tag", "recursive", ...
        "Value", P.Recursive, "Tooltip", "Also list the files in every folder below this one");
    local_at(recursiveCb, 2, 6);
    local_at(uilabel(fg, "Text", "File names"), 3, 1);
    patternEf = uieditfield(fg, "text", "Tag", "pattern", "Value", char(P.Pattern));
    local_at(patternEf, 3, [2 4]);
    regexCb = uicheckbox(fg, "Text", "Regular expression", "Tag", "regex", "Value", P.Regex, ...
        "Tooltip", "Read the pattern as a MATLAB regular expression instead of the simple pattern", ...
        "ValueChangedFcn", @(~,~) onRegexChanged());
    local_at(regexCb, 3, 5);
    ignoreCb = uicheckbox(fg, "Text", "Ignore case", "Tag", "ignorecase", "Value", P.IgnoreCase, ...
        "Tooltip", "Match names regardless of upper and lower case");
    local_at(ignoreCb, 3, 6);
    local_at(uilabel(fg, "Text", "Tags (optional)"), 4, 1);
    tagsEf = uieditfield(fg, "text", "Tag", "tags", "Value", char(P.Tags), ...
        "Placeholder", "stage:raw -qc:fail topic:*", ...
        "Tooltip", "Only files CarasLabDB records with all these tags; -tag excludes; ns:* = any " + ...
        "tag of ns; a bare word = tag:word");
    local_at(tagsEf, 4, [2 4]);
    unregCb = uicheckbox(fg, "Text", "Include files not in CarasLabDB", "Tag", "unregistered", ...
        "Value", P.IncludeUnregistered, ...
        "Tooltip", "Also copy or move files CarasLabDB has no record of (no record is written for them)", ...
        "ValueChangedFcn", @(~,~) onIncludeUnregistered());
    local_at(unregCb, 4, [5 6]);

    statusLbl = uilabel(g, "Tag", "status", "FontColor", GREY, "WordWrap", "on", "Text", "");

    tbl = uitable(g, "Tag", "files", "RowName", {}, "ColumnSortable", false, ...
        "SelectionType", "row", "Multiselect", "off", ...
        "CellEditCallback", @(~,e) onUseEdited(e));

    % ---- 2. where to ------------------------------------------------------------
    destPanel = uipanel(g, "Title", "2. Where to");
    dg = uigridlayout(destPanel, [4 6]);
    dg.ColumnWidth = {130, 190, 130, '1x', 130, 200};
    dg.RowHeight = {26, 26, 26, 26};
    dg.Padding = [8 6 8 6];
    dg.RowSpacing = 6;
    local_at(uilabel(dg, "Text", "Storage location"), 1, 1);
    destRootDd = local_rootDropdown(dg, rootIds, rootNames, "destroot", ...
        "The storage location (storage root) the files go to", @(~,~) onDestRootChanged());
    local_at(destRootDd, 1, 2);
    local_at(uilabel(dg, "Text", "On this computer at", "HorizontalAlignment", "right"), 1, 3);
    destMountEf = uieditfield(dg, "text", "Tag", "destmount", ...
        "Placeholder", "the folder this storage location is on this computer", ...
        "Tooltip", "Where the destination storage location is on this computer", ...
        "ValueChangedFcn", @(~,~) showFiles());
    local_at(destMountEf, 1, 4);
    local_at(CarasLabDBApp.withIcon(uibutton(dg, "Text", "Browse…", "Tooltip", "Choose the folder of the storage location", ...
        "ButtonPushedFcn", @(~,~) onBrowse(destMountEf, destMountEf)), "browse"), 1, 5);
    local_at(uilabel(dg, "Text", "Folder"), 2, 1);
    destFolderEf = uieditfield(dg, "text", "Tag", "destfolder", ...
        "Placeholder", "a folder below the storage location (empty: the storage location itself)", ...
        "Tooltip", "The files go into this folder", "ValueChangedFcn", @(~,~) showFiles());
    local_at(destFolderEf, 2, [2 4]);
    local_at(CarasLabDBApp.withIcon(uibutton(dg, "Text", "Browse…", "Tooltip", "Choose the destination folder", ...
        "ButtonPushedFcn", @(~,~) onBrowse(destFolderEf, destMountEf)), "browse"), 2, 5);
    keepSubCb = uicheckbox(dg, "Text", "Keep subfolders", "Tag", "keepsub", ...
        "Value", P.KeepSubfolders, ...
        "Tooltip", "Files found in subfolders go to the same subfolders below the destination", ...
        "ValueChangedFcn", @(~,~) showFiles());
    local_at(keepSubCb, 2, 6);
    local_at(uilabel(dg, "Text", "New folder"), 3, 1);
    newNameEf = uieditfield(dg, "text", "Tag", "newname", ...
        "Placeholder", "name of a folder to make in the destination folder", ...
        "Tooltip", "Create folder (Ctrl+N) makes it and makes it the destination");
    local_at(newNameEf, 3, [2 4]);
    createBtn = CarasLabDBApp.withIcon(uibutton(dg, "Text", "Create folder", "Tag", "create", ...
        "Tooltip", "Make this folder in the destination folder and go into it (Ctrl+N)", ...
        "ButtonPushedFcn", @(~,~) onCreateFolder()), "newfolder");
    local_at(createBtn, 3, 5);
    local_at(uilabel(dg, "Text", "Operation"), 4, 1);
    modeDd = uidropdown(dg, "Tag", "mode", "Items", {'Copy', 'Move'}, ...
        "ItemsData", {'copy', 'move'}, "Value", char(P.Mode), ...
        "Tooltip", "Copy: the original stays. Move: the original goes once its copy is verified and recorded.", ...
        "ValueChangedFcn", @(~,~) onModeChanged());
    local_at(modeDd, 4, 2);
    local_at(uilabel(dg, "Text", "Note (optional)", "HorizontalAlignment", "right"), 4, 3);
    noteEf = uieditfield(dg, "text", "Tag", "note", "Placeholder", "kept with the record of each copy or move", ...
        "Tooltip", "Stored with the record of each recorded file's copy or move");
    local_at(noteEf, 4, [4 6]);

    % ---- progress -------------------------------------------------------------
    progPanel = uipanel(g, "Title", "Progress");
    pg = uigridlayout(progPanel, [3 2]);
    pg.ColumnWidth = {'1x', 90};
    pg.RowHeight = {22, 20, 20};
    pg.Padding = [8 6 8 6];
    pg.RowSpacing = 4;
    progBar = uigridlayout(pg, [1 2], "Padding", [0 0 0 0], "ColumnSpacing", 0, ...
        "BackgroundColor", look.Track);
    progBar.ColumnWidth = {'1x', '1000x'};
    local_at(progBar, 1, 1);
    barFill = uipanel(progBar, "BackgroundColor", look.Fill, "BorderType", "none");
    local_at(barFill, 1, 1);
    barRest = uipanel(progBar, "BackgroundColor", look.Track, "BorderType", "none");
    local_at(barRest, 1, 2);
    stopBtn = CarasLabDBApp.withIcon(uibutton(pg, "Text", "Stop", "Tag", "stop", "Enable", "off", ...
        "Tooltip", "Stop after undoing the file being worked on (Esc)", ...
        "ButtonPushedFcn", @(~,~) requestStop()), "stop");
    local_at(stopBtn, 1, 2);
    progLine1 = uilabel(pg, "Tag", "progress", "Text", "Nothing is running.");
    local_at(progLine1, 2, [1 2]);
    progLine2 = uilabel(pg, "Tag", "progresstime", "FontColor", GREY, "Text", "");
    local_at(progLine2, 3, [1 2]);

    % ---- footer -----------------------------------------------------------------
    foot = uigridlayout(g, [1 7]);
    foot.ColumnWidth = {'1x', 92, 104, 98, 74, 90, 150};
    foot.Padding = [0 0 0 0];
    uilabel(foot, "FontColor", GREY, "Text", ...
        "Tick the files to take. Grey rows are done or cannot be taken; the Status says why.");
    tickAllBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "Tick all", "Tag", "tickall", ...
        "Tooltip", "Tick every file that can be taken (Ctrl+A)", "ButtonPushedFcn", @(~,~) onTickAll(true)), "tickall");
    untickBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "Untick all", "Tag", "untickall", ...
        "Tooltip", "Untick every file", "ButtonPushedFcn", @(~,~) onTickAll(false)), "untickall");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Shortcuts", "Tooltip", "Keyboard shortcuts (Ctrl+?)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.showShortcutHelp(f, "transfer")), "keyboard");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Help", ...
        "Tooltip", "More about this window, in the web browser (F1)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.openHelp("app.files.transfer", f)), "help");
    closeBtn = uibutton(foot, "Text", "Close", "Tooltip", "Close (Esc)", ...
        "ButtonPushedFcn", @(~,~) onClose());
    startBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "Copy files…", "Tag", "start", "FontWeight", "bold", ...
        "Tooltip", "Copy or move the ticked files (Ctrl+S); asks first", ...
        "ButtonPushedFcn", @(~,~) onStart()), "transfer");

    inputs = {srcRootDd, srcMountEf, srcFolderEf, recursiveCb, patternEf, regexCb, ignoreCb, ...
        tagsEf, unregCb, findBtn, destRootDd, destMountEf, destFolderEf, keepSubCb, newNameEf, ...
        createBtn, modeDd, noteEf, tickAllBtn, untickBtn, closeBtn, startBtn};

    onSrcRootChanged();
    onDestRootChanged();
    onRegexChanged();
    onModeChanged();
    showFiles();
    statusLbl.Text = "Say where the files are, then press Find (Ctrl+F).";

    uiwait(f);
    if isvalid(f)
        keepPrefs();
        delete(f);
    end
    if nDone > 0
        obj.pStatus("Copied or moved " + string(nDone) + " file(s)");
        obj.refreshActiveTab();
    end
    return

    % ---- nested callbacks -----------------------------------------------------
    function onKey(e)
        %ONKEY Ctrl+F find, Ctrl+S start, Ctrl+N new folder, Ctrl+A tick all, Esc stop/close, Ctrl+? help.
        mods = string(e.Modifier);
        ctrl = any(mods == "control") || any(mods == "command");
        key  = string(e.Key);
        if ctrl && (ismember(key, ["slash", "questionmark", "help"]) || ...
                string(e.Character) == "?")
            CarasLabDBApp.showShortcutHelp(f, "transfer");
        elseif key == "f1"
            CarasLabDBApp.openHelp("app.files.transfer", f);
        elseif key == "escape"
            onClose();
        elseif busy
            return
        elseif key == "f" && ctrl
            onFind();
        elseif key == "s" && ctrl
            onStart();
        elseif key == "n" && ctrl
            onCreateFolder();
        elseif key == "a" && ctrl
            onTickAll(true);
        end
    end

    function onClose()
        %ONCLOSE Close (Esc): while a transfer runs, stop it instead.
        if busy
            requestStop();
        else
            uiresume(f);
        end
    end

    function requestStop()
        if busy
            stopRequested = true;
            progLine2.Text = "Stopping: the file being worked on is undone, the rest are not started…";
        end
    end

    function keepPrefs()
        %KEEPPREFS Remember the settings for the next time (saved with the app's preferences).
        q = obj.Prefs.Transfer;
        q.Geometry = f.Position;
        q.Recursive = logical(recursiveCb.Value);
        q.KeepSubfolders = logical(keepSubCb.Value);
        q.Regex = logical(regexCb.Value);
        q.IgnoreCase = logical(ignoreCb.Value);
        q.Pattern = string(patternEf.Value);
        q.Tags = string(tagsEf.Value);
        q.Mode = string(modeDd.Value);
        q.IncludeUnregistered = logical(unregCb.Value);
        obj.Prefs.Transfer = q;
    end

    function onSrcRootChanged()
        if ~isempty(rootIds)
            srcMountEf.Value = char(local_mappedPath(rootNames(rootIds == srcRootDd.Value)));
        end
    end

    function onDestRootChanged()
        if ~isempty(rootIds)
            destMountEf.Value = char(local_mappedPath(rootNames(rootIds == destRootDd.Value)));
            destFolderEf.Value = '';
        end
        showFiles();
    end

    function onRegexChanged()
        if regexCb.Value
            patternEf.Placeholder = "a regular expression the name must match, e.g. ^SUBJ-ID-04\d\d_.*\.dat$";
            patternEf.Tooltip = "MATLAB regular expression, matched anywhere in the name unless " + ...
                "anchored with ^ and $; empty: every file";
        else
            patternEf.Placeholder = "*.dat; SUBJ-ID-04##_*.mat   (* any text, ? one character, # one digit, " + ...
                "[abc] one of, ; or)";
            patternEf.Tooltip = "The whole file name: * any characters, ? one character, # one " + ...
                "digit, [abc] one of, [!abc] none of, ; between alternatives. Empty: every file.";
        end
    end

    function onModeChanged()
        if string(modeDd.Value) == "move"
            startBtn.Text = "Move files…";
        else
            startBtn.Text = "Copy files…";
        end
        showFiles();
    end

    function onBrowse(field, mountField)
        %ONBROWSE Choose a folder for FIELD, starting from what it holds.
        start = string(field.Value);
        if strlength(start) == 0 || ~isfolder(start)
            start = string(mountField.Value);
        end
        if strlength(start) == 0 || ~isfolder(start)
            start = string(pwd);
        end
        chosen = uigetdir(char(start), "Choose a folder");
        figure(f);
        if ~isequal(chosen, 0)
            field.Value = chosen;
            showFiles();
        end
    end

    function onIncludeUnregistered()
        if isempty(files)
            showFiles();
            return
        end
        for k = find(~[files.Registered] & ~[files.Done] & [files.Problem] == "")
            files(k).Use = logical(unregCb.Value);
        end
        showFiles();
    end

    function onTickAll(value)
        if busy
            return
        end
        for k = 1:numel(files)
            files(k).Use = value && local_takeable(files(k), unregCb.Value);
        end
        showFiles();
    end

    function onUseEdited(e)
        %ONUSEEDITED A Use box was ticked or unticked.
        r = e.Indices(1);
        if busy || r > numel(files)
            showFiles();
            return
        end
        want = logical(e.NewData);
        if want && ~local_takeable(files(r), unregCb.Value)
            want = false;
            statusLbl.Text = files(r).Name + " cannot be taken: " + local_whyNot(files(r));
        end
        files(r).Use = want;
        showFiles();
    end

    function showFiles()
        %SHOWFILES Put FILES in the table, with where each would go.
        [destOk, destFolder, destMount, destRid] = destination(false);
        goes = strings(numel(files), 1);
        if destOk
            for k = 1:numel(files)
                [~, rel] = local_destFor(files(k), destFolder, destMount, ...
                    keepSubCb.Value && searched.Recursive);
                goes(k) = local_place(destRid, rel, rootIds, rootNames);
            end
        end
        tbl.Data = local_table(files, goes, rootIds, rootNames, searched.RootId, unregCb.Value);
        tbl.ColumnEditable = [true, false(1, width(tbl.Data) - 1)];
        tbl.ColumnWidth = {40, 'auto', 'auto', 80, 110, 'auto', 'auto'};
        try
            removeStyle(tbl);
            grey = find([files.Done] | ~arrayfun(@(x) local_takeable(x, unregCb.Value), files));
            warn = find([files.Problem] ~= "" & ~[files.Done]);
            if ~isempty(grey)
                addStyle(tbl, uistyle("FontColor", look.DoneRow), "row", grey);
            end
            if ~isempty(warn)
                addStyle(tbl, uistyle("BackgroundColor", look.WarnRow), "row", warn);
            end
            ok = find([files.Done] & startsWith([files.Status], ["Copied", "Moved"]));
            if ~isempty(ok)
                addStyle(tbl, uistyle("BackgroundColor", look.OkRow), "row", ok);
            end
        catch
            % Colouring is a convenience; the Status column says the same.
        end
    end

    function [ok, folder, mount, rid, rootName, why] = destination(mustExist)
        %DESTINATION The destination storage root, its mount and the folder, or why not.
        %   With MUSTEXIST false, a folder not made yet is accepted (as typed).
        ok = false;
        folder = "";
        mount = "";
        rid = NaN;
        rootName = "";
        why = "";
        if isempty(rootIds)
            why = "There is no storage location to copy or move to.";
            return
        end
        rid = double(destRootDd.Value);
        rootName = rootNames(rootIds == rid);
        rootName = rootName(1);
        typed = strtrim(string(destMountEf.Value));
        if strlength(typed) == 0
            why = "Say where storage location " + rootName + " is on this computer (""On this " + ...
                "computer at"" under Where to).";
            return
        end
        % The root itself is judged as the searched one is: a file put under
        % another root's folder, or under a mount point whose share is not
        % mounted, would be recorded as a file of this root.
        why = CarasLabDBApp.destinationRootProblem(typed, rootName);
        if strlength(why) > 0
            return
        end
        mount = local_folder(typed);
        if ismissing(mount)
            why = "The folder " + typed + " (storage location " + rootName + ") cannot be found " + ...
                "on this computer.";
            return
        end
        folder = mount;
        typedFolder = strtrim(string(destFolderEf.Value));
        if strlength(typedFolder) > 0
            existing = local_folder(typedFolder);
            if ismissing(existing)
                if mustExist
                    why = "The destination folder " + typedFolder + " does not exist.";
                    return
                end
                folder = local_absolute(typedFolder);
            else
                folder = existing;
            end
            if ~local_isBelow(folder, mount)
                why = folder + " is not inside " + mount + ", where storage location " + ...
                    rootName + " is: a file there could not be recorded in it.";
                return
            end
        end
        ok = true;
    end

    function setBusy(tf)
        busy = tf;
        state = "on";
        if tf
            state = "off";
        end
        for k = 1:numel(inputs)
            inputs{k}.Enable = state;
        end
        tbl.Enable = state;
        if tf
            stopBtn.Enable = "on";
        else
            stopBtn.Enable = "off";
        end
        stopRequested = false;
        drawnow;
    end

    function setBar(fraction)
        fraction = min(max(fraction, 0), 1);
        filled = round(1000 * fraction);
        progBar.ColumnWidth = {sprintf('%dx', max(filled, 1)), sprintf('%dx', max(1000 - filled, 1))};
    end

    % ---- 1. find ------------------------------------------------------------------
    function onFind()
        %ONFIND Find (Ctrl+F): list the files and read which ones CarasLabDB records.
        if busy || isempty(rootIds)
            return
        end
        rid = double(srcRootDd.Value);
        rootName = rootNames(rootIds == rid);
        rootName = rootName(1);
        typedMount = strtrim(string(srcMountEf.Value));
        if strlength(typedMount) == 0
            uialert(f, "Say where storage location " + rootName + " is on this computer " + ...
                "(""On this computer at""). Nothing was listed.", "Copy or move files");
            return
        end
        ra = CarasLabDBApp.fileAccess(typedMount, "", RootName=rootName);
        if ra.State ~= "root_ok"
            uialert(f, ra.Title + newline + newline + ra.Message + newline + newline + ...
                "Nothing was listed.", "Copy or move files");
            return
        end
        mount = local_folder(typedMount);
        folder = mount;
        if strlength(strtrim(string(srcFolderEf.Value))) > 0
            folder = local_folder(srcFolderEf.Value);
            if ismissing(folder)
                uialert(f, "The folder " + string(srcFolderEf.Value) + " cannot be found on this " + ...
                    "computer. Nothing was listed.", "Copy or move files");
                return
            end
            if ~local_isBelow(folder, mount)
                uialert(f, folder + " is not inside " + mount + ", where storage location " + ...
                    rootName + " is. Nothing was listed.", "Copy or move files");
                return
            end
        end
        [re, why] = CarasLabDBApp.namePattern(string(patternEf.Value), Regex=regexCb.Value);
        if strlength(why) > 0
            uialert(f, "The file-name pattern is not valid: " + why + ". Nothing was listed.", ...
                "Copy or move files");
            return
        end
        caseOpt = {};
        if ignoreCb.Value
            caseOpt = {'ignorecase'};
        end
        if strlength(re) == 0
            nameOk = @(names) true(size(names));
        else
            nameOk = @(names) local_nameMatches(names, re, caseOpt);
        end
        [allOf, noneOf] = local_tagTokens(string(tagsEf.Value));
        useTags = ~isempty(allOf) || ~isempty(noneOf);
        recursive = logical(recursiveCb.Value);

        setBusy(true);
        cleanup = onCleanup(@() setBusy(false)); %#ok<NASGU>
        t0 = tic;
        setBar(0);
        progLine1.Text = "Listing the files in " + folder + "…";
        progLine2.Text = "";
        try
            [paths, sizes, listed] = local_listFiles(folder, nameOk, recursive, @listTick);
        catch listErr
            if listErr.identifier == "CarasLabDBApp:transferStopped"
                progLine1.Text = "Listing stopped. The list below is that of the last search.";
            else
                progLine1.Text = "Listing failed.";
                uialert(f, "The files could not be listed: " + string(listErr.message), ...
                    "Copy or move files");
            end
            return
        end
        progLine1.Text = "Reading what CarasLabDB records in " + folder + "…";
        drawnow;
        folderRel = "";
        if ~local_samePath(folder, mount)
            folderRel = local_relative(folder, mount);
        end
        try
            if strlength(folderRel) == 0
                A = db.getArtifacts(StorageRootId=rid, ActiveOnly=true, PresentOnly=true, ...
                    Tags=allOf, NotTags=noneOf);
            else
                A = db.getArtifacts(StorageRootId=rid, PathPrefix=folderRel + "/", ...
                    ActiveOnly=true, PresentOnly=true, Tags=allOf, NotTags=noneOf);
            end
        catch dbErr
            progLine1.Text = "CarasLabDB could not be read.";
            uialert(f, "CarasLabDB's records could not be read: " + string(dbErr.message) + ...
                newline + newline + "Nothing was listed.", "Copy or move files");
            return
        end

        % Which listed file each record is about (on Windows, ignoring case).
        recRel = strings(0, 1);
        if height(A) > 0
            recRel = local_text(A.relative_path);
        end
        keyOf = @(rel) local_key(rel);
        byPath = containers.Map('KeyType', 'char', 'ValueType', 'any');
        for k = 1:numel(recRel)
            key = char(keyOf(recRel(k)));
            if isKey(byPath, key)
                byPath(key) = [byPath(key), k];
            else
                byPath(key) = k;
            end
        end
        fresh = local_noFiles();
        seen = false(numel(recRel), 1);
        for i = 1:numel(paths)
            rel = local_relative(paths(i), mount);
            key = char(keyOf(rel));
            hits = [];
            if isKey(byPath, key)
                hits = byPath(key);
                seen(hits) = true;
            end
            if useTags && isempty(hits)
                continue
            end
            fresh(end+1) = local_file(paths(i), rel, folder, sizes(i), A, hits); %#ok<AGROW>
            if ~fresh(end).Registered
                fresh(end).Use = fresh(end).Problem == "" && logical(unregCb.Value);
            end
        end
        files = fresh;
        searched = struct("RootId", rid, "Mount", mount, "Folder", folder, "Recursive", recursive);

        % Records in the folder whose file was not found on disk (matching the search).
        notOnDisk = 0;
        for k = find(~seen)'
            below = recRel(k);
            if strlength(folderRel) > 0
                below = extractAfter(below, strlength(folderRel) + 1);
            end
            if ~recursive && contains(below, "/")
                continue
            end
            parts = split(below, "/");
            if nameOk(parts(end))
                notOnDisk = notOnDisk + 1;
            end
        end

        showFiles();
        where = local_place(rid, folderRel, rootIds, rootNames);
        nRec = nnz([files.Registered]);
        note = "Found " + string(numel(files)) + " file(s) in " + where;
        if recursive
            note = note + " and its subfolders";
        end
        note = note + ": " + string(nRec) + " recorded in CarasLabDB, " + ...
            string(numel(files) - nRec) + " not.";
        if useTags
            note = note + " Only files recorded with the tags " + strtrim(string(tagsEf.Value)) + ...
                " are listed.";
        end
        nBad = nnz([files.Problem] ~= "");
        if nBad > 0
            note = note + " " + string(nBad) + " cannot be taken (see Status).";
        end
        if notOnDisk > 0
            note = note + " " + string(notOnDisk) + " file(s) CarasLabDB records here were not " + ...
                "found on disk (the integrity report, Ctrl+I, looks into that).";
        end
        if listed.Unreadable > 0 || listed.TooDeep > 0
            note = note + " Not every folder could be listed (" + string(listed.Unreadable) + ...
                " could not be opened, " + string(listed.TooDeep) + " too deep).";
        end
        statusLbl.Text = note;
        statusLbl.Tooltip = note;
        progLine1.Text = "Listed " + string(listed.Files) + " file(s) in " + ...
            string(listed.Folders) + " folder(s) in " + local_duration(toc(t0)) + ".";
        progLine2.Text = "";

        function listTick(soFar)
            if stopRequested
                error("CarasLabDBApp:transferStopped", "Stopped.");
            end
            progLine1.Text = "Listing: " + string(soFar.Folders) + " folder(s), " + ...
                string(soFar.Files) + " file(s), " + string(soFar.Matched) + " named as asked · " + ...
                local_duration(toc(t0));
            progLine2.Text = "Now in: " + soFar.Current;
            drawnow;
        end
    end

    % ---- 2. a new folder ----------------------------------------------------------------
    function onCreateFolder()
        %ONCREATEFOLDER Create folder (Ctrl+N): make the named folder in the destination and go into it.
        if busy
            return
        end
        name = strtrim(string(newNameEf.Value));
        why = local_folderNameProblem(name);
        if strlength(why) > 0
            uialert(f, why, "Create folder");
            return
        end
        [ok, parent, ~, ~, ~, why] = destination(true);
        if ~ok
            uialert(f, why + " No folder was made.", "Create folder");
            return
        end
        target = string(fullfile(parent, strjoin(split(name, "/"), filesep)));
        if isfolder(target)
            destFolderEf.Value = char(target);
            newNameEf.Value = '';
            statusLbl.Text = "The folder " + target + " exists already; it is now the destination.";
            showFiles();
            return
        end
        if isfile(target)
            uialert(f, "There is a file called " + name + " in " + parent + ". No folder was made.", ...
                "Create folder");
            return
        end
        [made, msg] = mkdir(char(target));
        if ~made
            uialert(f, "The folder could not be made: " + string(msg), "Create folder");
            return
        end
        destFolderEf.Value = char(target);
        newNameEf.Value = '';
        statusLbl.Text = "Made the folder " + target + "; it is now the destination.";
        showFiles();
    end

    % ---- 3. copy or move ------------------------------------------------------------------
    function onStart()
        %ONSTART Copy files… / Move files… (Ctrl+S): check, confirm, then transfer file by file.
        if busy
            return
        end
        mode = string(modeDd.Value);
        verb = "Copy";
        if mode == "move"
            verb = "Move";
        end
        pick = find([files.Use] & ~[files.Done]);
        if isempty(pick)
            uialert(f, "Tick the files to " + lower(verb) + " first (Find lists them).", ...
                verb + " files");
            return
        end

        [ok, destFolder, destMount, destRid, destRoot, why] = destination(false);
        if ~ok
            uialert(f, why + " Nothing was done.", verb + " files");
            return
        end
        if ~isfolder(destFolder)
            answer = uiconfirm(f, "The destination folder " + destFolder + " does not exist yet." + ...
                newline + newline + "Make it?", "Make the folder", ...
                "Options", {'Make the folder', 'Cancel'}, "DefaultOption", 1, "CancelOption", 2);
            if string(answer) ~= "Make the folder"
                return
            end
            [made, msg] = mkdir(char(destFolder));
            if ~made
                uialert(f, "The folder could not be made: " + string(msg) + " Nothing was done.", ...
                    verb + " files");
                return
            end
            destFolder = local_folder(destFolder);
            destFolderEf.Value = char(destFolder);
        end
        keepSub = keepSubCb.Value && searched.Recursive;
        note = strtrim(string(noteEf.Value));
        if strlength(note) == 0
            note = string(missing);
        end

        % Check each ticked file against the disk and CarasLabDB before asking.
        setBusy(true);
        cleanup = onCleanup(@() setBusy(false)); %#ok<NASGU>
        setBar(0);
        skipped = strings(0, 1);
        planned = [];
        keys = strings(0, 1);
        try
            for n = 1:numel(pick)
                k = pick(n);
                if stopRequested
                    error("CarasLabDBApp:transferStopped", "Stopped.");
                end
                progLine1.Text = "Checking the destination of file " + string(n) + " of " + ...
                    string(numel(pick)) + "…";
                progLine2.Text = files(k).Name;
                setBar(n / numel(pick));
                drawnow;
                [dst, rel] = local_destFor(files(k), destFolder, destMount, keepSub);
                files(k).Dst = dst;
                files(k).DstRel = rel;
                problem = local_destinationProblem(db, files(k), dst, rel, destRid, ...
                    searched.RootId, keys);
                if strlength(problem) > 0
                    files(k).Status = "Skipped: " + problem;
                    skipped(end+1) = files(k).Name + ": " + problem; %#ok<AGROW>
                    continue
                end
                planned(end+1) = k; %#ok<AGROW>
                keys(end+1) = local_key(string(destRid) + ":" + rel); %#ok<AGROW>
            end
        catch checkErr
            progLine1.Text = "Checking stopped. Nothing was done.";
            progLine2.Text = "";
            if checkErr.identifier ~= "CarasLabDBApp:transferStopped"
                uialert(f, "The files could not be checked: " + string(checkErr.message) + ...
                    " Nothing was done.", verb + " files");
            end
            showFiles();
            return
        end
        progLine1.Text = "Nothing is running.";
        progLine2.Text = "";
        setBar(0);
        showFiles();
        if isempty(planned)
            uialert(f, "None of the ticked files can be taken:" + newline + ...
                local_list(skipped, 8) + newline + newline + "Nothing was done.", verb + " files");
            return
        end

        question = local_question(files(planned), mode, skipped, ...
            local_place(searched.RootId, local_relOrEmpty(searched.Folder, searched.Mount), ...
                rootIds, rootNames), ...
            local_place(destRid, local_relOrEmpty(destFolder, destMount), rootIds, rootNames), ...
            keepSub, destRoot);
        okText = verb + " files";
        answer = uiconfirm(f, question, verb + " files", "Options", {char(okText), 'Cancel'}, ...
            "DefaultOption", 2, "CancelOption", 2);
        if string(answer) ~= okText
            for k = planned
                files(k).Status = "";
            end
            showFiles();
            return
        end

        % ---- the transfer ------------------------------------------------------------
        est = zeros(1, numel(files));
        for k = planned
            est(k) = local_estimate(files(k), mode, destFolder);
        end
        total = sum(est);
        doneBytes = 0;
        nOk = 0;
        nRecorded = 0;
        failed = strings(0, 1);
        warned = strings(0, 1);
        t0 = tic;
        last = -Inf;
        current = 0;
        stoppedAt = 0;
        for n = 1:numel(planned)
            k = planned(n);
            current = n;
            if stopRequested
                stoppedAt = n;
                break
            end
            r = files(k);
            files(k).Status = "Working…";
            started = false;
            try
                % Inside the try: TICK draws, which runs a waiting click on
                % Stop, and then throws. A Stop that lands here ends the run
                % as one during a file does, with this file not started.
                tick(0, est(k), true);
                started = true;
                % Looked at again before each file: a share that dropped
                % since Start leaves its mount point, an empty folder.
                rootWhy = CarasLabDBApp.destinationRootProblem(destMount, destRoot);
                if strlength(rootWhy) > 0
                    error("CarasLabDBApp:destinationRoot", "%s", rootWhy);
                end
                local_ensureFolder(fileparts(r.Dst));
                problem = local_destinationProblem(db, r, r.Dst, r.DstRel, destRid, ...
                    searched.RootId, strings(0, 1));
                if strlength(problem) > 0
                    error("CarasLabDBApp:destinationTaken", "%s", problem);
                end
                recordFcn = [];
                if r.Registered && mode == "copy"
                    recordFcn = @(info) local_registerCopy(db, r, destRid, r.DstRel, info, note);
                elseif r.Registered
                    recordFcn = @(info) local_recordMove(db, r, destRid, r.DstRel, info, note);
                elseif mode == "move"
                    recordFcn = @(info) local_notRecordedAfterAll(db, r, searched.RootId, info);
                end
                expected = "";
                algo = "sha256";
                if r.Registered
                    expected = r.Checksum;
                    algo = r.Algo;
                end
                out = CarasLabDBApp.transferFile(r.Abs, r.Dst, Mode=mode, Algo=algo, ...
                    Expected=expected, RecordFcn=recordFcn, ...
                    ProgressFcn=@(d, c) tick(d, c, false));
                files(k).Done = true;
                files(k).Use = false;
                files(k).Status = local_doneText(r, mode, out);
                nOk = nOk + 1;
                if r.Registered
                    nRecorded = nRecorded + 1;
                end
                w = local_warning(out);
                if strlength(w) > 0
                    warned(end+1) = r.Name + ": " + w; %#ok<AGROW>
                end
            catch err
                if err.identifier == "CarasLabDBApp:transferStopped"
                    if ~started
                        stoppedAt = n;      % nothing of this file was touched
                        break
                    end
                    files(k).Status = "Stopped: this file was undone; nothing changed for it.";
                    stoppedAt = n + 1;
                    doneBytes = doneBytes + est(k);
                    break
                end
                files(k).Status = local_failText(err);
                failed(end+1) = r.Name + ": " + files(k).Status; %#ok<AGROW>
            end
            doneBytes = doneBytes + est(k);
        end
        if stoppedAt > 0
            for m = stoppedAt:numel(planned)
                files(planned(m)).Status = "Not started: stopped.";
            end
        end
        took = toc(t0);
        nDone = nDone + nOk;
        setBar(doneBytes / max(total, 1));
        progLine1.Text = verb + ": " + string(nOk) + " of " + string(numel(planned)) + ...
            " file(s) done in " + local_duration(took) + ".";
        progLine2.Text = local_bytes(doneBytes) + " processed.";
        showFiles();

        summary = local_summary(verb, nOk, numel(planned), nRecorded, failed, warned, skipped, ...
            stoppedAt > 0, took);
        statusLbl.Text = extractBefore(summary + newline, newline);
        if isempty(failed) && stoppedAt == 0 && isempty(warned)
            icon = "success";
        else
            icon = "warning";
        end
        heading = verb + " finished";
        if stoppedAt > 0
            heading = verb + " stopped";
        end
        uialert(f, summary, heading, "Icon", icon);

        function tick(doneInFile, cost, force)
            %TICK Progress of the transfer: the bar, the file, bytes, speed, time taken and left.
            if cost ~= est(k)
                total = total + cost - est(k);
                est(k) = cost;
            end
            if stopRequested
                error("CarasLabDBApp:transferStopped", "Stopped.");
            end
            if ~force && toc(t0) - last < 0.2
                return
            end
            last = toc(t0);
            done = doneBytes + doneInFile;
            setBar(done / max(total, 1));
            took = toc(t0);
            progLine1.Text = verb + " file " + string(current) + " of " + string(numel(planned)) + ...
                ": " + files(k).Name + "  →  " + local_place(destRid, files(k).DstRel, rootIds, rootNames);
            timing = local_bytes(done) + " of " + local_bytes(total) + " · " + ...
                string(nOk) + " file(s) done · " + local_duration(took);
            if took >= 1 && done > 0
                timing = timing + " · " + local_bytes(done / took) + "/s";
            end
            if took >= 2 && done > 0 && total > done
                timing = timing + " · about " + local_duration((total - done) * took / done) + " left";
            end
            progLine2.Text = timing;
            drawnow;
            if stopRequested
                error("CarasLabDBApp:transferStopped", "Stopped.");
            end
        end
    end
end

% =============================================================================
% What a file is
% =============================================================================
function files = local_noFiles()
    files = struct("Abs", {}, "Rel", {}, "Name", {}, "Sub", {}, "Bytes", {}, ...
        "Registered", {}, "Ids", {}, "Checksum", {}, "Algo", {}, "RecSize", {}, ...
        "Problem", {}, "Use", {}, "Status", {}, "Done", {}, "Dst", {}, "DstRel", {});
end

function r = local_file(path, rel, folder, bytes, A, hits)
    %LOCAL_FILE One listed file, with the record(s) of it (rows HITS of A).
    [~, nm, ext] = fileparts(path);
    below = extractAfter(path, strlength(local_prefix(folder)));
    sub = string(fileparts(below));
    if ispc
        sub = replace(sub, "\", "/");
    end
    r = struct("Abs", path, "Rel", rel, "Name", nm + ext, "Sub", sub, "Bytes", bytes, ...
        "Registered", ~isempty(hits), "Ids", strings(1, 0), "Checksum", "", "Algo", "", ...
        "RecSize", NaN, "Problem", "", "Use", false, "Status", "", "Done", false, ...
        "Dst", "", "DstRel", "");
    if isnan(bytes)
        % DIR gave the entry no size (CARASLABDBAPP.ENTRYBYTES): nothing to copy or verify.
        r.Problem = "its size cannot be read on disk (it may be a link that leads nowhere), " + ...
            "so it cannot be copied or verified";
    end
    if isempty(hits)
        return
    end
    ids = local_text(A.artifact_id(hits));
    r.Ids = reshape(ids, 1, []);
    h = hits(1);
    r.Checksum = lower(strtrim(local_text(A.checksum(h))));
    r.Algo = local_text(A.checksum_algo(h));
    r.RecSize = local_num(A.size_bytes(h));
    r.Use = true;
    if strlength(r.Problem) > 0
        % no size on disk: said above
    elseif numel(hits) > 1
        r.Problem = "several CarasLabDB records (" + strjoin(ids, ", ") + ") describe this " + ...
            "file; settle them first (Locate file… / File disposition… on the Files tab)";
    elseif ~ismember(r.Algo, ["sha256", "md5"])
        r.Problem = "its recorded checksum (" + r.Algo + ") cannot be computed here, so a copy " + ...
            "could not be verified";
    elseif ~isnan(r.RecSize) && r.RecSize ~= bytes
        r.Problem = "its size on disk (" + local_bytes(bytes) + ") is not its recorded size (" + ...
            local_bytes(r.RecSize) + "): it is not the recorded file";
    end
    if strlength(r.Problem) > 0
        r.Use = false;
    end
end

function tf = local_takeable(r, includeUnregistered)
    %LOCAL_TAKEABLE Whether file R can be ticked.
    tf = ~r.Done && r.Problem == "" && (r.Registered || includeUnregistered);
end

function s = local_whyNot(r)
    if r.Done
        s = "it was done already; Find lists the files again.";
    elseif strlength(r.Problem) > 0
        s = r.Problem + ".";
    else
        s = "CarasLabDB has no record of it: tick ""Include files not in CarasLabDB"" to take it.";
    end
end

function [dst, rel] = local_destFor(r, destFolder, destMount, keepSub)
    %LOCAL_DESTFOR Where file R goes: the full path, and the path below the destination root.
    parts = string(r.Name);
    if keepSub && strlength(r.Sub) > 0
        parts = [reshape(split(r.Sub, "/"), 1, []), parts];
    end
    dst = string(fullfile(destFolder, parts{:}));
    rel = local_relative(dst, destMount);
end

function why = local_destinationProblem(db, r, dst, rel, destRid, srcRid, takenKeys)
    %LOCAL_DESTINATIONPROBLEM Why file R cannot go to DST ("" when it can).
    why = "";
    if local_samePath(r.Abs, dst) && destRid == srcRid
        why = "it is there already";
        return
    end
    if ~isfile(r.Abs)
        why = "it is no longer at " + r.Abs + "; Find lists the files again";
        return
    end
    d = dir(char(r.Abs));
    if ~isscalar(d) || double(d.bytes) ~= r.Bytes
        why = "it changed since it was listed (its size is not what it was); Find lists the files again";
        return
    end
    if isfile(dst) || isfolder(dst)
        why = "something is already at " + dst + " (nothing is ever overwritten)";
        return
    end
    if ismember(local_key(string(destRid) + ":" + rel), takenKeys)
        why = "another ticked file goes to the same place (" + rel + ")";
        return
    end
    T = db.getArtifacts(StorageRootId=destRid, RelativePath=rel, ActiveOnly=true);
    if height(T) > 0
        present = db.getArtifacts(StorageRootId=destRid, RelativePath=rel, ActiveOnly=true, ...
            PresentOnly=true);
        state = "recorded as moved, replaced or deleted";
        if height(present) > 0
            state = "recorded as being there, although nothing is on disk";
        end
        why = "CarasLabDB has a record of a file at the destination (file record " + ...
            local_text(T.artifact_id(1)) + ", " + state + "); settle that record first, " + ...
            "or choose another destination";
    end
end

% =============================================================================
% The records
% =============================================================================
function res = local_registerCopy(db, r, rid, rel, info, note)
    %LOCAL_REGISTERCOPY A copy of a recorded file: CarasLabDB.recordArtifactCopy, one transaction.
    %   The copy's row (every column of the source's as stored), the check
    %   just made of it, and the record that it is a copy of the source.
    quiet = local_quietNotCarried(); %#ok<NASGU>
    out = db.recordArtifactCopy(r.Ids(1), StorageRootId=rid, RelativePath=rel, ...
        ObservedChecksum=info.Hash, VerifiedAt=info.HashedAt, Note=note);
    res = local_result(out.CopyArtifactId, out);
end

function res = local_recordMove(db, r, rid, rel, info, note)
    %LOCAL_RECORDMOVE A move of a recorded file: CarasLabDB.recordArtifactMove, one transaction.
    quiet = local_quietNotCarried(); %#ok<NASGU>
    out = db.recordArtifactMove(r.Ids(1), StorageRootId=rid, RelativePath=rel, ...
        OccurredAt=info.TransferredAt, ObservedChecksum=info.Hash, VerifiedAt=info.HashedAt, ...
        Note=note);
    res = local_result(out.SuccessorArtifactId, out);
end

function res = local_result(id, out)
    %LOCAL_RESULT What the Status says about a recorded copy or move: its record and what was carried.
    res = struct("Id", id, "Warning", "", "Carried", "");
    nTags = numel(out.TagsCarried);
    res.Carried = string(nTags) + " tag(s) and " + string(out.VariablesCarried) + ...
        " variable value(s) carried";
    if ~isempty(out.NotCarried)
        res.Warning = "not carried to the new record: " + strjoin(reshape(out.NotCarried, 1, []), "; ");
    end
end

function restore = local_quietNotCarried()
    %LOCAL_QUIETNOTCARRIED Keep CarasLabDB:notCarried out of the Command Window while recording.
    %   The window shows the same in the file's Status and the summary.
    state = warning("off", "CarasLabDB:notCarried");
    restore = onCleanup(@() warning(state));
end

function res = local_notRecordedAfterAll(db, r, srcRid, info)
    %LOCAL_NOTRECORDEDAFTERALL Refuse to move a file "not in CarasLabDB" that CarasLabDB records after all.
    %   The search matched records to files by their path, exactly (on
    %   Windows ignoring case); a record of these bytes at this place whose
    %   path is spelled otherwise, or one added since, would be left pointing
    %   at nothing. Moving the file back is TRANSFERFILE's undo.
    T = db.getArtifacts(StorageRootId=srcRid, RelativePath=r.Rel, ActiveOnly=true, ...
        PresentOnly=true);
    if height(T) > 0
        error("CarasLabDBApp:recordedAfterAll", ...
            "CarasLabDB records a file at %s (file record %s); Find again and move it " + ...
            "as a recorded file.", r.Rel, local_text(T.artifact_id(1)));
    end
    T = db.getArtifacts(StorageRootId=srcRid, Checksum=info.Hash, ActiveOnly=true, ...
        PresentOnly=true);
    if height(T) > 0
        rels = local_text(T.relative_path);
        hit = find(strcmpi(rels, r.Rel), 1);
        if ~isempty(hit)
            error("CarasLabDBApp:recordedAfterAll", ...
                "CarasLabDB records this file at %s (file record %s); Find again and move it " + ...
                "as a recorded file.", rels(hit), local_text(T.artifact_id(hit)));
        end
    end
    res = struct("Id", "", "Warning", "");
end

% =============================================================================
% Texts
% =============================================================================
function q = local_question(rows, mode, skipped, fromPlace, toPlace, keepSub, destRoot)
    %LOCAL_QUESTION The confirmation: what goes where, what is recorded, what is skipped.
    n = numel(rows);
    bytes = sum([rows.Bytes]);
    nRec = nnz([rows.Registered]);
    if mode == "move"
        verb = "Move";
        past = "moved";
    else
        verb = "Copy";
        past = "copied";
    end
    q = verb + " " + string(n) + " file(s), " + local_bytes(bytes) + "?" + newline + newline + ...
        "From:  " + fromPlace + newline + "To:      " + toPlace;
    if keepSub
        q = q + "  (keeping their subfolders)";
    end
    q = q + newline + newline;
    if nRec > 0
        if mode == "move"
            q = q + "• " + string(nRec) + " recorded in CarasLabDB: each is checked against its " + ...
                "recorded checksum, and its record is updated to the new place in one step: a " + ...
                "record at the new place, the check just made of it, and a 'moved' entry in the " + ...
                "file's history. The old record and its path are kept." + newline;
        else
            q = q + "• " + string(nRec) + " recorded in CarasLabDB: each copy is checked against " + ...
                "the recorded checksum and registered, in one step, as a new record of the same " + ...
                "file at " + destRoot + " (same event, checksum, size, role, format, animal, " + ...
                "session and attributes), with the check just made of it and the record that " + ...
                "it is a copy of the original. The original and its record stay as they are." + newline;
        end
        q = q + "   Each record's tags and variables are carried to the new record; nothing " + ...
            "already recorded there is overwritten." + newline;
    end
    if n - nRec > 0
        q = q + "• " + string(n - nRec) + " not in CarasLabDB: " + past + ...
            " and verified by their checksum; no record is written." + newline;
    end
    if ~isempty(skipped)
        q = q + "• " + string(numel(skipped)) + " skipped:" + newline + local_list(skipped, 5) + newline;
    end
    q = q + newline + "Nothing is overwritten and nothing is deleted. ";
    if mode == "move"
        q = q + "Within one volume a file is renamed, which changes no byte, and then read " + ...
            "to check it; to another volume it is copied, and the original is removed only " + ...
            "after its copy has been verified and recorded. ";
    end
    q = q + "If a record cannot be written, that file's transfer is undone.";
end

function s = local_doneText(r, mode, out)
    %LOCAL_DONETEXT The Status of a file that was transferred.
    if mode == "move"
        s = "Moved";
        if out.Method == "rename"
            s = s + " (renamed)";
        elseif out.SourceRemoved
            s = s + " (copied, verified, original removed)";
        else
            s = s + " (copied and verified; the original is still there)";
        end
    else
        s = "Copied and verified";
    end
    if r.Registered && mode == "copy"
        rec = out.Recorded;
        s = s + "; recorded as file record " + rec.Id + ", a copy of " + r.Ids(1) + ...
            " (" + rec.Carried + ")";
    elseif r.Registered
        rec = out.Recorded;
        s = s + "; recorded as file record " + rec.Id + " (" + rec.Carried + ")";
    else
        s = s + "; not in CarasLabDB, so nothing recorded";
    end
    w = local_warning(out);
    if strlength(w) > 0
        s = s + ". Note: " + w;
    else
        s = s + ".";
    end
end

function w = local_warning(out)
    %LOCAL_WARNING What a person should know about a transfer that was done ("" if nothing).
    w = string(out.Warning);
    if isstruct(out.Recorded) && isfield(out.Recorded, "Warning") && strlength(out.Recorded.Warning) > 0
        if strlength(w) > 0
            w = w + " ";
        end
        w = w + out.Recorded.Warning;
    end
end

function s = local_failText(err)
    %LOCAL_FAILTEXT The Status of a file that was not transferred.
    msg = strtrim(string(err.message));
    switch string(err.identifier)
        case "CarasLabDBApp:transferStranded"
            s = "ATTENTION: " + msg;
        case "CarasLabDBApp:notRecorded"
            s = msg;
        otherwise
            s = "Not done (nothing changed): " + msg;
    end
end

function s = local_summary(verb, nOk, nPlanned, nRecorded, failed, warned, skipped, stopped, took)
    %LOCAL_SUMMARY The alert after a transfer.
    past = lower(verb) + "d";
    if verb == "Copy"
        past = "copied";
    end
    s = string(nOk) + " of " + string(nPlanned) + " file(s) " + past + " in " + ...
        local_duration(took) + "; " + string(nRecorded) + " recorded in CarasLabDB.";
    if stopped
        s = s + " Stopped: the file being worked on was undone, the rest were not started.";
    end
    if ~isempty(failed)
        s = s + newline + newline + string(numel(failed)) + " not done:" + newline + local_list(failed, 6);
    end
    if ~isempty(warned)
        s = s + newline + newline + "To note:" + newline + local_list(warned, 6);
    end
    if ~isempty(skipped)
        s = s + newline + newline + string(numel(skipped)) + " skipped before starting:" + ...
            newline + local_list(skipped, 4);
    end
    s = s + newline + newline + "Nothing was overwritten or deleted. The list says what " + ...
        "happened to each file.";
end

function s = local_list(items, nMax)
    items = reshape(string(items), [], 1);
    s = strjoin("  • " + items(1:min(end, nMax)), newline);
    if numel(items) > nMax
        s = s + newline + "  … and " + string(numel(items) - nMax) + " more (see the list)";
    end
end

function T = local_table(files, goes, rootIds, rootNames, srcRid, includeUnreg)
    %LOCAL_TABLE FILES as the display table.
    n = numel(files);
    use = false(n, 1);
    name = strings(n, 1);
    folder = strings(n, 1);
    sz = strings(n, 1);
    rec = strings(n, 1);
    status = strings(n, 1);
    for k = 1:n
        r = files(k);
        use(k) = r.Use;
        name(k) = r.Name;
        parts = split(r.Rel, "/");
        folder(k) = local_place(srcRid, strjoin(parts(1:end-1), "/"), rootIds, rootNames);
        if ~isnan(r.Bytes)
            sz(k) = local_bytes(r.Bytes);
        end
        if r.Registered
            rec(k) = "recorded";
            if numel(r.Ids) > 1
                rec(k) = string(numel(r.Ids)) + " records";
            end
        else
            rec(k) = "not recorded";
        end
        status(k) = r.Status;
        if strlength(status(k)) == 0 && ~local_takeable(r, includeUnreg)
            status(k) = "Cannot be taken: " + local_whyNot(r);
        end
    end
    T = table(use, name, folder, sz, rec, goes, status, 'VariableNames', ...
        {'Use', 'File', 'In folder', 'Size', 'CarasLabDB', 'Goes to', 'Status'});
end

% =============================================================================
% Files and folders
% =============================================================================
function [paths, sizes, counts] = local_listFiles(folder, nameOk, recursive, tick)
    %LOCAL_LISTFILES The files in FOLDER (and below it, RECURSIVE) whose name NAMEOK accepts.
    %   One folder at a time, so that TICK(counts) can report progress (and
    %   stop the listing by throwing). The storage-root marker and the
    %   unfinished copies of TRANSFERFILE are never listed.
    counts = struct("Folders", 0, "Files", 0, "Matched", 0, "TooDeep", 0, ...
        "Unreadable", 0, "Current", string(folder));
    stack = {char(folder)};
    depths = 0;
    keptPaths = {};
    keptSizes = {};
    last = tic;
    while ~isempty(stack)
        here = stack{end};
        depth = depths(end);
        stack(end) = [];
        depths(end) = [];
        d = dir(here);
        counts.Folders = counts.Folders + 1;
        counts.Current = string(here);
        if isempty(d)
            counts.Unreadable = counts.Unreadable + 1;   % a readable folder lists . and ..
        else
            names = string({d.name});
            isDir = [d.isdir];
            if recursive
                sub = names(isDir & names ~= "." & names ~= "..");
                if depth < 64
                    for k = numel(sub):-1:1
                        stack{end+1} = fullfile(here, char(sub(k))); %#ok<AGROW>
                        depths(end+1) = depth + 1; %#ok<AGROW>
                    end
                else
                    counts.TooDeep = counts.TooDeep + numel(sub);
                end
            end
            isFile = ~isDir & names ~= ".caraslabdb-root.json" & ...
                cellfun(@isempty, regexp(cellstr(names), '\.caraslabdb-partial-[0-9a-f]{8}$', 'once'));
            fileNames = names(isFile);
            counts.Files = counts.Files + numel(fileNames);
            if ~isempty(fileNames)
                keep = reshape(logical(nameOk(fileNames)), 1, []);
                if any(keep)
                    % One size per entry: [d.bytes] would drop an entry that
                    % has none and pair every later size with another name.
                    bytes = CarasLabDBApp.entryBytes(d(isFile));
                    keptPaths{end+1} = reshape(string(fullfile(here, cellstr(fileNames(keep)))), [], 1); %#ok<AGROW>
                    keptSizes{end+1} = reshape(double(bytes(keep)), [], 1); %#ok<AGROW>
                    counts.Matched = counts.Matched + nnz(keep);
                end
            end
        end
        if toc(last) >= 0.2
            tick(counts);
            last = tic;
        end
    end
    tick(counts);
    paths = strings(0, 1);
    sizes = zeros(0, 1);
    if ~isempty(keptPaths)
        paths = vertcat(keptPaths{:});
        sizes = vertcat(keptSizes{:});
    end
end

function tf = local_nameMatches(names, re, caseOpt)
    hits = regexp(cellstr(names), char(re), 'once', caseOpt{:});
    tf = ~cellfun(@isempty, hits);
end

function [allOf, noneOf] = local_tagTokens(text)
    %LOCAL_TAGTOKENS The browse tabs' Tags grammar: tokens must all hold, -tok must not.
    allOf = strings(1, 0);
    noneOf = strings(1, 0);
    if ismissing(text)
        return
    end
    toks = string(regexp(char(text), '\S+', 'match'));
    for i = 1:numel(toks)
        t = toks(i);
        if startsWith(t, "-")
            t = extractAfter(t, 1);
            if strlength(t) > 0
                noneOf(end+1) = t; %#ok<AGROW>
            end
        else
            allOf(end+1) = t; %#ok<AGROW>
        end
    end
end

function why = local_folderNameProblem(name)
    %LOCAL_FOLDERNAMEPROBLEM Why NAME cannot be a new folder's name ("" when it can).
    %   "a/b" makes b inside a. The rules are Windows' (the lab's computers),
    %   which also keep the name valid on the NAS.
    why = "";
    if strlength(name) == 0
        why = "Type the name of the new folder first.";
        return
    end
    parts = split(replace(name, "\", "/"), "/");
    for p = reshape(parts, 1, [])
        if strlength(p) == 0 || p == "." || p == ".."
            why = """" + name + """ is not a folder name.";
        elseif ~isempty(regexp(char(p), '[<>:"|?*\x00-\x1F]', 'once'))
            why = "A folder name cannot hold < > : "" | ? * or control characters.";
        elseif endsWith(p, [".", " "]) || startsWith(p, " ")
            why = "A folder name cannot start with a space or end with a space or a dot.";
        elseif ~isempty(regexp(char(p), '^(?i)(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$', 'once'))
            why = """" + p + """ is a name Windows reserves.";
        end
        if strlength(why) > 0
            return
        end
    end
end

function local_ensureFolder(folder)
    if ~isfolder(folder)
        [made, msg] = mkdir(char(folder));
        if ~made
            error("CarasLabDBApp:folderMissing", "The folder %s could not be made: %s", folder, msg);
        end
    end
end

function c = local_estimate(r, mode, destFolder)
    %LOCAL_ESTIMATE The bytes TRANSFERFILE will process for R (for the time left; it reports the real cost).
    c = 2 * r.Bytes;
    if mode == "move"
        try
            none = javaArray("java.lang.String", 0);
            a = java.nio.file.Files.getFileStore(java.nio.file.Paths.get(char(r.Abs), none));
            b = java.nio.file.Files.getFileStore(java.nio.file.Paths.get(char(destFolder), none));
            if a.equals(b)
                c = r.Bytes;
            end
        catch
        end
    end
end

function p = local_mappedPath(rootName)
    %LOCAL_MAPPEDPATH Where this computer's client settings say ROOTNAME is ("" if not mapped).
    p = "";
    try
        s = labclient.Settings.load();
        p = string(labclient.Roots.resolve(rootName(1), "", s));
    catch
        p = "";
    end
end

function p = local_folder(name)
    %LOCAL_FOLDER The absolute path of an existing folder (on Windows as spelled on disk), or missing.
    p = string(missing);
    name = strtrim(string(name));
    if isempty(name) || ismissing(name) || strlength(name) == 0
        return
    end
    [ok, a] = fileattrib(char(name));
    if ~ok || ~isstruct(a) || ~isscalar(a) || ~a.directory
        return
    end
    p = string(a.Name);
    if ispc && usejava('jvm')
        try
            javaFile = java.io.File(char(p));
            p = string(char(javaFile.getCanonicalPath()));
        catch
        end
    end
end

function p = local_absolute(name)
    %LOCAL_ABSOLUTE A folder that does not exist yet, as an absolute, normalized path.
    p = string(name);
    if usejava('jvm')
        try
            p = string(char(java.io.File(char(p)).getCanonicalPath()));
        catch
        end
    end
end

function tf = local_isBelow(folder, mount)
    %LOCAL_ISBELOW Whether FOLDER is MOUNT or a folder inside it.
    tf = local_samePath(folder, mount) || ...
        startsWith(local_prefix(folder), local_prefix(mount), "IgnoreCase", ispc);
end

function tf = local_samePath(a, b)
    if ispc
        tf = strcmpi(string(a), string(b));
    else
        tf = string(a) == string(b);
    end
end

function k = local_key(rel)
    %LOCAL_KEY A path as compared: on Windows letter case does not tell files apart.
    k = string(rel);
    if ispc
        k = lower(k);
    end
end

function p = local_prefix(folder)
    p = string(folder);
    if ~endsWith(p, filesep)
        p = p + filesep;
    end
end

function rel = local_relative(path, mount)
    %LOCAL_RELATIVE PATH below the folder MOUNT, with '/' separators.
    rel = extractAfter(string(path), strlength(local_prefix(mount)));
    if ispc
        rel = replace(rel, "\", "/");
    end
end

function rel = local_relOrEmpty(folder, mount)
    if local_samePath(folder, mount)
        rel = "";
    else
        rel = local_relative(folder, mount);
    end
end

function s = local_place(rootId, rel, rootIds, rootNames)
    %LOCAL_PLACE A place as "root:relative/path" ("root:" for the root itself).
    name = rootNames(rootIds == rootId);
    if isempty(name)
        name = "root " + string(rootId);
    else
        name = name(1);
    end
    s = name + ":" + rel;
end

% =============================================================================
% Small helpers
% =============================================================================
function dd = local_rootDropdown(parent, rootIds, rootNames, tag, tip, fcn)
    if isempty(rootIds)
        dd = uidropdown(parent, "Items", {'(no storage roots)'}, "Enable", "off", "Tag", tag);
    else
        dd = uidropdown(parent, "Items", cellstr(rootNames + " (" + string(rootIds) + ")"), ...
            "ItemsData", num2cell(rootIds), "Value", rootIds(1), "Tag", tag, ...
            "Tooltip", tip, "ValueChangedFcn", fcn);
    end
end

function local_at(component, row, col)
    component.Layout.Row = row;
    component.Layout.Column = col;
end

function s = local_duration(seconds)
    %LOCAL_DURATION A time span as "12 s", "3 min 05 s" or "1 h 02 min".
    seconds = max(0, round(seconds));
    if seconds < 60
        s = string(seconds) + " s";
    elseif seconds < 3600
        s = string(floor(seconds / 60)) + " min " + string(sprintf("%02d", mod(seconds, 60))) + " s";
    else
        s = string(floor(seconds / 3600)) + " h " + ...
            string(sprintf("%02d", floor(mod(seconds, 3600) / 60))) + " min";
    end
end

function s = local_bytes(n)
    %LOCAL_BYTES A number of bytes for people: "512 B", "3.4 MiB", "12.1 GiB".
    units = ["B", "KiB", "MiB", "GiB", "TiB"];
    k = 1;
    while n >= 1024 && k < numel(units)
        n = n / 1024;
        k = k + 1;
    end
    if k == 1
        s = string(sprintf("%d", round(n))) + " B";
    else
        s = string(sprintf("%.1f", n)) + " " + units(k);
    end
end

function s = local_text(col)
    %LOCAL_TEXT A fetched text value or column as a string column ("" for NULL).
    if iscell(col)
        s = strings(numel(col), 1);
        for i = 1:numel(col)
            v = col{i};
            if (isstring(v) && isscalar(v)) || ischar(v)
                s(i) = string(v);
            end
        end
    else
        s = reshape(string(col), [], 1);
    end
    s(ismissing(s)) = "";
end

function v = local_num(x)
    %LOCAL_NUM A fetched number as a double, NaN for NULL.
    if iscell(x)
        x = x{1};
    end
    if isempty(x) || (isstring(x) && ismissing(x))
        v = NaN;
    elseif isstring(x) || ischar(x)
        v = str2double(x);
    else
        v = double(x);
    end
    if ~isscalar(v)
        v = NaN;
    end
end

function pos = local_geometry(stored, w, h)
    %LOCAL_GEOMETRY The remembered window position if it is on a screen, else centered.
    su = get(groot, "ScreenSize");
    pos = [su(3)/2 - w/2, su(4)/2 - h/2, w, h];
    if isnumeric(stored) && numel(stored) == 4 && all(isfinite(stored))
        p = reshape(double(stored), 1, 4);
        if p(3) >= 600 && p(4) >= 500 && p(1) < su(3) - 100 && p(2) < su(4) - 100 ...
                && p(1) + p(3) > 100 && p(2) + p(4) > 100
            pos = p;
        end
    end
end

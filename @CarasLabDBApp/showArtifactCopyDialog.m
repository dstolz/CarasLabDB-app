function nMarked = showArtifactCopyDialog(obj, artifactId)
%SHOWARTIFACTCOPYDIALOG Which file a file is a copy of, and mark one as a copy of another.
%
%   n = showArtifactCopyDialog(obj, artifactId)
%
%   Opened by "Copy of…" (Ctrl+Shift+C) on the Artifacts tab, for the
%   selected artifact. The window "Copies of a file" shows:
%     * the file: its place, animal, size and checksum;
%     * what CarasLabDB records about its copies (lab.artifact_copy, through
%       CarasLabDB.getArtifactCopies): what it is a copy of, and the copies
%       made of it;
%     * the other current records of the same bytes (the same checksum by
%       the same algorithm) at other places, each with whether its file is
%       present and whether it is a copy already.
%   Select one of them, choose the direction (this file is a copy of the
%   selected one, or the selected one is a copy of this file), optionally a
%   note, and Mark as copy… (Ctrl+S). A confirmation names both places and
%   says that both files and both records stay as they are: only the copy
%   record is added, and it is permanent. Nothing is written until it is
%   accepted. CarasLabDB.markArtifactCopy writes it; the database refuses
%   one that is not a copy (other bytes, the same place, a file that is
%   already a copy of a file, or a chain of copies back to its start), and
%   its reason is shown. Ctrl+R reads everything again; Esc closes.
%
%   A file is only ever marked here; to copy one, with its record, use Copy
%   or move files (Ctrl+M), which records the copy itself.
%
%   Returns the number of copy records written.
%
%   See also CARASLABDB/MARKARTIFACTCOPY, CARASLABDB/GETARTIFACTCOPIES,
%   CARASLABDB/RECORDARTIFACTCOPY, CARASLABDBAPP/SHOWFILETRANSFERDIALOG.

    arguments
        obj (1,1) CarasLabDBApp
        artifactId (1,1) string
    end

    db = obj.Db;
    nMarked = 0;
    roots = db.getStorageRoots();
    rootIds = reshape(double(roots.root_id), [], 1);
    rootNames = local_text(roots.name);
    me = struct();
    others = struct("Id", {}, "Place", {}, "State", {}, "Created", {}, "Copy", {});

    A = db.getArtifacts(ArtifactId=artifactId, ActiveOnly=true);
    if height(A) == 0
        error("CarasLabDBApp:notCurrent", ...
            "File record %s is not a current record (corrected or withdrawn): select its current row.", ...
            artifactId);
    end

    f = uifigure("Name", "Copies of a file", "Position", local_center(1000, 600), ...
        "WindowStyle", "modal", "KeyPressFcn", @(~,e) onKey(e));
    look = CarasLabDBApp.themeColors(f);        % the window's theme: light or dark
    GREY = look.Hint;
    g = uigridlayout(f, [8 1]);
    g.RowHeight = {22, 60, 20, '1x', 26, 26, 26, 30};
    g.ColumnWidth = {'1x'};
    g.Padding = [12 12 12 12];
    g.RowSpacing = 6;
    headLbl = uilabel(g, "FontWeight", "bold", "FontSize", 14, "Text", "");
    aboutLbl = uilabel(g, "Tag", "about", "WordWrap", "on", "VerticalAlignment", "top", "Text", "");
    uilabel(g, "FontColor", GREY, "Text", ...
        "Other current records of the same bytes (same checksum) at other places:");
    tbl = uitable(g, "Tag", "others", "RowName", {}, "ColumnSortable", false, ...
        "SelectionType", "row", "Multiselect", "off");
    dirRow = uigridlayout(g, [1 2]);
    dirRow.ColumnWidth = {150, '1x'};
    dirRow.Padding = [0 0 0 0];
    uilabel(dirRow, "Text", "Which is the copy");
    dirDd = uidropdown(dirRow, "Tag", "direction", ...
        "Items", {'This file is a copy of the selected record', ...
                  'The selected record is a copy of this file'}, ...
        "ItemsData", {'this', 'selected'}, "Value", 'this');
    noteRow = uigridlayout(g, [1 2]);
    noteRow.ColumnWidth = {150, '1x'};
    noteRow.Padding = [0 0 0 0];
    uilabel(noteRow, "Text", "Note (optional)");
    noteEf = uieditfield(noteRow, "text", "Tag", "note", ...
        "Placeholder", "kept with the copy record, e.g. backup before the clean-up");
    statusLbl = uilabel(g, "Tag", "status", "FontColor", GREY, "Text", "");
    foot = uigridlayout(g, [1 6]);
    foot.ColumnWidth = {'1x', 92, 98, 74, 90, 150};
    foot.Padding = [0 0 0 0];
    uilabel(foot, "FontColor", GREY, "Text", ...
        "Marking adds one permanent record; no file and no other record changes.");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Refresh", "Tooltip", "Read everything again (Ctrl+R)", ...
        "ButtonPushedFcn", @(~,~) reload()), "refresh");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Shortcuts", "Tooltip", "Keyboard shortcuts (Ctrl+?)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.showShortcutHelp(f, "copies")), "keyboard");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Help", ...
        "Tooltip", "More about this window, in the web browser (F1)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.openHelp("app.files.copies", f)), "help");
    uibutton(foot, "Text", "Close", "Tooltip", "Close (Esc)", "ButtonPushedFcn", @(~,~) uiresume(f));
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Mark as copy…", "Tag", "mark", "FontWeight", "bold", ...
        "Tooltip", "Record the copy between this file and the selected record (Ctrl+S); asks first", ...
        "ButtonPushedFcn", @(~,~) onMark()), "copies");

    try
        reload();
    catch loadErr
        delete(f);
        rethrow(loadErr);
    end
    uiwait(f);
    if isvalid(f), delete(f); end
    if nMarked > 0
        obj.pStatus("Recorded " + string(nMarked) + " copy record(s)");
    end
    return

    % ---- nested callbacks -----------------------------------------------------
    function onKey(e)
        mods = string(e.Modifier);
        ctrl = any(mods == "control") || any(mods == "command");
        key = string(e.Key);
        if ctrl && (ismember(key, ["slash", "questionmark", "help"]) || string(e.Character) == "?")
            CarasLabDBApp.showShortcutHelp(f, "copies");
        elseif key == "f1"
            CarasLabDBApp.openHelp("app.files.copies", f);
        elseif key == "escape"
            uiresume(f);
        elseif key == "s" && ctrl
            onMark();
        elseif key == "r" && ctrl
            reload();
        end
    end

    function reload()
        %RELOAD Read the file, its copy records and the other records of its bytes.
        A = db.getArtifacts(ArtifactId=artifactId, ActiveOnly=true);
        me.Id = artifactId;
        me.RootId = double(A.storage_root_id(1));
        me.Rel = local_text(A.relative_path(1));
        me.Place = local_place(me.RootId, me.Rel, rootIds, rootNames);
        me.Checksum = local_text(A.checksum(1));
        me.Algo = local_text(A.checksum_algo(1));
        me.Subject = local_text(A.subject_id(1));
        me.Size = local_num(A.size_bytes(1));
        parts = split(me.Rel, "/");
        headLbl.Text = "Copies of " + parts(end);

        lines = "Place: " + me.Place + "   ·   Animal: " + local_or(me.Subject, "(not recorded)");
        if ~isnan(me.Size)
            lines = lines + "   ·   Size: " + local_bytes(me.Size);
        end
        lines(end+1) = "Checksum (" + me.Algo + "): " + me.Checksum;
        mine = db.getArtifactCopies(ArtifactId=artifactId);
        made = db.getArtifactCopies(SourceArtifactId=artifactId);
        if height(mine) > 0
            lines(end+1) = "It is a copy of " + local_placeOf(db, local_text(mine.source_artifact_id(1)), ...
                rootIds, rootNames) + local_recorded(mine, 1) + ".";
        else
            lines(end+1) = "CarasLabDB records it as a copy of nothing.";
        end
        if height(made) > 0
            places = strings(1, height(made));
            for k = 1:height(made)
                places(k) = local_placeOf(db, local_text(made.artifact_id(k)), rootIds, rootNames);
            end
            lines(end) = lines(end) + " Copies made of it: " + strjoin(places, ", ") + ".";
        end
        aboutLbl.Text = strjoin(lines, newline);

        % The other current records of the same bytes, at other places.
        others = struct("Id", {}, "Place", {}, "State", {}, "Created", {}, "Copy", {});
        S = db.getArtifacts(Checksum=me.Checksum, ActiveOnly=true);
        P = db.getArtifacts(Checksum=me.Checksum, ActiveOnly=true, PresentOnly=true);
        presentIds = strings(0, 1);
        if height(P) > 0
            presentIds = local_text(P.artifact_id);
        end
        for k = 1:height(S)
            id = local_text(S.artifact_id(k));
            rid = double(S.storage_root_id(k));
            rel = local_text(S.relative_path(k));
            if id == artifactId || local_text(S.checksum_algo(k)) ~= me.Algo ...
                    || (rid == me.RootId && rel == me.Rel)
                continue
            end
            o.Id = id;
            o.Place = local_place(rid, rel, rootIds, rootNames);
            if ismember(id, presentIds)
                o.State = "present";
            else
                o.State = "recorded as moved, replaced or deleted";
            end
            o.Created = local_when(local_time(S.created_at(k)));
            C = db.getArtifactCopies(ArtifactId=id);
            if height(C) > 0
                o.Copy = "a copy of " + local_placeOf(db, local_text(C.source_artifact_id(1)), ...
                    rootIds, rootNames);
            else
                o.Copy = "";
            end
            others(end+1) = o; %#ok<AGROW>
        end
        n = numel(others);
        T = table(strings(n, 1), strings(n, 1), strings(n, 1), strings(n, 1), strings(n, 1), ...
            'VariableNames', {'Place', 'File', 'Registered', 'Copy record', 'File record'});
        for k = 1:n
            T.Place(k) = others(k).Place;
            T.File(k) = others(k).State;
            T.Registered(k) = others(k).Created;
            T.("Copy record")(k) = others(k).Copy;
            T.("File record")(k) = others(k).Id;
        end
        tbl.Data = T;
        tbl.Selection = [];
        if n == 0
            statusLbl.Text = "No other current record has these bytes: there is nothing to mark " + ...
                "it a copy of. (Copy or move files, Ctrl+M, records a copy it makes.)";
        else
            statusLbl.Text = "Select a record, choose which is the copy, then Mark as copy… (Ctrl+S).";
        end
    end

    function onMark()
        %ONMARK Mark as copy… (Ctrl+S): confirm, write one copy record, sum up.
        sel = tbl.Selection;
        if isempty(sel) || ~isnumeric(sel) || sel(1) > numel(others)
            uialert(f, "Select one of the other records of these bytes first.", "Mark as copy");
            return
        end
        o = others(sel(1));
        if string(dirDd.Value) == "this"
            copyId = artifactId;
            copyPlace = me.Place;
            sourceId = o.Id;
            sourcePlace = o.Place;
        else
            copyId = o.Id;
            copyPlace = o.Place;
            sourceId = artifactId;
            sourcePlace = me.Place;
        end
        note = strtrim(string(noteEf.Value));
        noteLine = "";
        if strlength(note) > 0
            noteLine = "Note: " + note + newline + newline;
        else
            note = string(missing);
        end
        question = "Record that one file is a copy of the other?" + newline + newline + ...
            "Copy:      " + copyPlace + newline + ...
            "Copied from: " + sourcePlace + newline + newline + ...
            "Both have the same contents (" + me.Algo + " checksum " + me.Checksum + ")." + ...
            newline + newline + noteLine + ...
            "Both files and both records stay exactly as they are: only a record that the " + ...
            "first is a copy of the second is added. It is permanent." + newline + newline + ...
            "Technical details: lab.artifact_copy, file record " + copyId + " copied from " + ...
            "file record " + sourceId + ".";
        answer = uiconfirm(f, question, "Mark as copy", "Options", {'Mark as copy', 'Cancel'}, ...
            "DefaultOption", 2, "CancelOption", 2);
        if string(answer) ~= "Mark as copy"
            return
        end
        try
            id = db.markArtifactCopy(copyId, SourceArtifactId=sourceId, Note=note);
        catch markErr
            uialert(f, "Nothing was recorded: " + string(markErr.message), "Not recorded");
            return
        end
        nMarked = nMarked + 1;
        noteEf.Value = '';
        reload();
        statusLbl.Text = "Recorded: " + copyPlace + " is a copy of " + sourcePlace + ".";
        uialert(f, "Copy recorded." + newline + newline + ...
            "Copy: " + copyPlace + newline + "Copied from: " + sourcePlace + newline + newline + ...
            "No file and no other record was changed." + newline + ...
            "Technical details: copy record " + string(id) + ".", ...
            "Copy recorded", "Icon", "success");
    end
end

% =============================================================================
function s = local_placeOf(db, id, rootIds, rootNames)
    %LOCAL_PLACEOF The place of artifact ID as "root:path" (its id when it cannot be read).
    s = "file record " + id;
    try
        A = db.getArtifacts(ArtifactId=id, ActiveOnly=false);
        if height(A) > 0
            s = local_place(double(A.storage_root_id(1)), local_text(A.relative_path(1)), ...
                rootIds, rootNames);
        end
    catch
    end
end

function s = local_recorded(T, k)
    %LOCAL_RECORDED ", recorded <when> (<login>)" for row K of a copy-record table.
    s = "";
    try
        s = ", recorded " + local_when(local_time(T.recorded_at(k)));
        login = local_text(T.recorded_login(k));
        if strlength(login) > 0
            s = s + " (" + login + ")";
        end
    catch
    end
end

function s = local_place(rootId, rel, rootIds, rootNames)
    name = rootNames(rootIds == rootId);
    if isempty(name)
        name = "root " + string(rootId);
    else
        name = name(1);
    end
    s = name + ":" + rel;
end

function s = local_or(s, fallback)
    if strlength(s) == 0
        s = fallback;
    end
end

function s = local_bytes(n)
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

function s = local_when(t)
    if isnat(t)
        s = "";
        return
    end
    t.TimeZone = "local";
    s = string(t, "yyyy-MM-dd HH:mm");
end

function t = local_time(col)
    %LOCAL_TIME A fetched timestamp as a local datetime (the session zone is local).
    if isdatetime(col)
        t = col(1);
    else
        s = local_text(col);
        t = NaT("TimeZone", "local");
        if ~isempty(s) && strlength(s(1)) > 0
            try
                t = datetime(s(1));
            catch
            end
        end
    end
    if isempty(t.TimeZone)
        t.TimeZone = "local";
    end
end

function s = local_text(col)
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
    if iscell(x)
        x = x{1};
    end
    if isempty(x) || (isstring(x) && ismissing(x))
        v = NaN;
    else
        v = double(x);
    end
    if ~isscalar(v)
        v = NaN;
    end
end

function pos = local_center(w, h)
    su = get(groot, "ScreenSize");
    pos = [su(3)/2 - w/2, su(4)/2 - h/2, w, h];
end

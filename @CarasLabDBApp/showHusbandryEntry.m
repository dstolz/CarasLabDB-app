function showHusbandryEntry(obj)
%SHOWHUSBANDRYENTRY Enter the day's weights, water and health checks for all animals (Ctrl+H).
%
%   showHusbandryEntry(obj)
%
%   One table for the daily round instead of one form per animal. Each row is
%   an active subject -- one that has no endpoint event (lab.subject_current's
%   is_endpointed) -- with, for reference, its latest recorded weight, when
%   that was, and its baseline weight if it has one. The four right-hand
%   columns are typed into:
%
%       Weight (g)   Water (ml)   Health status   Notes
%
%   A row left blank is not written. Save (Ctrl+S)
%     1. reads every cell: a weight must be a number greater than 0 and a
%        volume a number that is not negative, in plain decimal notation
%        (71.9, never 71,9: CarasLabDBApp.parseNumber). Any unreadable cell
%        stops the save and is named in an alert;
%     2. shows a summary of exactly what will be written -- the date and
%        time, the measure, and one line per animal -- with any husbandry
%        weight an animal already has that day (for information), and asks;
%     3. calls CarasLabDB.addHusbandryBatch once, which inserts all the
%        husbandry events in one transaction: either every row is recorded
%        or none is.
%   Saving is safe to repeat. Each row of the grid has one event id, minted
%   when the window opens, and every save sends the whole grid with those ids
%   (EventIds=, blank rows too), so a sheet whose answer was lost is stored
%   once however often Save is pressed. After an error the person is told
%   that, with what the database holds of the sheet
%   (CarasLabDBApp.batchOutcome). When the database holds the sheet and the
%   screen differs from it (CarasLabDB:idConflict) nothing is written, and
%   the two are shown against each other (CarasLabDBApp.batchConflict): a
%   stored reading is corrected in the event editor, and only readings that
%   are not stored may be saved from here, once the person says so.
%
%   Nothing is written by typing in a cell, by Enter, or when a cell or box
%   loses focus.
%
%   Date and time. The date is picked in a date picker and the time typed as
%   HH:mm; together they are the occurred_at of every event of the batch, in
%   this workstation's time zone. They default to now.
%
%   Low weights. An entered weight below 85% of the subject's baseline is
%   orange, and one at 80% or lower is red, as on the forms page's subject
%   card (the server's design_docs/forms.md §2.3); the summary says so again, with the %
%   of baseline. The comparison is exact (CarasLabDBApp.weightBand): the
%   weight as it will be stored against the baseline as it is stored, as
%   decimals, never as doubles. The baseline is the subject's variable
%   'baseline weight' (a number, in g or without units; set it in the
%   variables editor, Ctrl+L); subjects without one are never flagged.
%
%   Cancel (Esc) asks before discarding typed entries.
%
%   See also CARASLABDB/ADDHUSBANDRYBATCH, CARASLABDB/GETSUBJECTCURRENT,
%   CARASLABDBAPP/PARSENUMBER, CARASLABDBAPP/SHOWVARIABLEEDITOR.

    arguments
        obj (1,1) CarasLabDBApp
    end

    db = obj.Db;

    % ---- the animals ----------------------------------------------------
    try
        S = db.getSubjectCurrent();
    catch loadErr
        uialert(obj.Fig, string(loadErr.message), "Daily husbandry");
        return
    end
    [subj, latestG, latestAt] = local_activeSubjects(S);
    if isempty(subj)
        uialert(obj.Fig, "There are no active subjects (every subject has an endpoint event).", ...
            "Daily husbandry");
        return
    end
    baseTxt = local_baselines(db, obj.pQualify("variable_current"), subj);   % "" = none

    % Position of the Weight (g) column in the table (fixed; see local_parse).
    COL_WEIGHT = 5;

    nSubj = numel(subj);
    cells = cell(nSubj, 8);
    cells(:, 1) = cellstr(subj);
    cells(:, 2) = cellstr(local_numCol(latestG));
    cells(:, 3) = cellstr(latestAt);
    cells(:, 4) = cellstr(baseTxt);
    cells(:, 5:8) = {''};

    % State shared with the nested callbacks.
    busy = false;
    savedCount = 0;
    savedText = "";
    sent = false;                   % a save raised an error: it may have stored the sheet
    % One event id per row, whatever is typed in it later.
    rowIds = strings(nSubj, 1);
    for k = 1:nSubj
        rowIds(k) = labclient.Bundles.newId();
    end

    % ---- window ---------------------------------------------------------
    f = uifigure("Name", "Daily husbandry", ...
        "Position", local_center(1000, 620), "WindowStyle", "modal", ...
        "KeyPressFcn", @(~,e) onKey(e), ...
        "CloseRequestFcn", @(~,~) onCancel());
    look = CarasLabDBApp.themeColors(f);        % the window's theme: light or dark
    % The two weight bands are the colours of the forms page's subject card
    % (forms.css: the orange chip and --negative), with the text on them.
    LOW_STYLE = uistyle("BackgroundColor", look.LowBg, "FontColor", look.LowText, ...
        "FontWeight", "bold");
    CRITICAL_STYLE = uistyle("BackgroundColor", look.CriticalBg, ...
        "FontColor", look.CriticalText, "FontWeight", "bold");
    g = uigridlayout(f, [4 1]);
    g.RowHeight = {30, '1x', 22, 30};
    g.ColumnWidth = {'1x'};
    g.Padding = [10 10 10 10];
    g.RowSpacing = 6;

    top = uigridlayout(g, [1 9]);
    top.ColumnWidth = {40, 130, 40, 70, 60, 130, '1x', 170, 170};
    top.Padding = [0 0 0 0];
    top.ColumnSpacing = 6;
    uilabel(top, "Text", "Date", "HorizontalAlignment", "right", "FontWeight", "bold");
    datePk = uidatepicker(top, "Value", datetime("today"), "DisplayFormat", "yyyy-MM-dd", ...
        "Tooltip", "The day the animals were weighed / checked");
    uilabel(top, "Text", "Time", "HorizontalAlignment", "right", "FontWeight", "bold");
    timeEd = uieditfield(top, "text", "Value", char(string(datetime("now"), "HH:mm")), ...
        "Placeholder", "HH:mm", ...
        "Tooltip", "Time of day, 24-hour. Recorded as the time of every entry of this batch.");
    uilabel(top, "Text", "Measure", "HorizontalAlignment", "right", "FontWeight", "bold");
    measureEd = uieditfield(top, "text", "Value", 'weight', ...
        "Tooltip", "What was measured, stored on every event of this batch " + ...
            "(weight, water_restriction, health_check, ...)");
    uilabel(top, "Text", "");
    legendTip = "An entered weight is compared with the subject's 'baseline weight' " + ...
        "variable, as on the forms page.";
    uilabel(top, "Text", "below 85% of baseline", "HorizontalAlignment", "center", ...
        "BackgroundColor", LOW_STYLE.BackgroundColor, "FontColor", LOW_STYLE.FontColor, ...
        "FontWeight", "bold", "Tooltip", legendTip);
    uilabel(top, "Text", "80% of baseline or lower", "HorizontalAlignment", "center", ...
        "BackgroundColor", CRITICAL_STYLE.BackgroundColor, "FontColor", CRITICAL_STYLE.FontColor, ...
        "FontWeight", "bold", "Tooltip", legendTip);

    tbl = uitable(g, "Data", cells, "RowName", {}, ...
        "ColumnName", {'Subject', 'Latest (g)', 'Weighed', 'Baseline (g)', ...
                       'Weight (g)', 'Water (ml)', 'Health status', 'Notes'}, ...
        "ColumnFormat", repmat({'char'}, 1, 8), ...
        "ColumnEditable", [false false false false true true true true], ...
        "ColumnSortable", false, ...
        "CellEditCallback", @(~,~) refreshMarks());
    try
        tbl.ColumnWidth = {130, 80, 120, 90, 90, 90, 150, 'auto'};
    catch
    end

    uilabel(g, "Text", "Type in the four right-hand columns; a row left blank is not " + ...
        "written. Numbers use a period (71.9). Nothing is saved until you press Save.", ...
        "FontColor", look.Hint);

    foot = uigridlayout(g, [1 5]);
    foot.ColumnWidth = {'1x', 98, 74, 90, 90};
    foot.Padding = [0 0 0 0];
    countLbl = uilabel(foot, "Text", "");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Shortcuts", "Tooltip", "Keyboard shortcuts (Ctrl+?)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.showShortcutHelp(f, "husbandry")), "keyboard");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Help", ...
        "Tooltip", "More about this window, in the web browser (F1)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.openHelp("app.husbandry", f)), "help");
    uibutton(foot, "Text", "Cancel", "Tooltip", "Close without saving (Esc)", ...
        "ButtonPushedFcn", @(~,~) onCancel());
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Save", "FontWeight", "bold", ...
        "Tooltip", "Check, summarise and save (Ctrl+S)", ...
        "ButtonPushedFcn", @(~,~) onSave()), "save");

    refreshMarks();

    uiwait(f);
    if isvalid(f), delete(f); end
    if savedCount > 0
        obj.refreshActiveTab();         % first: it writes the status line itself
        obj.pStatus(savedText);
    end
    return

    % ---- nested callbacks -------------------------------------------------
    function onKey(e)
        %ONKEY Ctrl+S saves, Esc cancels, Ctrl+? lists the shortcuts. A
        %   uifigure delivers these only while no cell or text box is being
        %   edited.
        mods = string(e.Modifier);
        ctrl = any(mods == "control") || any(mods == "command");
        key  = string(e.Key);
        if ctrl && (ismember(key, ["slash", "questionmark", "help"]) || ...
                string(e.Character) == "?")
            CarasLabDBApp.showShortcutHelp(f, "husbandry");
        elseif key == "f1"
            CarasLabDBApp.openHelp("app.husbandry", f);
        elseif key == "escape"
            onCancel();
        elseif key == "s" && ctrl
            onSave();
        end
    end

    function refreshMarks()
        %REFRESHMARKS Mark unreadable cells and low weights; update the count.
        %   Display only: nothing is written here.
        [entries, problems, badCells] = local_parse(tbl.Data, subj);
        band = local_bands(entries.WeightG, baseTxt);
        low = find(band == "low");
        critical = find(band == "critical");
        try
            removeStyle(tbl);
            if ~isempty(badCells)
                addStyle(tbl, uistyle("BackgroundColor", look.BadCell), "cell", badCells);
            end
            if ~isempty(low)
                addStyle(tbl, LOW_STYLE, "cell", [low(:), repmat(COL_WEIGHT, numel(low), 1)]);
            end
            if ~isempty(critical)
                addStyle(tbl, CRITICAL_STYLE, "cell", ...
                    [critical(:), repmat(COL_WEIGHT, numel(critical), 1)]);
            end
        catch
            % Highlighting is a convenience; the summary says it again.
        end
        note = string(nnz(entries.Used)) + " of " + string(nSubj) + " row(s) to save";
        if ~isempty(problems)
            note = note + " · " + string(numel(problems)) + " cell(s) cannot be read (pink)";
        end
        if ~isempty(low)
            note = note + " · " + string(numel(low)) + " weight(s) below 85% of baseline (orange)";
        end
        if ~isempty(critical)
            note = note + " · " + string(numel(critical)) + ...
                " weight(s) at 80% of baseline or lower (red)";
        end
        countLbl.Text = note;
    end

    function onCancel()
        %ONCANCEL Cancel, Esc or the window's close box: ask before discarding entries.
        try
            if busy
                return
            end
            pending = local_parse(tbl.Data, subj);
            nPending = nnz(pending.Used);
            if nPending > 0 || sent
                question = string(nPending) + " row(s) have entries that were " + ...
                    "not saved. Discard them?";
                if sent
                    question = "An earlier save of this sheet reported an error and may have reached " + ...
                        "the database: look on the Events tab before entering these readings " + ...
                        "again. Discard what is on the screen?";
                end
                answer = uiconfirm(f, question, "Daily husbandry", ...
                    "Options", {'Discard', 'Keep editing'}, ...
                    "DefaultOption", 2, "CancelOption", 2, "Icon", "warning");
                if ~strcmp(answer, 'Discard')
                    return
                end
            end
            uiresume(f);
        catch
            % Never leave a window that cannot be closed.
            uiresume(f);
        end
    end

    function onSave()
        %ONSAVE Save button (or Ctrl+S): validate, summarise, confirm, write once.
        %   One save at a time, and none after a successful one: a second
        %   Ctrl+S or click that arrives while the summary is shown or the
        %   batch is being written must not write again.
        if busy || savedCount > 0
            return
        end
        busy = true;
        try
            saveNow();
        catch saveFault
            busy = false;
            rethrow(saveFault);
        end
        busy = false;
    end

    function saveNow()
        %SAVENOW The body of ONSAVE (which guards against re-entry).
        [entries, problems] = local_parse(tbl.Data, subj);
        refreshMarks();
        if ~isempty(problems)
            uialert(f, "Nothing was saved. Correct these cells first:" + newline + newline + ...
                strjoin(problems, newline), "Invalid input");
            return
        end
        rows = find(entries.Used);
        if isempty(rows)
            uialert(f, "Nothing to save: no weight, water, health status or note was entered.", ...
                "Daily husbandry");
            return
        end
        [when, problem] = local_when(datePk.Value, string(timeEd.Value));
        if strlength(problem) > 0
            uialert(f, problem, "Invalid input");
            return
        end
        measure = strtrim(string(measureEd.Value));
        if strlength(measure) == 0
            uialert(f, "Measure is required (for example weight).", "Invalid input");
            return
        end

        % One summary of exactly what will be written; nothing is written
        % until it is confirmed.
        whenText = string(when, "yyyy-MM-dd HH:mm");
        question = "Record " + string(numel(rows)) + " husbandry event(s), measure '" + ...
            measure + "', at " + whenText + "?";
        if string(when, "yyyy-MM-dd") ~= string(datetime("today"), "yyyy-MM-dd")
            question = question + newline + "NOTE: that date is not today.";
        end
        question = question + newline + newline + ...
            strjoin(local_summary(subj, entries, rows, baseTxt), newline) + ...
            newline + newline + "All rows are written together, or none.";
        if sent
            question = question + newline + newline + "An earlier save of this sheet reported an " + ...
                "error. A reading that it stored is not written again.";
        end
        try
            already = CarasLabDBApp.sameDayWeightLines(readings(subj(rows), when, measure), ...
                subj(rows(~isnan(entries.WeightG(rows)))));
            if ~isempty(already)
                question = question + newline + newline + "Already in the database (for information):" + ...
                    newline + strjoin(already, newline);
            end
        catch
            question = question + newline + newline + ...
                "Whether weights are already recorded for that day could not be checked.";
        end
        answer = uiconfirm(f, question, "Confirm daily husbandry", ...
            "Options", {'Save', 'Go back'}, ...
            "DefaultOption", 1, "CancelOption", 2, "Icon", "question");
        if ~strcmp(answer, 'Save')
            return
        end

        writeSheet(1:nSubj, entries, when, measure);
    end

    function writeSheet(gridRows, entries, when, measure)
        %WRITESHEET Send the rows GRIDROWS of the grid under their ids.
        %   A save sends all of them, blank ones too: the client then
        %   refuses a sheet in which a row that is stored is blank now.
        batchTbl = local_batchTable(subj, entries, gridRows);
        try
            db.addHusbandryBatch(batchTbl, OccurredAt=when, Measure=measure, ...
                EventIds=rowIds(gridRows));
        catch saveErr
            sent = true;
            if string(saveErr.identifier) == "CarasLabDB:idConflict"
                settleConflict(entries, when, measure);
                return
            end
            stored = storedSheet(when);
            found = [];
            if istable(stored)
                found = subj(stored.row);
            end
            outcome = CarasLabDBApp.batchOutcome(string(saveErr.message), found);
            uialert(f, outcome.Message, "Save reported an error");
            return
        end
        savedCount = nnz(entries.Used(gridRows));
        savedText = "Recorded " + string(savedCount) + " husbandry event(s) at " + ...
            string(when, "yyyy-MM-dd HH:mm") + ".";
        uiresume(f);
    end

    function settleConflict(entries, when, measure)
        %SETTLECONFLICT The sheet is stored and differs from the screen: show both, and ask.
        stored = storedSheet(when);
        typed = local_typed(subj, entries, when, measure);
        outcome = CarasLabDBApp.batchConflict(typed, stored);
        if isempty(outcome.Options)
            uialert(f, outcome.Message, "Already recorded");
            return
        end
        nOptions = numel(outcome.Options);          % the last one is 'Keep editing'
        choice = uiconfirm(f, outcome.Message, "Already recorded", ...
            "Options", outcome.Options, ...
            "DefaultOption", nOptions, "CancelOption", nOptions, "Icon", "warning");
        switch choice
            case 'Save those not stored'
                % Under the ids of their rows, which the database does not
                % hold: new ids could store a reading twice after a lost
                % answer. The next full save compares the whole sheet again.
                writeSheet(outcome.NewRows, entries, when, measure);
            case 'Close'
                savedCount = height(stored);
                savedText = "The database holds " + string(savedCount) + ...
                    " husbandry event(s) of the sheet, saved earlier. Nothing more was written.";
                uiresume(f);
        end
    end

    function stored = storedSheet(when)
        %STOREDSHEET The events stored under the grid's ids; [] when the
        %   database cannot be asked.
        try
            stored = local_storedSheet(db, obj.pQualify("event_version"), ...
                obj.pQualify("husbandry_event"), rowIds, when);
        catch
            stored = [];
        end
    end

    function R = readings(ids, when, measure)
        %READINGS The husbandry events of the subjects IDS on the day of WHEN (one query).
        R = local_readings(db, obj.pQualify("event_active"), obj.pQualify("husbandry_event"), ...
            ids, when, measure);
    end
end

% =============================================================================
function [subj, latestG, latestAt] = local_activeSubjects(S)
    %LOCAL_ACTIVESUBJECTS The subjects with no endpoint event, from subject_current.
    %   SUBJ ids (sorted as the view returns them, by subject_id), LATESTG the
    %   latest recorded weight (NaN if none) and LATESTAT when it was ("" if
    %   never).
    subj = strings(0, 1);
    latestG = zeros(0, 1);
    latestAt = strings(0, 1);
    if ~istable(S) || height(S) == 0
        return
    end
    ids = local_text(S.subject_id);
    keep = ~local_bool(S.is_endpointed) & ~ismissing(ids);
    w = local_num(S.latest_weight_g);
    at = local_dateText(S.latest_weight_at);
    subj = ids(keep);
    latestG = w(keep);
    latestAt = at(keep);
end

function base = local_baselines(db, viewRef, subj)
    %LOCAL_BASELINES Each subject's 'baseline weight' variable in grams, as
    %   the text stored ("" if none): the number as PostgreSQL writes it
    %   (70.0 stays 70.0), so that the comparison is with the value itself
    %   and not with a double near it. One query on lab.variable_current
    %   (VIEWREF, schema-qualified, internal). Only a number recorded in g
    %   (units exactly 'g', as on the forms page; never kg), or without
    %   units, counts: a baseline in other units would make the percentage
    %   meaningless. If the query fails nobody has a baseline,
    %   and nothing is flagged.
    base = strings(numel(subj), 1);
    try
        R = db.runQuery("SELECT entity_id, value_num::text AS value_text FROM " + viewRef + ...
            " WHERE entity_kind = 'subject' AND variable = 'baseline weight'" + ...
            " AND value_num IS NOT NULL" + ...
            " AND (units IS NULL OR units = 'g');");
        if ~istable(R) || height(R) == 0
            return
        end
        ids = local_text(R.entity_id);
        val = local_text(R.value_text);
        val(ismissing(val)) = "";
        [found, where] = ismember(subj, ids);
        base(found) = val(where(found));
    catch
        base = strings(numel(subj), 1);
    end
end

function R = local_readings(db, eventRef, detailRef, ids, when, measure)
    %LOCAL_READINGS The husbandry events of subjects IDS on the day of WHEN.
    %   One row per event: subject_id, at_time (HH:mm, the session's zone),
    %   measure, weight_text (as stored; missing when none) and same_time
    %   (occurred at exactly WHEN). EVENTREF and DETAILREF are
    %   schema-qualified, internal. Raises when the database cannot be asked.
    quoted = strings(1, numel(ids));
    for i = 1:numel(ids)
        quoted(i) = CarasLabDB.sqlLiteral(ids(i));
    end
    day = dateshift(when, "start", "day");
    Q = db.runQuery("SELECT e.subject_id, to_char(e.occurred_at, 'HH24:MI') AS at_time," + ...
        " h.measure, h.weight_g::text AS weight_text," + ...
        " CASE WHEN e.occurred_at = " + CarasLabDB.sqlLiteral(when) + " THEN 1 ELSE 0 END AS same_time" + ...
        " FROM " + eventRef + " e JOIN " + detailRef + " h ON h.event_id = e.event_id" + ...
        " WHERE e.subject_id IN (" + strjoin(quoted, ", ") + ")" + ...
        " AND e.occurred_at >= " + CarasLabDB.sqlLiteral(day) + ...
        " AND e.occurred_at < " + CarasLabDB.sqlLiteral(dateshift(when, "start", "day", "next")) + ...
        " ORDER BY e.subject_id, e.occurred_at, e.event_id;");
    R = table(strings(0, 1), strings(0, 1), strings(0, 1), strings(0, 1), false(0, 1), ...
        'VariableNames', {'subject_id', 'at_time', 'measure', 'weight_text', 'same_time'});
    if height(Q) > 0
        R = table(local_text(Q.subject_id), local_text(Q.at_time), local_text(Q.measure), ...
            local_text(Q.weight_text), local_num(Q.same_time) == 1, ...
            'VariableNames', R.Properties.VariableNames);
    end
end

function R = local_storedSheet(db, versionRef, detailRef, rowIds, when)
    %LOCAL_STOREDSHEET The husbandry events with the ids ROWIDS, every version.
    %   One row per event, with the columns CarasLabDBApp.batchConflict takes:
    %   row (its place in ROWIDS), at_text (the session's zone), same_time
    %   (occurred at exactly WHEN), the values as stored, and state.
    %   VERSIONREF and DETAILREF are schema-qualified, internal. Raises when
    %   the database cannot be asked.
    quoted = strings(1, numel(rowIds));
    for i = 1:numel(rowIds)
        quoted(i) = CarasLabDB.sqlLiteral(rowIds(i));
    end
    Q = db.runQuery("SELECT e.event_id::text AS event_id," + ...
        " to_char(e.occurred_at, 'YYYY-MM-DD HH24:MI:SS') AS at_text," + ...
        " CASE WHEN e.occurred_at = " + CarasLabDB.sqlLiteral(when) + " THEN 1 ELSE 0 END AS same_time," + ...
        " h.measure, h.weight_g::text AS weight_text, h.water_ml::text AS water_text," + ...
        " h.health_status, e.notes," + ...
        " CASE WHEN e.superseded_by IS NOT NULL THEN 'corrected since'" + ...
        " WHEN e.is_retracted THEN 'retracted since' ELSE '' END AS state" + ...
        " FROM " + versionRef + " e JOIN " + detailRef + " h ON h.event_id = e.event_id" + ...
        " WHERE e.event_id IN (" + strjoin(quoted, ", ") + ");");
    names = {'row', 'at_text', 'same_time', 'measure', 'weight_text', 'water_text', ...
        'health_status', 'notes', 'state'};
    if height(Q) == 0
        none = strings(0, 1);
        R = table(zeros(0, 1), none, false(0, 1), none, none, none, none, none, none, ...
            'VariableNames', names);
        return
    end
    [~, row] = ismember(lower(local_text(Q.event_id)), rowIds);
    R = table(row, local_text(Q.at_text), local_num(Q.same_time) == 1, local_text(Q.measure), ...
        local_text(Q.weight_text), local_text(Q.water_text), local_text(Q.health_status), ...
        local_text(Q.notes), local_text(Q.state), 'VariableNames', names);
    R = sortrows(R, "row");
end

function T = local_typed(subj, entries, when, measure)
    %LOCAL_TYPED The grid as CarasLabDBApp.batchConflict takes it, one row per subject.
    n = numel(subj);
    T = table(reshape(subj, [], 1), repmat(string(when, "yyyy-MM-dd HH:mm:ss"), n, 1), ...
        repmat(measure, n, 1), local_numCol(entries.WeightG), local_numCol(entries.WaterMl), ...
        entries.Health, entries.Notes, 'VariableNames', {'subject_id', 'at_text', 'measure', ...
        'weight_text', 'water_text', 'health_status', 'notes'});
end

function [entries, problems, badCells] = local_parse(cells, subj)
    %LOCAL_PARSE Read the four entry columns of the table.
    %   ENTRIES holds one element per subject: Used (the row has an entry),
    %   WeightG and WaterMl (NaN when blank or unreadable), Health and Notes
    %   ("" when blank). PROBLEMS names every cell that cannot be read, for
    %   an alert, and BADCELLS lists them as [row column] for highlighting.
    %   A weight must be greater than 0 and a volume not negative, as the
    %   database requires (lab.husbandry_event).
    n = numel(subj);
    w = nan(n, 1);
    ml = nan(n, 1);
    health = strings(n, 1);
    notes = strings(n, 1);
    used = false(n, 1);
    problems = strings(1, 0);
    badCells = zeros(0, 2);
    for r = 1:min(n, size(cells, 1))
        wTxt = local_cellText(cells{r, 5});
        mTxt = local_cellText(cells{r, 6});
        health(r) = local_cellText(cells{r, 7});
        notes(r) = local_cellText(cells{r, 8});

        [w(r), err] = CarasLabDBApp.parseNumber(wTxt);
        if strlength(err) == 0 && ~isnan(w(r)) && w(r) <= 0
            err = "'" + wTxt + "' is not a weight: it must be greater than 0.";
        end
        if strlength(err) > 0
            problems(end+1) = subj(r) + ", weight: " + err; %#ok<AGROW>
            badCells(end+1, :) = [r 5]; %#ok<AGROW>
            w(r) = NaN;
        end

        [ml(r), err] = CarasLabDBApp.parseNumber(mTxt);
        if strlength(err) == 0 && ~isnan(ml(r)) && ml(r) < 0
            err = "'" + mTxt + "' is not a volume: it cannot be negative.";
        end
        if strlength(err) > 0
            problems(end+1) = subj(r) + ", water: " + err; %#ok<AGROW>
            badCells(end+1, :) = [r 6]; %#ok<AGROW>
            ml(r) = NaN;
        end

        used(r) = strlength(wTxt) > 0 || strlength(mTxt) > 0 ...
            || strlength(health(r)) > 0 || strlength(notes(r)) > 0;
    end
    entries = struct("Used", used, "WeightG", w, "WaterMl", ml);
    entries.Health = health;
    entries.Notes = notes;
end

function [band, pctText] = local_bands(weightG, baseTxt)
    %LOCAL_BANDS Each entered weight against its subject's baseline:
    %   CarasLabDBApp.weightBand's band ("critical", "low", "ok", or "" for
    %   no weight or no baseline) and % of baseline. The weight is compared
    %   as the text it will be stored as (CarasLabDB.sqlLiteral), the
    %   baseline as the text it is stored as.
    n = numel(weightG);
    band = strings(n, 1);
    pctText = strings(n, 1);
    for r = 1:n
        if ~isnan(weightG(r)) && strlength(baseTxt(r)) > 0
            [band(r), pctText(r)] = CarasLabDBApp.weightBand(local_numText(weightG(r)), baseTxt(r));
        end
    end
end

function lines = local_summary(subj, entries, rows, baseTxt)
    %LOCAL_SUMMARY One line per row to be written, as the confirmation shows it.
    [band, pctText] = local_bands(entries.WeightG, baseTxt);
    lines = strings(1, 0);
    for r = reshape(rows, 1, [])
        parts = strings(1, 0);
        if ~isnan(entries.WeightG(r))
            p = local_numText(entries.WeightG(r)) + " g";
            if strlength(band(r)) > 0
                p = p + " (" + pctText(r) + "% of baseline " + baseTxt(r) + " g";
                if band(r) == "critical"
                    p = p + ", 80% OF BASELINE OR LOWER";
                elseif band(r) == "low"
                    p = p + ", BELOW 85%";
                end
                p = p + ")";
            end
            parts(end+1) = p; %#ok<AGROW>
        end
        if ~isnan(entries.WaterMl(r))
            parts(end+1) = "water " + local_numText(entries.WaterMl(r)) + " ml"; %#ok<AGROW>
        end
        if strlength(entries.Health(r)) > 0
            parts(end+1) = "health: " + entries.Health(r); %#ok<AGROW>
        end
        if strlength(entries.Notes(r)) > 0
            parts(end+1) = "note: " + entries.Notes(r); %#ok<AGROW>
        end
        lines(end+1) = subj(r) + ":  " + strjoin(parts, "; "); %#ok<AGROW>
    end
end

function T = local_batchTable(subj, entries, rows)
    %LOCAL_BATCHTABLE The table addHusbandryBatch takes: subject_id plus the
    %   columns that have at least one value. Within a column a blank is NaN
    %   (numbers) or <missing> (text), the class's "not provided".
    rows = reshape(rows, [], 1);
    T = table(reshape(subj(rows), [], 1), 'VariableNames', {'subject_id'});
    w = entries.WeightG(rows);
    if any(~isnan(w))
        T.weight_g = w;
    end
    ml = entries.WaterMl(rows);
    if any(~isnan(ml))
        T.water_ml = ml;
    end
    health = entries.Health(rows);
    if any(strlength(health) > 0)
        health(strlength(health) == 0) = string(missing);
        T.health_status = health;
    end
    notes = entries.Notes(rows);
    if any(strlength(notes) > 0)
        notes(strlength(notes) == 0) = string(missing);
        T.notes = notes;
    end
end

function [when, problem] = local_when(day, timeText)
    %LOCAL_WHEN The batch's occurred_at: the picked day plus HH:mm, local zone.
    when = NaT;
    problem = "";
    if isempty(day) || ~isdatetime(day) || isnat(day)
        problem = "Choose the date.";
        return
    end
    timeText = strtrim(timeText);
    tok = regexp(char(timeText), '^(\d{1,2}):(\d{2})(?::(\d{2}))?$', 'tokens', 'once');
    if isempty(tok)
        problem = "'" + timeText + "' is not a time of day. Use HH:mm, for example 09:30.";
        return
    end
    hh = str2double(tok{1});
    mm = str2double(tok{2});
    ss = 0;
    if numel(tok) >= 3 && ~isempty(tok{3})
        ss = str2double(tok{3});
    end
    if hh > 23 || mm > 59 || ss > 59
        problem = "'" + timeText + "' is not a time of day. Use HH:mm, for example 09:30.";
        return
    end
    when = dateshift(day, "start", "day") + duration(hh, mm, ss);
    if isempty(when.TimeZone)
        when.TimeZone = "local";          % what was typed is wall-clock time here
    end
end

function s = local_cellText(v)
    %LOCAL_CELLTEXT One table cell as trimmed text ("" for an empty cell).
    s = "";
    if ischar(v)
        s = strtrim(string(v));
    elseif isstring(v) && isscalar(v) && ~ismissing(v)
        s = strtrim(v);
    elseif isnumeric(v) && isscalar(v) && isfinite(v)
        s = local_numText(v);
    end
    if ~isscalar(s)
        s = "";
    end
end

function s = local_numText(x)
    %LOCAL_NUMTEXT A number as the shortest text that reads back the same.
    try
        s = string(CarasLabDB.sqlLiteral(double(x)));
    catch
        s = string(x);
    end
end

function s = local_numCol(x)
    %LOCAL_NUMCOL A numeric column as text ("" for NaN).
    s = strings(numel(x), 1);
    for i = 1:numel(x)
        if ~isnan(x(i))
            s(i) = local_numText(x(i));
        end
    end
end

function s = local_text(col)
    %LOCAL_TEXT A fetched text column as a string column vector (NULL -> missing).
    if iscell(col)
        s = strings(numel(col), 1);
        for i = 1:numel(col)
            v = col{i};
            if (isstring(v) && isscalar(v)) || ischar(v)
                s(i) = string(v);
            else
                s(i) = string(missing);
            end
        end
    else
        s = reshape(string(col), [], 1);
    end
end

function x = local_num(col)
    %LOCAL_NUM A fetched numeric column as a double column vector (NULL -> NaN).
    if isnumeric(col)
        x = double(reshape(col, [], 1));
    elseif iscell(col)
        x = nan(numel(col), 1);
        for i = 1:numel(col)
            v = col{i};
            if isnumeric(v) && isscalar(v)
                x(i) = double(v);
            end
        end
    else
        % Text: read like any other number in the app (no bare str2double).
        t = reshape(string(col), [], 1);
        x = nan(numel(t), 1);
        for i = 1:numel(t)
            if ~ismissing(t(i))
                x(i) = CarasLabDBApp.parseNumber(t(i));
            end
        end
    end
end

function b = local_bool(col)
    %LOCAL_BOOL A fetched boolean column as a logical column vector (NULL -> false).
    if iscell(col)
        b = cellfun(@(v) ~isempty(v) && logical(v(1)), col);
    elseif isnumeric(col)
        b = col ~= 0 & ~isnan(double(col));
    elseif islogical(col)
        b = col;
    else
        b = ismember(lower(string(col)), ["true", "t", "1", "yes"]);
    end
    b = reshape(logical(b), [], 1);
end

function s = local_dateText(col)
    %LOCAL_DATETEXT Timestamps as "yyyy-MM-dd HH:mm" text ("" for none).
    if isdatetime(col)
        col.Format = "yyyy-MM-dd HH:mm";
        s = reshape(string(col), [], 1);
    else
        s = local_text(col);
    end
    s(ismissing(s)) = "";
end

function pos = local_center(w, h)
    su = get(groot, "ScreenSize");
    pos = [su(3)/2 - w/2, su(4)/2 - h/2, w, h];
end

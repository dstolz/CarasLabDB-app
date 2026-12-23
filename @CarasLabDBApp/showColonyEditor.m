function showColonyEditor(obj, kind, mode, key)
%SHOWCOLONYEDITOR Add or change a record of the breeding colony or the IACUC protocols.
%
%   showColonyEditor(obj, "pair",     "add"|"edit", pairCode)
%   showColonyEditor(obj, "litter",   "add"|"edit", litterId)
%   showColonyEditor(obj, "protocol", "add"|"edit", code)
%   showColonyEditor(obj, "limit",    "edit", protocolCode)   % approved numbers
%   showColonyEditor(obj, "assign",   "add", subjectId)       % "" to type one
%   showColonyEditor(obj, "withdraw", "edit", assignmentId)
%
%   Breeder pairs, litters and protocols are mutable records of the lab
%   (database-design.md §3.11), so an edit is an in-place change through
%   CarasLabDB.updateBreederPair / updateLitter / updateProtocol, recorded by
%   the database in lab.row_history; adding is addBreederPair / addLitter /
%   addProtocol. As in the subject editor, an edit writes only the fields
%   the user changed, a field emptied is cleared (Clear=), and nothing is
%   written until the confirmation listing each change (old and new value)
%   is accepted. It is then written only if the fields to be written still
%   hold what the form was loaded with (CarasLabDBApp.checkUnchanged); the
%   same holds for an approved number. The key (pair code, litter id, protocol code) is set only
%   when adding: a litter with births and a protocol with animals keep
%   theirs.
%
%   The litter form can also register pups (pPupsSection): with a new litter
%   they are written with it, all or nothing (addLitter's Pups=); with one
%   recorded already, after its changes (addLitterPups). Each becomes a
%   subject with its birth event, whose date of birth and parents the
%   database takes from the litter and its pair. The litter's own pup count
%   is not changed. Like any other record added, pups are not asked about
%   again: the form's table lists each one.
%
%   "limit" (from the Protocol use tab, and from Add colony record… on a
%   selected protocol, also one with no number yet) sets how many animals of a species a protocol is approved for
%   (setProtocolSpeciesLimit): the number is never removed (a species no
%   longer allowed is set to 0), and a change of an existing number is
%   confirmed with its old and new value.
%
%   Which protocol an animal is on is an append-only log: "assign" puts a
%   subject on a protocol (assignProtocol; moving it is a new assignment,
%   and the earlier one stays in its history), with the date the record
%   gives or none ("not recorded", never made up); "withdraw" withdraws an
%   assignment entered in error, with its reason
%   (withdrawProtocolAssignment). The database refuses the protocol a
%   subject is on now and a date earlier than its current assignment's; its
%   refusal is shown on the form, which keeps what was typed.
%
%   Whether a protocol has expired is the database's answer
%   (lab.fn_protocol_expired), shown as getProtocols gives it.
%
%   Until the lab's cut-over all but "limit" is entered in its master log; the
%   main window then does not open the others (CarasLabDBApp.rowAction). If
%   the database refuses one for that reason while its form is open, it is
%   said in the database's words and the form stays (pTellRefusal).
%
%   See also CARASLABDBAPP/PFORMDIALOG, CARASLABDBAPP/FIELDCHANGE,
%   CARASLABDBAPP/CONFIRMCHANGES, CARASLABDB/ADDBREEDERPAIR,
%   CARASLABDB/UPDATELITTER, CARASLABDB/SETPROTOCOLSPECIESLIMIT,
%   CARASLABDB/ASSIGNPROTOCOL, CARASLABDB/WITHDRAWPROTOCOLASSIGNMENT.

    arguments
        obj (1,1) CarasLabDBApp
        kind (1,1) string {mustBeMember(kind, ["pair", "litter", "protocol", "limit", "assign", "withdraw"])}
        mode (1,1) string {mustBeMember(mode, ["add", "edit"])}
        key (1,1) string = ""
    end

    switch kind
        case {"pair", "litter", "protocol"}
            local_record(obj, kind, mode == "edit", key);
        case "limit"
            local_limit(obj, key);
        case "assign"
            local_assign(obj, key);
        case "withdraw"
            local_withdraw(obj, key);
    end
end

% =============================================================================
function local_record(obj, kind, isEdit, key)
    %LOCAL_RECORD Add or edit a pair, a litter or a protocol.
    db = obj.Db;
    personIds = strings(1, 0);      % the people a litter can be claimed by
    personNames = strings(1, 0);
    switch kind
        case "pair"
            what = "breeder pair";
            topic = "app.colony.pair";
            keyArg = "PairCode"; keyCol = "pair_code"; keyLabel = "Pair code";
            fields = [ ...
                local_spec("DamSubjectId", "dam_subject_id", "Dam (subject id)", "text"), ...
                local_spec("SireSubjectId", "sire_subject_id", "Sire (subject id)", "text"), ...
                local_spec("ArrivedOn", "arrived_on", "Set up on", "datetime"), ...
                local_spec("RetiredOn", "retired_on", "Retired on", "datetime"), ...
                local_spec("Notes", "notes", "Notes", "textarea")];
            readFcn = @() db.getBreederPairs(PairCode=key);
        case "litter"
            what = "litter";
            topic = "app.colony.litter";
            keyArg = "LitterId"; keyCol = "litter_id"; keyLabel = "Litter id";
            pairs = strings(1, 0);
            try
                P = db.getBreederPairs();
                pairs = reshape(string(P.pair_code), 1, []);
            catch
            end
            [personIds, personNames] = local_people(db);
            fields = [ ...
                local_spec("PairCode", "pair_code", "Pair", "enum", pairs), ...
                local_spec("LitterNumber", "litter_number", "Litter number of the pair", "number"), ...
                local_spec("BornOn", "born_on", "Born on", "datetime"), ...
                local_spec("NPups", "n_pups", "Pups (as the record counts)", "number"), ...
                local_spec("ScheduledWeanOn", "scheduled_wean_on", "Wean planned on", "datetime"), ...
                local_spec("ClaimedBy", "claimed_by", "Claimed by", "enum", personNames), ...
                local_spec("Notes", "notes", "Notes", "textarea")];
            readFcn = @() db.getLitters(LitterId=key);
        otherwise
            what = "protocol";
            topic = "app.colony.protocol";
            keyArg = "Code"; keyCol = "code"; keyLabel = "Protocol code";
            fields = [ ...
                local_spec("Title", "title", "Title", "text"), ...
                local_spec("Description", "description", "Description", "textarea"), ...
                local_spec("ApprovedOn", "approved_on", "Approved on", "datetime"), ...
                local_spec("ExpiresOn", "expires_on", "Expires on (last day in force)", "datetime")];
            readFcn = @() db.getProtocols(Code=key);
    end
    keySpec = local_spec(keyArg, keyCol, keyLabel, "text");
    fields = [keySpec, fields];

    headerText = "";
    row = table();                  % the record as the form was loaded with
    if isEdit
        try
            row = readFcn();
        catch ME
            uialert(obj.Fig, string(ME.message), "Load " + what + " failed");
            return
        end
        if height(row) == 0
            uialert(obj.Fig, "There is no " + what + " " + key + ".", "Edit " + what);
            return
        end
        vars = string(row.Properties.VariableNames);
        for i = 1:numel(fields)
            if ismember(fields(i).Col, vars)
                v = local_scalar(row.(char(fields(i).Col)));
                if fields(i).Col == "claimed_by"
                    v = local_lookup(v, personIds, personNames);
                end
                fields(i).Value = v;
            end
        end
        fields(1).Editable = false;         % the key: shown for context only
        titleText = "Edit " + what + " " + key;
        headerText = what + " " + key;
    else
        fields(1).Placeholder = "as the colony writes it";
        titleText = "Add " + what;
    end

    saved = "";
    savedKey = key;
    pupsText = "";                      % what was registered, for the status line
    reloadForm = false;                 % someone else changed it: open the form again
    if kind == "litter"
        res = CarasLabDBApp.pFormDialog(titleText, fields, headerText, @accept, ...
            @(panel) obj.pPupsSection(panel), 320, topic);
    else
        res = CarasLabDBApp.pFormDialog(titleText, fields, headerText, @accept, [], 0, topic);
    end
    % A litter's changes can be saved and its pups refused: the form is then
    % still open, and closing it does not undo what was saved.
    if ~res.OK && saved == "", return; end
    if reloadForm
        if saved ~= "", obj.refreshActiveTab(); end
        local_record(obj, kind, isEdit, key);
        return
    end
    if saved == ""
        obj.pStatus("No changes to save for " + what + " " + savedKey + ".");
        return
    end
    obj.refreshActiveTab();             % first: it writes the status line itself
    obj.pStatus(upper(extractBefore(what, 2)) + extractAfter(what, 1) + " " + savedKey + " " + saved + "." + pupsText);

    function accepted = accept(values, formFig)
        accepted = false;
        pups = [];
        if kind == "litter", pups = values.Extra; end
        args = {};
        clearCols = strings(1, 0);
        changes = struct("Label", {}, "Old", {}, "New", {}, "Col", {});
        for k = 2:numel(fields)
            f = fields(k);
            raw = values.(char(f.Key));
            [action, v] = CarasLabDBApp.fieldChange(f, raw, isEdit, DateOnly=(f.Type == "datetime"));
            if action == "set"
                if f.Col == "claimed_by"
                    v = local_lookup(v, personNames, personIds);
                end
                args(end+1:end+2) = {f.Arg, v}; %#ok<AGROW>
                newText = CarasLabDBApp.formatValue(raw);
            elseif action == "clear"
                clearCols(end+1) = f.Col; %#ok<AGROW>
                newText = "(cleared)";
            else
                continue
            end
            changes(end+1) = struct("Label", f.Label, ...
                "Old", CarasLabDBApp.formatValue(f.Value), "New", newText, "Col", f.Col); %#ok<AGROW>
        end
        try
            if isEdit
                if isempty(args) && isempty(clearCols)
                    if ~isempty(pups)
                        accepted = addPups(pups, formFig);
                        return
                    end
                    accepted = true;        % untouched: close, write nothing
                    return
                end
                note = "The earlier record is kept in the database's history (lab.row_history).";
                if ~isempty(pups)
                    note = note + " Then " + height(pups.Table) + " pup(s) are registered.";
                end
                if ~CarasLabDBApp.confirmChanges(formFig, titleText + ".", changes, note)
                    return
                end
                answer = CarasLabDBApp.checkUnchanged(formFig, what + " " + key, row, ...
                    readFcn, changes, Show=@showValue);
                if answer ~= "write"
                    reloadForm = (answer == "reload");
                    accepted = reloadForm;
                    return
                end
                % The database writes only while the row holds what the form was loaded with.
                expect = CarasLabDBApp.expectedValues(row, string({changes.Col}));
                try
                    switch kind
                        case "pair",   db.updateBreederPair(key, args{:}, Clear=clearCols, Expect=expect);
                        case "litter", db.updateLitter(key, args{:}, Clear=clearCols, Expect=expect);
                        otherwise,     db.updateProtocol(key, args{:}, Clear=clearCols, Expect=expect);
                    end
                catch err
                    stale = CarasLabDBApp.tellStale(formFig, err, what + " " + key, changes, ...
                        Show=@showValue);
                    if stale == ""
                        rethrow(err);       % reported below, as any other error
                    end
                    reloadForm = (stale == "reload");
                    accepted = reloadForm;
                    return
                end
                saved = "updated";
                if ~isempty(pups)
                    % The form stays open if the pups are refused: what it is
                    % checked against next is the record as written now.
                    try
                        row = readFcn();
                    catch
                    end
                    % What is saved is what the fields hold now, so a second
                    % OK (the pups were refused) writes only what changed since.
                    for k = 2:numel(fields)
                        fields(k).Value = values.(char(fields(k).Key));
                    end
                    accepted = addPups(pups, formFig);
                    return
                end
            else
                newKey = string(values.(char(keyArg)));
                if strlength(strtrim(newKey)) == 0
                    uialert(formFig, keyLabel + " is required.", titleText);
                    return
                end
                switch kind
                    case "pair",   savedKey = db.addBreederPair(args{:}, PairCode=newKey);
                    case "litter"
                        if isempty(pups)
                            savedKey = db.addLitter(args{:}, LitterId=newKey);
                        else
                            savedKey = db.addLitter(args{:}, pups.Args{:}, ...
                                LitterId=newKey, Pups=pups.Table, ProjectId=pups.ProjectId);
                            pupsText = local_pupsText(pups);
                        end
                    otherwise,     savedKey = db.addProtocol(args{:}, Code=newKey);
                end
                saved = "added";
            end
        catch err
            if ~obj.pTellRefusal(err, formFig)
                uialert(formFig, string(err.message), "Save " + what + " failed");
            end
            return
        end
        accepted = true;
    end

    function v = showValue(col, v)
        %SHOWVALUE A person by name in a message.
        if col == "claimed_by"
            v = local_lookup(v, personIds, personNames);
        end
    end

    function accepted = addPups(pups, formFig)
        %ADDPUPS Register the pups of the litter being edited; false when refused.
        accepted = false;
        try
            db.addLitterPups(key, pups.Table, pups.Args{:}, ProjectId=pups.ProjectId);
        catch err
            alsoSaved = "";
            if saved ~= ""
                alsoSaved = "The changes of the litter itself are saved.";
            end
            if obj.pTellRefusal(err, formFig, alsoSaved)
                return
            end
            text = "No pup was registered: " + string(err.message);
            if alsoSaved ~= ""
                text = text + newline + newline + alsoSaved;
            end
            uialert(formFig, text, "Register pups");
            return
        end
        saved = "updated";
        pupsText = local_pupsText(pups);
        accepted = true;
    end
end

function s = local_pupsText(pups)
    %LOCAL_PUPSTEXT What the status line says of the pups registered.
    ids = pups.Table.subject_id;
    if isscalar(ids)
        s = " 1 pup registered: " + ids + ".";
    else
        s = " " + numel(ids) + " pups registered: " + ids(1) + " to " + ids(end) + ".";
    end
end

% =============================================================================
function local_limit(obj, code)
    %LOCAL_LIMIT Set the approved number of a species on protocol CODE.
    db = obj.Db;
    try
        U = db.getProtocolUsage(ProtocolCode=code);
        S = db.getSpecies();
    catch ME
        uialert(obj.Fig, string(ME.message), "Approved numbers");
        return
    end
    spCodes = reshape(string(S.code), 1, []);
    spChoices = reshape(string(S.common_name), 1, []) + " (" + spCodes + ")";
    cur = strings(1, 0);
    for i = 1:height(U)
        n = local_scalar(U.approved_n(i));
        if isnumeric(n) && ~isnan(n)
            cur(end+1) = local_lookup(local_scalar(U.species_code(i)), spCodes, spChoices) + ": " + ...
                string(n); %#ok<AGROW>
        end
    end
    if isempty(cur)
        header = "Protocol " + code + ". No approved number is recorded yet.";
    else
        header = "Protocol " + code + ". Now: " + strjoin(cur, "; ") + ".";
    end

    fields = [ ...
        local_spec("Species", "species_code", "Species", "enum", spChoices), ...
        local_spec("ApprovedN", "approved_n", "Approved number", "number"), ...
        local_spec("Note", "note", "Note (empty: kept as it is)", "text"), ...
        local_spec("RemoveNote", "", "Remove the note", "bool")];
    fields(4).Value = false;
    if ~isempty(spChoices), fields(1).Value = spChoices(1); end

    done = "";
    reloadForm = false;                 % someone else changed it: open the form again
    res = CarasLabDBApp.pFormDialog("Approved numbers of " + code, fields, header, @accept, ...
        [], 0, "app.colony.limit");
    if res.OK && reloadForm
        local_limit(obj, code);
        return
    end
    if res.OK && strlength(done) > 0
        obj.pStatus(done);
        obj.refreshActiveTab();
    end

    function accepted = accept(values, formFig)
        accepted = false;
        sp = local_lookup(string(values.Species), spChoices, spCodes);
        n = double(values.ApprovedN);
        if strlength(sp) == 0 || ismissing(sp)
            uialert(formFig, "Choose the species.", "Approved numbers"); return
        end
        if isnan(n) || n < 0 || n ~= floor(n)
            uialert(formFig, "The approved number is a whole number, 0 or more.", "Approved numbers"); return
        end
        note = strtrim(string(values.Note));
        if strlength(note) > 0 && values.RemoveNote
            uialert(formFig, "Give a note or remove it, not both.", "Approved numbers"); return
        end
        was = local_limitRow(U, sp);
        old = was.approved_n;
        if ~isnan(old)
            ch = struct("Label", "Approved number of " + sp, "Old", string(old), "New", string(n));
            if ~CarasLabDBApp.confirmChanges(formFig, "Protocol " + code + ".", ch, ...
                    "The earlier number is kept in the database's history (lab.row_history).")
                return
            end
        end
        % What was loaded, as read: NaN where the species has no number yet.
        loadedRow = local_limitRow(U, sp);
        was = "(no number yet)";
        if ~isnan(loadedRow.approved_n), was = string(loadedRow.approved_n); end
        changed = struct("Label", "Approved number of " + sp, "Col", "approved_n", ...
            "Old", was, "New", string(n));
        if strlength(note) > 0 || values.RemoveNote
            newNote = CarasLabDBApp.formatValue(note);
            if values.RemoveNote, newNote = "(cleared)"; end
            changed(2) = struct("Label", "Note", "Col", "limit_note", ...
                "Old", CarasLabDBApp.formatValue(loadedRow.limit_note), "New", newNote);
        end
        answer = CarasLabDBApp.checkUnchanged(formFig, "the approved numbers of " + code, ...
            loadedRow, ...
            @() local_limitRow(db.getProtocolUsage(ProtocolCode=code), sp), changed);
        if answer == "reload"
            reloadForm = true;
            accepted = true;
            return
        elseif answer ~= "write"
            return
        end
        opts = {};
        if strlength(note) > 0, opts = {"Note", note}; end
        if values.RemoveNote, opts = {"Clear", "note"}; end
        % The number that was loaded, or none yet: two people adding the first
        % number do not overwrite each other. The note only when it is written.
        sent = loadedRow;
        sent.Properties.VariableNames = {'approved_n', 'note'};
        written = "approved_n";
        stale = changed;
        if numel(changed) > 1
            written = ["approved_n", "note"];
            stale(2).Col = "note";
        end
        try
            db.setProtocolSpeciesLimit(code, sp, n, opts{:}, ...
                Expect=CarasLabDBApp.expectedValues(sent, written));
        catch err
            choice = CarasLabDBApp.tellStale(formFig, err, "the approved numbers of " + code, stale);
            if choice ~= ""
                reloadForm = (choice == "reload");
                accepted = reloadForm;
                return
            end
            uialert(formFig, string(err.message), "Approved numbers"); return
        end
        done = "Approved number of " + sp + " on " + code + ": " + string(n) + ".";
        accepted = true;
    end
end

function row = local_limitRow(U, sp)
    %LOCAL_LIMITROW The approved number and note of species SP in protocol usage U.
    %   One row also when SP has none yet (NaN, missing), so that a number
    %   someone else records meanwhile is seen.
    n = NaN;
    note = string(missing);             % NULL; a note stored as "" stays ""
    idx = [];
    if height(U) > 0        % a protocol with no number and no animal has no row
        idx = find(string(U.species_code) == sp, 1);
    end
    if ~isempty(idx)
        n = double(local_scalar(U.approved_n(idx)));
        t = string(local_scalar(U.limit_note(idx)));
        if ~isempty(t) && ~ismissing(t)
            note = t;
        end
    end
    row = table(n, note, 'VariableNames', {'approved_n', 'limit_note'});
end

% =============================================================================
function local_assign(obj, subjectId)
    %LOCAL_ASSIGN Put a subject on a protocol (a new row of the log).
    db = obj.Db;
    try
        P = db.getProtocols();
    catch ME
        uialert(obj.Fig, string(ME.message), "Assign a protocol");
        return
    end
    codes = reshape(string(P.code), 1, []);
    labels = codes;
    for i = 1:numel(codes)
        t = local_scalar(P.title(i));
        if isstring(t) && ~ismissing(t) && strlength(t) > 0, labels(i) = labels(i) + " — " + t; end
        e = local_scalar(P.is_expired(i));
        if (islogical(e) || isnumeric(e)) && ~isempty(e) && ~(isnumeric(e) && isnan(e)) && logical(e)
            labels(i) = labels(i) + " (expired)";
        end
    end
    header = "";
    if strlength(subjectId) > 0
        try
            C = db.getProtocolAssignments(SubjectId=subjectId);
            if height(C) > 0
                on = local_scalar(C.assigned_on(1));
                onText = "a date not recorded";
                if isdatetime(on) && ~isnat(on), onText = string(on, "yyyy-MM-dd"); end
                header = subjectId + " is on " + string(C.protocol_code(1)) + " now (since " + onText + ").";
            else
                header = subjectId + " is on no protocol now.";
            end
        catch
        end
    end
    fields = [ ...
        local_spec("SubjectId", "subject_id", "Subject", "text"), ...
        local_spec("Protocol", "protocol_code", "Protocol", "enum", labels), ...
        local_spec("AssignedOn", "assigned_on", "Assigned on (empty: not recorded)", "datetime"), ...
        local_spec("Note", "note", "Note", "text")];
    if strlength(subjectId) > 0
        fields(1).Value = subjectId;
        fields(1).Editable = false;
    end
    inForce = find(~endsWith(labels, " (expired)"), 1);
    if ~isempty(inForce), fields(2).Value = labels(inForce); end

    done = "";
    res = CarasLabDBApp.pFormDialog("Assign a protocol", fields, header, @accept, ...
        [], 0, "app.colony.assign");
    if res.OK && strlength(done) > 0
        obj.pStatus(done);
        obj.refreshActiveTab();
    end

    function accepted = accept(values, formFig)
        accepted = false;
        sid = strtrim(string(values.SubjectId));
        if strlength(subjectId) > 0, sid = subjectId; end
        code = local_lookup(string(values.Protocol), labels, codes);
        if strlength(sid) == 0 || strlength(code) == 0
            uialert(formFig, "Give the subject and the protocol.", "Assign a protocol"); return
        end
        opts = {};
        if isdatetime(values.AssignedOn) && ~isnat(values.AssignedOn)
            opts = [opts, {"AssignedOn", values.AssignedOn}];
        end
        if strlength(strtrim(string(values.Note))) > 0
            opts = [opts, {"Note", string(values.Note)}];
        end
        try
            id = db.assignProtocol(sid, code, opts{:});
        catch err
            if ~obj.pTellRefusal(err, formFig)
                uialert(formFig, string(err.message), "Assign a protocol");
            end
            return
        end
        done = sid + " is on " + code + " now (assignment " + string(id) + ").";
        accepted = true;
    end
end

% =============================================================================
function local_withdraw(obj, assignmentId)
    %LOCAL_WITHDRAW Withdraw an assignment entered in error, with the reason.
    db = obj.Db;
    id = str2double(assignmentId);
    if isnan(id)
        uialert(obj.Fig, "Select an assignment first.", "Withdraw an assignment");
        return
    end
    try
        H = db.runQuery("SELECT subject_id, protocol_code, is_withdrawn, is_current FROM " + ...
            obj.pQualify("protocol_assignment_history") + " WHERE assignment_id = " + ...
            CarasLabDB.sqlLiteral(id) + ";");
    catch ME
        uialert(obj.Fig, string(ME.message), "Withdraw an assignment");
        return
    end
    if height(H) == 0
        uialert(obj.Fig, "There is no assignment " + assignmentId + ".", "Withdraw an assignment");
        return
    end
    if logical(local_scalar(H.is_withdrawn))
        uialert(obj.Fig, "Assignment " + assignmentId + " is withdrawn already.", ...
            "Withdraw an assignment", "Icon", "info");
        return
    end
    sid = string(local_scalar(H.subject_id));
    code = string(local_scalar(H.protocol_code));
    header = "Assignment " + assignmentId + ": " + sid + " on " + code + ".";
    fields = local_spec("Reason", "", "Why it was entered in error", "textarea");

    done = false;
    res = CarasLabDBApp.pFormDialog("Withdraw an assignment", fields, header, @accept, ...
        [], 0, "app.colony.withdraw");
    if res.OK && done
        obj.pStatus("Assignment " + assignmentId + " (" + sid + " on " + code + ") withdrawn.");
        obj.refreshActiveTab();
    end

    function accepted = accept(values, formFig)
        accepted = false;
        reason = strtrim(string(values.Reason));
        if strlength(reason) == 0
            uialert(formFig, "Say why the assignment was entered in error.", "Withdraw an assignment");
            return
        end
        answer = uiconfirm(formFig, "Withdraw only an assignment entered in error (a wrong " + ...
            "animal or protocol, one made twice). It stays in the log, marked withdrawn with " + ...
            "this reason; if it is the subject's current one, the one before it is current " + ...
            "again. A withdrawal is permanent. To move the animal to another protocol, " + ...
            "assign that protocol instead.", "Withdraw assignment " + assignmentId, ...
            "Options", {'Withdraw', 'Go back'}, "DefaultOption", 2, "CancelOption", 2, ...
            "Icon", "warning");
        if ~strcmp(answer, 'Withdraw'), return; end
        try
            db.withdrawProtocolAssignment(id, reason);
        catch err
            if ~obj.pTellRefusal(err, formFig)
                uialert(formFig, string(err.message), "Withdraw an assignment");
            end
            return
        end
        done = true;
        accepted = true;
    end
end

% =============================================================================
function [ids, names] = local_people(db)
    %LOCAL_PEOPLE The people a litter can be claimed by: id and name.
    ids = strings(1, 0);
    names = strings(1, 0);
    try
        P = db.getPersons();
        ids = reshape(string(P.person_id), 1, []);
        names = reshape(string(P.full_name), 1, []);
        % two people of one name are told apart by their id
        [~, ~, k] = unique(names);
        dup = accumarray(k(:), 1) > 1;
        names(dup(k)) = names(dup(k)) + " (" + ids(dup(k)) + ")";
    catch
    end
end

function s = local_spec(arg, col, label, type, choices)
    arguments
        arg
        col
        label
        type
        choices string = strings(1, 0)
    end
    s = struct("Key", string(arg), "Arg", string(arg), "Col", string(col), ...
        "Label", string(label), "Type", string(type), ...
        "Choices", choices, "Value", string(missing), "Editable", true, ...
        "Placeholder", "", "ChoiceIcons", strings(1, 0));
end

function out = local_lookup(key, keys, values)
    %LOCAL_LOOKUP Translate between a dropdown's label and the key it stands for.
    idx = find(keys == string(key), 1);
    if isempty(idx)
        out = string(key);
    else
        out = values(idx);
    end
end

function v = local_scalar(colvals)
    if isempty(colvals), v = string(missing); return; end
    if iscell(colvals), v = colvals{1}; else, v = colvals(1); end
    if ischar(v)
        if isempty(v), v = string(missing); else, v = string(v); end
    end
end

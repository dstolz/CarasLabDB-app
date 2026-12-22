function o = batchConflict(typed, stored)
%BATCHCONFLICT A husbandry sheet that is stored already and differs from the screen.
%
%   o = CarasLabDBApp.batchConflict(typed, stored) compares the grid with
%   what an earlier save of it stored, after the database refused to write
%   the sheet again (CarasLabDB:idConflict; nothing was written then).
%   TYPED has one row per row of the grid, with the string columns
%   subject_id, at_text (yyyy-MM-dd HH:mm:ss), measure, weight_text,
%   water_text, health_status and notes. STORED has one row per stored event
%   of the grid, with the same columns but subject_id, and row (the row of
%   TYPED it is the reading of), same_time (whether it is at the time typed)
%   and state ("", or what became of it since); or it is [] when it could not
%   be read. A blank is "" or missing. O has
%
%       Kind    - "compared", or "unknown" when there is nothing to compare
%       NewRows - the rows of TYPED with a value and no stored event: they
%                 may be saved by themselves, once the person says so
%       Differ  - the rows of TYPED whose stored event is not what is typed
%                 (a row that is blank now is one)
%       Options - the choices offered; {} when "unknown"
%       Message - what the person is told, with every row of NewRows and
%                 Differ, stored against typed
%
%   A stored reading is never changed from the grid: it is corrected in the
%   event editor.
%
%   See also CARASLABDBAPP/SHOWHUSBANDRYENTRY, CARASLABDBAPP/BATCHOUTCOME.

    arguments
        typed table
        stored
    end

    o = struct("Kind", "unknown", "NewRows", zeros(0, 1), "Differ", zeros(0, 1), ...
        "Options", {{}}, "Message", "");
    intro = "Nothing was written now. An earlier save of this sheet is in the database, and " + ...
        "what is on the screen differs from it.";
    if ~istable(stored) || height(stored) == 0
        o.Message = intro + newline + newline + "What is stored could not be read. Press Save " + ...
            "again to look once more (nothing is written twice), or look on the Events tab.";
        return
    end
    o.Kind = "compared";

    differs = strings(1, 0);
    asTyped = strings(1, 0);
    missingLines = strings(1, 0);
    for r = 1:height(typed)
        now = local_values(typed, r);
        s = find(stored.row == r, 1);
        if isempty(s)
            if now ~= ""
                o.NewRows(end+1, 1) = r;
                missingLines(end+1) = typed.subject_id(r) + ":  " + now; %#ok<AGROW>
            end
            continue
        end
        was = local_values(stored, s);
        sameSheet = stored.same_time(s) && local_text(stored.measure(s)) == local_text(typed.measure(r));
        if sameSheet && local_sameValues(typed, r, stored, s)
            asTyped(end+1) = typed.subject_id(r) + local_state(stored.state(s)); %#ok<AGROW>
            continue
        end
        o.Differ(end+1, 1) = r;
        if now == ""
            now = "nothing";
        elseif ~sameSheet
            now = now + local_when(typed, r);
        end
        if ~sameSheet
            was = was + local_when(stored, s);
        end
        differs(end+1) = typed.subject_id(r) + ":  stored " + was + ...
            local_state(stored.state(s)) + "; on the screen " + now; %#ok<AGROW>
    end

    msg = intro;
    if ~isempty(differs)
        msg = msg + newline + newline + "Stored, but different on the screen:" + newline + ...
            strjoin(differs, newline) + newline + "To correct a stored reading, close this " + ...
            "window, select its event on the Events tab and press Edit / Supersede (Ctrl+D).";
    end
    if ~isempty(asTyped)
        msg = msg + newline + newline + "Stored as on the screen: " + strjoin(asTyped, ", ");
    end
    o.Options = {'Close', 'Keep editing'};
    if ~isempty(missingLines)
        o.Options = {'Save those not stored', 'Close', 'Keep editing'};
        first = o.NewRows(1);
        msg = msg + newline + newline + "Not stored:" + newline + strjoin(missingLines, newline) + ...
            newline + "'Save those not stored' writes these " + string(numel(o.NewRows)) + ...
            " reading(s) and no other" + local_when(typed, first) + ".";
    end
    o.Message = msg + newline + newline + "Close keeps what is stored and discards what is on the screen.";
end

% =============================================================================
function tf = local_sameValues(typed, r, stored, s)
    %LOCAL_SAMEVALUES Whether the four values of a row are the stored ones.
    tf = local_sameNumber(typed.weight_text(r), stored.weight_text(s)) ...
        && local_sameNumber(typed.water_text(r), stored.water_text(s)) ...
        && local_text(typed.health_status(r)) == local_text(stored.health_status(s)) ...
        && local_text(typed.notes(r)) == local_text(stored.notes(s));
end

function tf = local_sameNumber(a, b)
    %LOCAL_SAMENUMBER Whether two number texts are one number (1e-05 is 0.00001).
    a = local_text(a);
    b = local_text(b);
    tf = a == b || (a ~= "" && b ~= "" && ...
        CarasLabDBApp.parseNumber(a) == CarasLabDBApp.parseNumber(b));
end

function s = local_values(T, r)
    %LOCAL_VALUES The values of row R as one text ("" for none).
    parts = strings(1, 0);
    if local_text(T.weight_text(r)) ~= ""
        parts(end+1) = T.weight_text(r) + " g";
    end
    if local_text(T.water_text(r)) ~= ""
        parts(end+1) = "water " + T.water_text(r) + " ml";
    end
    if local_text(T.health_status(r)) ~= ""
        parts(end+1) = "health: " + T.health_status(r);
    end
    if local_text(T.notes(r)) ~= ""
        parts(end+1) = "note: " + T.notes(r);
    end
    s = "";
    if ~isempty(parts)
        s = strjoin(parts, "; ");
    end
end

function s = local_when(T, r)
    s = " at " + T.at_text(r) + ", measure '" + T.measure(r) + "'";
end

function s = local_state(state)
    s = "";
    if local_text(state) ~= ""
        s = " (" + state + ")";
    end
end

function s = local_text(s)
    %LOCAL_TEXT A text value with missing as "".
    if ismissing(s)
        s = "";
    end
end

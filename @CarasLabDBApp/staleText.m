function msg = staleText(what, message, changes, opts)
%STALETEXT What to tell a person whose save the database refused as stale.
%
%   msg = CarasLabDBApp.staleText(what, message, changes) words the error
%   CarasLabDB:rowChanged (MESSAGE) of an update of WHAT: for every column
%   that differs, what the form was loaded with, what the database holds now
%   and what was typed. CHANGES is the editor's struct array of what it was
%   about to write, with the fields Label, Old, New (text, as
%   CarasLabDBApp.confirmChanges takes them) and Col. It says that nothing
%   was written and what Reload form and Keep editing do.
%
%   Name=Value:
%       Show - @(col, value) giving the value as the person knows it (a
%              name for an id); the default shows the stored value.
%
%   No database and no window is needed.
%
%   See also CARASLABDBAPP/TELLSTALE, CARASLABDBAPP/ROWCHANGEDCOLUMNS.

    arguments
        what (1,1) string
        message (1,1) string
        changes struct
        opts.Show (1,1) function_handle = @(col, value) value
    end

    cols = strings(1, 0);
    for i = 1:numel(changes)
        cols(end+1) = string(changes(i).Col); %#ok<AGROW>
    end
    held = CarasLabDBApp.rowChangedColumns(message, cols);

    lines = strings(1, 0);
    anyTime = false;
    for h = reshape(held, 1, [])
        k = find(cols == h.Col, 1);
        now = h.Held;
        if ~ismissing(now)
            now = opts.Show(h.Col, now);
        end
        lines(end+1) = string(changes(k).Label) + ":  you started from " + string(changes(k).Old) + ...
            ", the database now holds " + CarasLabDBApp.formatValue(now) + ...
            ", you typed " + string(changes(k).New); %#ok<AGROW>
        anyTime = anyTime || ismember(h.Col, ["started_at", "ended_at"]);
    end

    msg = "Somebody changed this record while you had it open. Nothing was written." + ...
        newline + newline + what + ":" + newline;
    if isempty(lines)
        % for example a number expected to be new that is there by now
        msg = msg + regexprep(message, '^.*?was not changed:\s*', '');
    else
        msg = msg + strjoin(lines, newline);
    end
    others = strings(1, 0);
    for i = 1:numel(changes)
        if ~isempty(lines) && ~any(cols(i) == [held.Col])
            others(end+1) = string(changes(i).Label) + " = " + string(changes(i).New); %#ok<AGROW>
        end
    end
    if ~isempty(others)
        msg = msg + newline + newline + "Not written either: " + strjoin(others, "; ") + ".";
    end
    if anyTime
        msg = msg + newline + newline + "A time in the hour the clocks repeat in autumn can be " + ...
            "reported as changed when it was not: reload the form and check it.";
    end
    msg = msg + newline + newline + "Reload form: the form then shows what is stored, and " + ...
        "what you typed is dropped. Keep editing: what you typed stays in the form; it cannot " + ...
        "be saved over the other change until the form is reloaded.";
end

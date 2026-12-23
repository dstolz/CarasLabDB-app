function answer = checkUnchanged(fig, what, loaded, readFcn, changes, opts)
%CHECKUNCHANGED Before an edit is written, look that nobody else changed it.
%
%   answer = CarasLabDBApp.checkUnchanged(fig, what, loaded, readFcn, changes)
%   reads the row again with READFCN (the getter that gave LOADED, the row
%   the form was filled from) and compares the columns about to be written
%   (changes(i).Col; see CarasLabDBApp.rowConflicts). ANSWER is
%
%       "write"  - they hold what the form was loaded with;
%       "reload" - they do not, and the person chose to load the form again
%                  (what was typed is not kept);
%       "back"   - write nothing and keep the form: the person chose so, the
%                  row is gone, or it could not be read.
%
%   This is the early, friendly check, made before anything is sent. It does
%   not protect the write: a change can follow this read. What protects it is
%   the update's Expect= (CarasLabDBApp.expectedValues), compared by the
%   database in the statement that writes and shown by
%   CarasLabDBApp.tellStale.
%
%   Name=Value:
%       Show - @(col, value) giving the value as the person knows it (a
%              name for an id); the default shows the stored value.
%
%   See also CARASLABDBAPP/CONFIRMCHANGES, CARASLABDBAPP/CONFLICTTEXT.

    arguments
        fig (1,1) matlab.ui.Figure
        what (1,1) string
        loaded table
        readFcn (1,1) function_handle
        changes struct
        opts.Show (1,1) function_handle = @(col, value) value
    end

    answer = "back";
    try
        [conflicts, gone] = CarasLabDBApp.rowConflicts(loaded, readFcn(), string({changes.Col}));
    catch err
        uialert(fig, "Nothing was written: it could not be checked whether someone else " + ...
            "changed " + what + "." + newline + newline + string(err.message), "Not saved");
        return
    end
    if gone
        uialert(fig, "Nothing was written: " + what + " is no longer in the database " + ...
            "(deleted, or its key changed).", "Not saved");
        return
    end
    if isempty(conflicts)
        answer = "write";
        return
    end
    for i = 1:numel(conflicts)
        conflicts(i).Was = opts.Show(conflicts(i).Col, conflicts(i).Was);
        conflicts(i).Now = opts.Show(conflicts(i).Col, conflicts(i).Now);
    end
    choice = uiconfirm(fig, CarasLabDBApp.conflictText(what, conflicts, changes) + newline + newline + ...
        "Reload the form to see the current values (what you typed is not kept)?", ...
        "Changed by someone else", "Options", {'Reload form', 'Go back'}, ...
        "DefaultOption", 2, "CancelOption", 2, "Icon", "warning");
    if strcmp(choice, 'Reload form')
        answer = "reload";
    end
end

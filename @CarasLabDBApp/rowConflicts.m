function [conflicts, gone] = rowConflicts(loaded, now, cols)
%ROWCONFLICTS Which columns about to be written were changed since a form was loaded.
%
%   [conflicts, gone] = CarasLabDBApp.rowConflicts(loaded, now, cols)
%   compares, for the columns COLS only, the row LOADED (the one-row table
%   the form was filled from) with the row NOW (the same getter, read again
%   just before writing). GONE is true when NOW is not one row (deleted, or
%   its key changed). CONFLICTS is a struct array with Col, Was and Now (the
%   two values) for each column that differs. NULL (missing, NaN, NaT, [])
%   equals NULL; empty text is not NULL. Values that cannot be compared count
%   as different. A column neither row has is an error: it cannot be checked.
%
%   See also CARASLABDBAPP/CHECKUNCHANGED, CARASLABDBAPP/CONFLICTTEXT.

    arguments
        loaded table
        now table
        cols string
    end

    conflicts = struct("Col", {}, "Was", {}, "Now", {});
    gone = height(now) ~= 1;
    if gone
        return
    end
    for c = reshape(unique(cols(:), "stable"), 1, [])
        if ~ismember(c, string(loaded.Properties.VariableNames)) || ...
                ~ismember(c, string(now.Properties.VariableNames))
            error("CarasLabDBApp:unknownColumn", ...
                "Column %s cannot be checked for another person's change.", c);
        end
        a = local_value(loaded.(char(c)));
        b = local_value(now.(char(c)));
        if ~local_same(a, b)
            conflicts(end+1) = struct("Col", c, "Was", {a}, "Now", {b}); %#ok<AGROW>
        end
    end
end

% =============================================================================
function v = local_value(col)
    %LOCAL_VALUE The value of a one-row table column.
    if iscell(col)
        v = col{1};
    else
        v = col(1, :);
    end
    if ischar(v)
        v = string(v);
    end
end

function tf = local_same(a, b)
    na = local_isNull(a);
    nb = local_isNull(b);
    if na || nb
        tf = na && nb;
        return
    end
    try
        tf = isequaln(a, b);
    catch
        tf = false;
    end
end

function tf = local_isNull(v)
    tf = isempty(v) || (isscalar(v) && ismissing(v));
end

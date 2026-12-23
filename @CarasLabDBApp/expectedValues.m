function e = expectedValues(loadedRow, columns)
%EXPECTEDVALUES The values a form was loaded with, as the client's Expect= takes them.
%
%   e = CarasLabDBApp.expectedValues(loadedRow, columns) gives a struct with
%   a field for each name in COLUMNS (database column names), holding what
%   the one-row table LOADEDROW, as the getter read it when the form was
%   filled, has in that column. An update*(..., Expect=e) then writes only
%   while the row still holds it: the database compares, in the statement
%   that writes (CarasLabDB:rowChanged otherwise). Pass the columns about to
%   be written, never a whole row.
%
%   What is converted: NULL (missing, NaN, NaT, [], an empty cell) is passed
%   as "no value"; a time (started_at, ended_at), read back as an unzoned
%   local datetime, is given this computer's zone; the hours of a scan
%   directory are its window_start_text / window_end_text. A column LOADEDROW
%   does not have is an error: it cannot be checked, and nothing is written
%   without the check. No database and no window is needed.
%
%   See also CARASLABDBAPP/TELLSTALE, CARASLABDBAPP/CHECKUNCHANGED.

    arguments
        loadedRow table
        columns string
    end

    if height(loadedRow) ~= 1
        error("CarasLabDBApp:notOneRow", "The loaded record is not one row.");
    end
    vars = string(loadedRow.Properties.VariableNames);
    e = struct();
    for column = reshape(unique(columns(:), "stable"), 1, [])
        from = column;
        if ~ismember(from, vars) && ismember(column + "_text", vars)
            from = column + "_text";
        end
        if ~ismember(from, vars)
            error("CarasLabDBApp:unknownColumn", ...
                "Column %s was not loaded, so it cannot be checked for another person's change.", column);
        end
        v = loadedRow.(char(from));
        if iscell(v)
            v = v{1};
        else
            v = v(1, :);
        end
        if ischar(v)
            v = string(v);
        end
        e.(char(column)) = local_value(column, v);
    end
end

% =============================================================================
function v = local_value(column, v)
    %LOCAL_VALUE V, read from COLUMN, as Expect= takes that column.
    % isempty("") is false: an empty text that is stored is a value, not NULL
    absent = isempty(v) || (isscalar(v) && ismissing(v));
    switch column
        case {"started_at", "ended_at"}
            if absent || (isstring(v) && strlength(v) == 0)
                v = NaT;
                return
            end
            if ~isdatetime(v)
                v = datetime(v);
            end
            if isempty(v.TimeZone)
                v.TimeZone = "local";           % read back as this computer's local time
            end
        case {"date_of_birth", "started_on", "arrived_on", "retired_on", "born_on", ...
                "scheduled_wean_on", "approved_on", "expires_on"}
            if absent || (isstring(v) && strlength(v) == 0)
                v = NaT;
            end
        case {"storage_root_id", "litter_number", "n_pups", "approved_n", ...
                "scan_interval_min", "min_age_min", "pair_with"}
            if absent
                v = NaN;
            elseif isstring(v)
                v = CarasLabDBApp.parseNumber(v);
            end
        case "is_active"
            if absent
                v = NaN;
            elseif isstring(v)
                v = ismember(lower(strtrim(v)), ["t", "true", "1"]);
            else
                v = logical(v);
            end
        case {"window_start", "window_end"}
            if absent || (isstring(v) && strlength(v) == 0)
                v = string(missing);
            end
        otherwise                           % text, and the id of another record
            if absent
                v = string(missing);        % an empty text that is stored stays ""
            else
                v = string(v);
            end
    end
end

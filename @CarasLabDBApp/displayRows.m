function T = displayRows(T, tabKey, names)
%DISPLAYROWS A browse tab's rows as shown: the name in place of the id of another record.
%
%   shown = CarasLabDBApp.displayRows(T, tabKey, names) returns a copy of the
%   table T of the browse tab TABKEY in which every column that refers to
%   another record (CarasLabDBApp.referenceColumn) holds that record's name.
%   NAMES has a field for each kind of record that was read ("project",
%   "species", "root", "person", "session"), a struct with the string arrays
%   Id and Name of the same length. An id that NAMES does not have, a missing
%   value and every other column are as in T; a column in which no id has a
%   name is left as it is. T itself is what the editors and Export get: this
%   copy is only for the eye. No database and no window is needed.
%
%   See also CARASLABDBAPP/COLUMNHEADING, CARASLABDBAPP/APPLYFILTERS.

    arguments
        T table
        tabKey (1,1) string
        names (1,1) struct
    end

    if height(T) == 0
        return
    end
    for v = string(T.Properties.VariableNames)
        kind = CarasLabDBApp.referenceColumn(tabKey, v);
        if strlength(kind) == 0 || ~isfield(names, char(kind))
            continue
        end
        ref = names.(char(kind));
        text = local_text(T.(char(v)));
        [found, at] = ismember(lower(text), lower(ref.Id));
        if any(found)
            text(found) = ref.Name(at(found));
            T.(char(v)) = text;
        end
    end
end

% =============================================================================
function s = local_text(col)
    %LOCAL_TEXT A fetched id column as a string column vector (NULL -> missing).
    if iscell(col)
        s = strings(numel(col), 1);
        for i = 1:numel(col)
            v = col{i};
            if (isstring(v) && isscalar(v)) || (ischar(v) && ~isempty(v)) || ...
                    (isnumeric(v) && isscalar(v))
                s(i) = string(v);
            else
                s(i) = string(missing);
            end
        end
    else
        s = reshape(string(col), [], 1);
    end
end

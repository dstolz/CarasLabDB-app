function held = rowChangedColumns(message, columns)
%ROWCHANGEDCOLUMNS Which columns a CarasLabDB:rowChanged error says differ, and what they hold.
%
%   held = CarasLabDBApp.rowChangedColumns(message, columns) reads the
%   client's message: for each column of COLUMNS it names, a struct with Col
%   and Held, the text the database holds now (missing for NULL), in the
%   order of the message. Empty when the message names none. No database and
%   no window is needed.
%
%   See also CARASLABDBAPP/STALETEXT, CARASLABDBAPP/TELLSTALE.

    arguments
        message (1,1) string
        columns string
    end

    held = struct("Col", {}, "Held", {});
    body = char(message);
    % what follows the last column's value
    ends = [strfind(body, ' (as the database holds it now'), strfind(body, '. Nothing was written')];
    if ~isempty(ends)
        body = body(1:min(ends) - 1);
    end
    at = zeros(1, 0);
    from = zeros(1, 0);
    cols = strings(1, 0);
    for c = reshape(unique(columns(:), "stable"), 1, [])
        % after ": " or ". " or "; ", so that note is not found in limit_note
        [s, e] = regexp(body, ['(?<=[:.;] )' char(c) ' holds '], 'start', 'end', 'once');
        if ~isempty(s)
            at(end+1) = s; %#ok<AGROW>
            from(end+1) = e + 1; %#ok<AGROW>
            cols(end+1) = c; %#ok<AGROW>
        end
    end
    [at, order] = sort(at);
    from = from(order);
    cols = cols(order);
    for k = 1:numel(at)
        if k < numel(at)
            text = body(from(k):at(k+1) - 1);
        else
            text = body(from(k):end);
        end
        text = regexprep(text, '[;\s]+$', '');
        value = string(missing);
        if ~startsWith(text, 'no value (NULL)') && numel(text) >= 2
            value = string(text(2:end-1));      % between its quotes
        end
        held(end+1) = struct("Col", cols(k), "Held", value); %#ok<AGROW>
    end
end

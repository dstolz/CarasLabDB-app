function rows = shortcutRows(lines, always)
%SHORTCUTROWS The lines of a shortcut list as the rows of a two-column table.
%
%   rows = CarasLabDBApp.shortcutRows(lines, always) turns the lines that
%   showShortcutHelp keeps for one window into an n-by-2 string array: the
%   keys in the first column, what they do in the second. LINES are written
%   in two columns of text: the keys in the first 17 characters, what they
%   do after them; a line that begins with 17 spaces goes on from the line
%   above (its first column is empty here); the lines after the first empty
%   line are notes. ALWAYS are the lines every window has: they are put
%   with the keys, before the notes, and an empty row parts the two.
%
%   A note that is a sentence and not a label with its text has an empty
%   first column. Nothing of a line is changed but the spaces around its
%   two parts. Database-free and without a window.
%
%   See also CARASLABDBAPP/SHOWSHORTCUTHELP.

    arguments
        lines (:,1) string
        always (:,1) string = strings(0, 1)
    end

    blank = find(strlength(strtrim(lines)) == 0, 1);
    if isempty(blank)
        keys = lines;
        notes = strings(0, 1);
    else
        keys = lines(1:blank - 1);
        notes = lines(blank + 1:end);
    end
    rows = twoColumns([keys; always]);
    if ~isempty(notes)
        rows = [rows; ["", ""]; twoColumns(notes)];
    end
end

function rows = twoColumns(lines)
%TWOCOLUMNS One row for each line: its first 17 characters, and the rest.
    rows = strings(numel(lines), 2);
    for k = 1:numel(lines)
        whole = strtrim(lines(k));
        if strlength(whole) == 0
            continue                            % an empty line is an empty row
        end
        line = pad(lines(k), 18);
        head = extractBefore(line, 18);         % the first 17 characters
        rest = strtrim(extractAfter(line, 17));
        if endsWith(head, "  ") && strlength(rest) > 0
            rows(k, :) = [strtrim(head), rest];
        else
            rows(k, 2) = whole;                 % a sentence: it has no first column
        end
    end
end

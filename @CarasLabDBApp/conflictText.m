function msg = conflictText(what, conflicts, changes)
%CONFLICTTEXT Tell which fields someone else changed while a form was open.
%
%   msg = CarasLabDBApp.conflictText(what, conflicts, changes) writes the
%   message for the CONFLICTS of CarasLabDBApp.rowConflicts. WHAT names the
%   record; CHANGES is the editor's struct array with the fields Col and
%   Label, which gives each column the name the form shows.
%
%   See also CARASLABDBAPP/ROWCONFLICTS, CARASLABDBAPP/CHECKUNCHANGED.

    arguments
        what (1,1) string
        conflicts struct
        changes struct
    end

    lines = strings(1, 0);
    for i = 1:numel(conflicts)
        label = conflicts(i).Col;
        for k = 1:numel(changes)
            if string(changes(k).Col) == conflicts(i).Col
                label = string(changes(k).Label);
                break
            end
        end
        lines(end+1) = label + ":  you started from " + CarasLabDBApp.formatValue(conflicts(i).Was) + ...
            ", it is now " + CarasLabDBApp.formatValue(conflicts(i).Now); %#ok<AGROW>
    end
    msg = "Someone else changed " + what + " while this form was open. Nothing was written." + ...
        newline + newline + strjoin(lines, newline);
end

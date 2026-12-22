function o = batchOutcome(errorText, wanted, found)
%BATCHOUTCOME What a husbandry batch that raised an error left, and what may be done.
%
%   o = CarasLabDBApp.batchOutcome(errorText, wanted, found) judges the
%   subjects WANTED (a string array) against FOUND, the subjects that have a
%   husbandry event at the batch's exact time and measure now (a string
%   array, empty for none), or [] when the database could not be asked. An
%   error does not mean that nothing was stored: the reply to a commit can be
%   lost. O has
%
%       Kind    - "notSaved" no such event; "recorded" at least one subject
%                 has one; "unknown" the database could not be asked
%       Present - the subjects of FOUND
%       Rest    - the subjects of WANTED without one
%       Options - for "recorded", the choices offered before anything more is
%                 written: {'Write the rest', 'Write all again', 'Go back'},
%                 or {'Close', 'Write again', 'Go back'} when there is no rest
%       Message - what the person is told ("Nothing was saved" only when
%                 Kind is "notSaved")
%
%   See also CARASLABDBAPP/SHOWHUSBANDRYENTRY, CARASLABDBAPP/SAVEOUTCOME.

    arguments
        errorText (1,1) string
        wanted string
        found
    end

    wanted = reshape(wanted, [], 1);
    o = struct("Kind", "unknown", "Present", strings(0, 1), "Rest", wanted, ...
        "Options", {{}}, "Message", "");
    if ~isstring(found)
        o.Message = "It is not known whether anything was saved: the database could not be asked." + ...
            local_error(errorText) + newline + newline + ...
            "Press Save again to check; nothing is written until the database has answered. " + ...
            "If the connection does not come back, look on the Events tab before entering these again.";
        return
    end
    o.Present = unique(reshape(found, [], 1), "stable");
    o.Rest = wanted(~ismember(wanted, o.Present));
    if isempty(o.Present)
        o.Kind = "notSaved";
        o.Message = "Nothing was saved: " + errorText;
        return
    end
    o.Kind = "recorded";
    if isempty(o.Rest)
        o.Options = {'Close', 'Write again', 'Go back'};
    else
        o.Options = {'Write the rest', 'Write all again', 'Go back'};
    end
    o.Message = "A husbandry reading with this time and measure is in the database for:" + ...
        newline + newline + strjoin(o.Present, newline) + newline + newline + ...
        "It may be from the save that reported an error." + local_error(errorText);
end

% =============================================================================
function s = local_error(errorText)
    s = "";
    if strlength(errorText) > 0
        s = newline + newline + "The error was: " + errorText;
    end
end

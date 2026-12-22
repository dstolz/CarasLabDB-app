function o = batchOutcome(errorText, found)
%BATCHOUTCOME What to say after saving a husbandry sheet raised an error.
%
%   o = CarasLabDBApp.batchOutcome(errorText, found) judges a sheet whose
%   save raised ERRORTEXT. An error does not mean that nothing was stored:
%   the reply to a commit can be lost. FOUND is the subjects whose readings
%   (their event ids, minted by the grid) the database held when it was then
%   asked: a string array, empty for none, or [] when it could not be asked.
%   O has
%
%       Kind    - "unknown"  the database could not be asked;
%                 "none"     it holds no reading of the sheet now;
%                 "recorded" it holds some
%       Message - what the person is told: never that nothing was saved, and
%                 always that Save can be pressed again (the same ids are
%                 sent, so no reading is written twice)
%
%   A sheet that is stored and differs from the one sent
%   (CarasLabDB:idConflict) is CarasLabDBApp.batchConflict's.
%
%   See also CARASLABDBAPP/SHOWHUSBANDRYENTRY, CARASLABDBAPP/BATCHCONFLICT,
%   CARASLABDBAPP/SAVEOUTCOME.

    arguments
        errorText (1,1) string
        found
    end

    after = "";
    if ~isstring(found)
        o.Kind = "unknown";
        state = "It is not known whether the sheet was saved: the database could not be asked.";
        after = newline + newline + "If the connection does not come back, look on the Events tab " + ...
            "before entering these readings again.";
    elseif isempty(found)
        o.Kind = "none";
        state = "It is not certain whether the sheet was saved. The database holds none of its " + ...
            "readings at this moment.";
        after = newline + newline + "If the error is about a value or a subject, correct that first.";
    else
        o.Kind = "recorded";
        state = "Readings of this sheet are in the database for:" + newline + newline + ...
            strjoin(unique(reshape(found, [], 1), "stable"), newline);
    end
    o.Message = "Saving reported an error: " + errorText + newline + newline + state + ...
        newline + newline + "Press Save again to find out: it stores the sheet, or finds it " + ...
        "stored already. No reading is written twice." + after;
end

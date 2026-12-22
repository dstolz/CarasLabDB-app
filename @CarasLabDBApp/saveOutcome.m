function o = saveOutcome(errorText, eventId, found)
%SAVEOUTCOME What to say after writing an event raised an error.
%
%   o = CarasLabDBApp.saveOutcome(errorText, eventId, found) judges a failed
%   attempt to write event EVENTID, whose id the caller minted: an error does
%   not mean that nothing was stored (the reply to a commit can be lost).
%   FOUND is what the database answered when it was then asked for that id
%   (getEvents(EventId=eventId, ActiveOnly=false)), or [] when it could not
%   be asked. O has
%
%       Kind    - "saved"    the event is in the database: the form closes;
%                 "notSaved" it is not: the person may save again;
%                 "unknown"  the database could not be asked: the form stays
%                            open and the next save asks first
%       Message - what the person is told ("Nothing was saved" only when
%                 Kind is "notSaved")
%
%   See also CARASLABDBAPP/SHOWEVENTEDITOR, CARASLABDBAPP/BATCHOUTCOME.

    arguments
        errorText (1,1) string
        eventId (1,1) string
        found
    end

    if ~istable(found)
        o.Kind = "unknown";
        o.Message = "It is not known whether the event was saved: the database could not be asked." + ...
            newline + newline + errorText + newline + newline + ...
            "Press Save again to check; the same event id is used, so it cannot be recorded twice " + ...
            "from this form. If the connection does not come back, look for event " + eventId + ...
            " on the Events tab before entering it again.";
    elseif height(found) == 0
        o.Kind = "notSaved";
        o.Message = "Nothing was saved: " + errorText;
    else
        o.Kind = "saved";
        o.Message = "The event WAS saved, although saving it reported an error." + newline + newline + ...
            local_text(found, "event_type") + " event, occurred " + local_text(found, "occurred_at") + ...
            ", id " + eventId + "." + newline + newline + ...
            "Nothing more was written. If the form was changed after the first attempt, those " + ...
            "changes are not in it: correct the event." + newline + newline + "The error was: " + errorText;
    end
end

% =============================================================================
function s = local_text(T, name)
    %LOCAL_TEXT Column NAME of the first row of T as text ("?" when not given).
    s = "?";
    if ~ismember(name, string(T.Properties.VariableNames))
        return
    end
    v = T.(char(name));
    if iscell(v)
        v = v{1};
    else
        v = v(1);
    end
    if isdatetime(v)
        if ~isnat(v)
            s = string(v, "yyyy-MM-dd HH:mm:ss");
        end
    elseif ~isempty(v) && ~ismissing(string(v))
        s = string(v);
    end
end

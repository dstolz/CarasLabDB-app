function [offered, why] = colonyOffers(enteredIn, action, what)
%COLONYOFFERS Whether the app offers an entry, given where colony records are entered.
%
%   [offered, why] = CarasLabDBApp.colonyOffers(enteredIn, action, what)
%   ENTEREDIN is CarasLabDB.getColonyEntry's answer. While it is
%   "master_log" (until the lab's cut-over) the database refuses what the lab's master
%   log holds, and the app does not offer it; with any other answer
%   everything is offered. OFFERED is then true and WHY "", else WHY says the reason
%   to a person. ACTION and WHAT:
%
%       "add"       "subject", "pair", "litter", "protocol", "assignment",
%                   or an event type
%       "edit"      the Entity of a tab (CarasLabDBApp.pTabDefs), or an
%                   event type (a correction)
%       "withdraw"  "assignment"
%       "retract"   an event type
%       "field"     a column of lab.subject, of a recorded subject
%       "variable"  "<kind>:<name>", e.g. "subject:marking"
%
%   Anything it does not name is offered. The database decides in any case (its
%   lab.fn_colony_entry_guard holds the list this one follows): this only
%   says so before a person types. No database and no window is needed.
%
%   See also CARASLABDBAPP/ROWACTION, CARASLABDBAPP/REFUSALTEXT,
%   CARASLABDB/GETCOLONYENTRY.

    arguments
        enteredIn (1,1) string
        action (1,1) string {mustBeMember(action, ["add", "edit", "withdraw", "retract", ...
            "field", "variable"])}
        what (1,1) string
    end

    offered = true;
    why = "";
    if enteredIn ~= "master_log"
        return
    end

    there = " entered in the master log until cut-over";
    switch action
        case "add"
            held = ["subject", "pair", "litter", "protocol", "assignment", "birth", "endpoint"];
        case "edit"
            held = ["pair", "litter", "protocol", "assignment", "birth", "endpoint"];
        case "withdraw"
            held = "assignment";
        case "retract"
            held = ["birth", "endpoint"];
        case "field"
            held = ["project_id", "sex", "date_of_birth", "notes"];
        case "variable"
            held = ["subject:marking", "subject:lab member", "subject:slide box", ...
                "subject:housed with which non-littermates", "project:data log number"];
    end
    if ~ismember(what, held)
        return
    end

    offered = false;
    if ismember(action, ["field", "variable"])
        why = "This is" + there + "; it is copied in from it.";
    elseif ismember(what, ["birth", "endpoint"])
        why = "Births and endpoints are" + there + "; they are copied in from it.";
    else
        why = "Colony records are" + there + "; they are copied in from it. The approved " + ...
            "numbers are still set here: Protocol use tab, Edit / Supersede (Ctrl+D), or " + ...
            "select a protocol on the Protocols tab and press Add colony record… (Ctrl+Shift+B).";
    end
end

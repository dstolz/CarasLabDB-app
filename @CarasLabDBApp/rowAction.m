function [enabled, tip, label] = rowAction(action, entity)
%ROWACTION Whether a main-window button applies on a tab, and what it says there.
%
%   [enabled, tip, label] = CarasLabDBApp.rowAction(action, entity) for the
%   ACTION "edit", "tags", "variables", "locate", "copies", "disposition",
%   "retract" or "colony" on a tab whose rows are ENTITY (the Entity of the
%   tab definitions, CarasLabDBApp.pTabDefs; "" on the Custom SQL tab).
%   ENABLED is false where the action has no row it could act on, and TIP
%   then says why and where it works. LABEL is the button's text.
%
%   It goes by the tab only, never by the selection: with no row selected the
%   button is enabled and says "Select a row first." The shortcuts are not
%   affected either: on another tab they answer in an alert, as they always
%   did. No database and no window is needed.
%
%   See also CARASLABDBAPP/BUILDUI, CARASLABDBAPP/SHOWSHORTCUTHELP.

    arguments
        action (1,1) string {mustBeMember(action, ["edit", "tags", "variables", ...
            "locate", "copies", "disposition", "retract", "colony"])}
        entity (1,1) string
    end

    enabled = true;
    switch action
        case "edit"
            label = "Edit / Supersede";
            keys = " (Ctrl+D)";
            switch entity
                case {"project", "subject", "session", "protocol", "litter"}
                    tip = "Edit the selected " + entity + keys;
                case "pair"
                    tip = "Edit the selected breeder pair" + keys;
                case "usage"
                    tip = "Set the approved number of the selected row's protocol" + keys;
                case "event"
                    tip = "Correct the selected event: a corrected version supersedes it, " + ...
                        "and the original is kept" + keys;
                case "artifact"
                    enabled = false;
                    tip = "Artifacts are not edited. One that should never have been " + ...
                        "registered is retracted: Retract… (Ctrl+Delete)";
                case "assignment"
                    enabled = false;
                    tip = "An assignment is not edited: put the subject on another protocol " + ...
                        "(Add colony record…, Ctrl+Shift+B), or withdraw one entered in error " + ...
                        "(Withdraw…, Ctrl+Delete)";
                otherwise
                    enabled = false;
                    tip = "Edits the selected row of a browse tab" + keys;
            end

        case {"tags", "variables"}
            if action == "tags"
                label = "Tags…";
                keys = " (Ctrl+T)";
                what = "Tags of the selected ";
            else
                label = "Variables…";
                keys = " (Ctrl+L)";
                what = "Variables (named values) of the selected ";
            end
            enabled = ismember(entity, ["project", "subject", "session", "event", "artifact"]);
            if enabled
                tip = what + entity + keys;
            else
                tip = what + "project, subject, session, event or artifact" + keys + ...
                    ": the rows of this tab carry none";
            end

        case "locate"
            label = "Locate file…";
            enabled = entity == "artifact";
            tip = "Is the selected artifact's file where it is recorded? If it is " + ...
                "missing, find it by its contents (Ctrl+O)" + local_artifactsOnly(enabled);

        case "copies"
            label = "Copy of…";
            enabled = entity == "artifact";
            tip = "What the selected artifact's file is a copy of; mark it a copy of another " + ...
                "record of the same bytes (Ctrl+Shift+C)" + local_artifactsOnly(enabled);

        case "disposition"
            label = "File disposition…";
            enabled = entity == "artifact";
            tip = "Record that the selected artifact's file was replaced, moved, " + ...
                "deleted or restored (Ctrl+Shift+F)" + local_artifactsOnly(enabled);

        case "retract"
            label = "Retract…";
            keys = " (Ctrl+Delete)";
            if entity == "assignment"
                label = "Withdraw…";
                tip = "Withdraw the selected protocol assignment, entered in error; asks for " + ...
                    "the reason" + keys;
            elseif ismember(entity, ["event", "artifact"])
                tip = "Retract the selected " + entity + " that should never have been " + ...
                    "recorded; asks for the reason" + keys;
            else
                enabled = false;
                tip = "Only events and artifacts are retracted, and protocol assignments " + ...
                    "withdrawn: select one on its tab" + keys;
            end

        case "colony"
            label = "Add colony record…";
            keys = " (Ctrl+Shift+B)";
            switch entity
                case "protocol",   tip = "Add a protocol" + keys;
                case "pair",       tip = "Add a breeder pair" + keys;
                case "litter",     tip = "Add a litter, and its pups" + keys;
                case "assignment", tip = "Put a subject on a protocol" + keys;
                case "subject",    tip = "Put the selected subject on a protocol" + keys;
                case "usage"
                    tip = "Set an approved number of the selected row's protocol" + keys;
                otherwise
                    tip = "Add a protocol, a breeder pair or a litter, or put a subject on a " + ...
                        "protocol: it asks which" + keys;
            end
    end
end

function s = local_artifactsOnly(enabled)
    %LOCAL_ARTIFACTSONLY The end of a file action's tooltip off the Artifacts tab.
    s = "";
    if ~enabled
        s = ". Select a file on the Artifacts tab first";
    end
end

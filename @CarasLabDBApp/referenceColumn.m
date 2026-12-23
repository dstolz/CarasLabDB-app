function kind = referenceColumn(tabKey, column)
%REFERENCECOLUMN What record a column of a browse tab refers to, by id.
%
%   kind = CarasLabDBApp.referenceColumn(tabKey, column) is "project",
%   "species", "root" (a storage root), "person" or "session" when the column
%   COLUMN of the browse tab TABKEY holds the id of such a record, which the
%   table then shows by name (CarasLabDBApp.displayRows), and "" otherwise.
%   A tab's own key (the Projects tab's project_id, the Sessions tab's
%   session_id) is not a reference: it stays the id. No database and no
%   window is needed.

    arguments
        tabKey (1,1) string
        column (1,1) string
    end

    kind = "";
    switch column
        case "project_id"
            if tabKey ~= "projects", kind = "project"; end
        case "species_code"
            kind = "species";
        case "storage_root_id"
            kind = "root";
        case {"created_by", "recorded_by", "claimed_by", "assigned_by", "withdrawn_by"}
            kind = "person";
        case "session_id"
            if tabKey ~= "sessions", kind = "session"; end
    end
end

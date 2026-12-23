function s = kindWord(kind, withId)
%KINDWORD What the app calls a kind of row to a person.
%
%   s = CarasLabDBApp.kindWord(kind) is KIND ("event", "subject", ...) except
%   for "artifact", the database's word for a registered file: that is "file".
%   s = CarasLabDBApp.kindWord(kind, true) is for a text that quotes the
%   row's id, and says "file record" for an artifact.

    arguments
        kind (1,1) string
        withId (1,1) logical = false
    end

    s = kind;
    if kind == "artifact"
        s = "file";
        if withId
            s = "file record";
        end
    end
end

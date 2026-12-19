function problem = chatReadOnlyProblem(tools)
%CHATREADONLYPROBLEM Why the listed tools may not be given to the model ("" when they may).
%
%   problem = CarasLabDBApp.chatReadOnlyProblem(tools)
%
%   TOOLS are the tools the database tools' server lists (aisdk.MCPClient's
%   Tools; anything with Name and Annotations). The chat calls every tool
%   without asking, so it starts only when every one of them says that it
%   only reads: its Annotations hold readOnlyHint true. A tool without it --
%   a server older than the annotations, or another program named in
%   Settings -- stops the chat, and PROBLEM names it. No tools at all is a
%   problem too.
%
%   See also CARASLABDBAPP/SHOWCHATWINDOW, CARASLABDBCHATTOOL.

    arguments
        tools
    end

    problem = "";
    if isempty(tools)
        problem = "The database tools' server lists no tools.";
        return
    end
    bad = strings(1, 0);
    for k = 1:numel(tools)
        hints = tools(k).Annotations;
        if ~(isstruct(hints) && isscalar(hints) && isfield(hints, "readOnlyHint") ...
                && isequal(hints.readOnlyHint, true))
            bad(end+1) = string(tools(k).Name); %#ok<AGROW>
        end
    end
    if isempty(bad)
        return
    end
    shown = bad(1:min(numel(bad), 5));
    more = "";
    if numel(bad) > numel(shown)
        more = sprintf(" and %d more", numel(bad) - numel(shown));
    end
    problem = "Not every tool of the server says that it only reads (readOnlyHint): " + ...
        strjoin(shown, ", ") + more + ". The chat calls tools without asking, so it " + ...
        "starts only with a server whose every tool only reads. Check the server " + ...
        "command in Settings, or update the server (caraslabdb-mcp).";
end

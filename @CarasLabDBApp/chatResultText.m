function [text, isError] = chatResultText(result)
%CHATRESULTTEXT The text content of an MCP tool result, exactly as the server wrote it.
%
%   [text, isError] = CarasLabDBApp.chatResultText(result)
%
%   RESULT is what aisdk.MCPClient.callTool returns: the JSON-RPC result of
%   tools/call as jsondecode gave it, a struct with `content` (a struct
%   array, or a cell array of structs, each with `type` and, for "text",
%   `text`), and optionally `isError` and `structuredContent`.
%
%   TEXT is the text of the content items joined with newlines (the lab
%   database's server sends one item, the JSON of the rows). jsondecode
%   gives a JSON string back character for character, so TEXT is what the
%   server sent. ISERROR is true when the server marked the result as an
%   error (the text then says why).
%
%   `structuredContent` is never used: jsondecode has already decoded it into
%   MATLAB values, which can rename its keys and round its numbers (see
%   CarasLabDBChatTool). A result with an item that is not text (an image, a
%   resource) is an error rather than a result with a part left out, and so
%   is one with no text at all.
%
%   See also CARASLABDBCHATTOOL, CARASLABDBAPP/SHOWCHATWINDOW.

    arguments
        result
    end

    if ~isstruct(result) || ~isscalar(result) || ~isfield(result, "content")
        error("CarasLabDBApp:chatResult", ...
            "The database tools' server answered with something that is not a tool result.");
    end
    isError = isfield(result, "isError") && isequal(result.isError, true);

    items = result.content;
    if isstruct(items)
        items = num2cell(items);
    elseif ~iscell(items)
        items = {};
    end
    parts = strings(1, 0);
    others = strings(1, 0);
    for k = 1:numel(items)
        item = items{k};
        if isstruct(item) && isscalar(item) && isfield(item, "type") ...
                && string(item.type) == "text" && isfield(item, "text") ...
                && (ischar(item.text) || isstring(item.text))
            parts(end+1) = string(item.text); %#ok<AGROW>
        elseif isstruct(item) && isscalar(item) && isfield(item, "type")
            others(end+1) = string(item.type); %#ok<AGROW>
        else
            others(end+1) = "(unreadable)"; %#ok<AGROW>
        end
    end
    if ~isempty(others)
        error("CarasLabDBApp:chatResult", ...
            "The tool's result holds content that is not text (%s); it is not passed on.", ...
            strjoin(unique(others, "stable"), ", "));
    end
    if isempty(parts)
        error("CarasLabDBApp:chatResult", "The tool's result holds no text.");
    end
    text = strjoin(parts, newline);
end

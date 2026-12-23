function showChatWindow(obj)
%SHOWCHATWINDOW Ask the database questions in plain language; it only reads (Ctrl+Shift+A).
%
%   showChatWindow(obj)
%
%   A window, not modal, in which a language model answers questions about
%   the database with the tools of the lab database server's MCP server
%   (caraslabdb-mcp), which only read. The model is reached through the
%   MATLAB AI Agent SDK (the submodule external/matlab-ai-agent-sdk): an API
%   compatible with OpenAI's (Chat Completions or Responses) or Ollama, as
%   set in Settings. Opening it while one is open brings that window forward.
%
%   How it keeps to what is recorded:
%     - Nothing can be written. The server is started on this computer with
%       --require-read-only-role and the connection of a login that inherits
%       lab_ro (CarasLabDBApp.chatServerCommand); a login that can write is
%       refused on every call. The chat starts only when every tool the
%       server lists says that it only reads (CarasLabDBApp.chatReadOnlyProblem)
%       and a first call has been answered. The app's own connection is not
%       used, and the model is given no SQL.
%     - Every tool call is listed beside the conversation, numbered, with the
%       arguments sent and the result exactly as the server returned it; the
%       conversation marks where each call was made and says when a result
%       was cut short (truncated). Export (Ctrl+E) puts the calls and the
%       conversation in the base workspace.
%     - The model is given each result as the server's text, never as MATLAB
%       decoded and re-encoded it (CarasLabDBChatTool), so no digit and no
%       key is changed on the way.
%     - Its instructions (CarasLabDBApp.chatSystemPrompt) say to answer only
%       from the results and to give every value as returned. That is a
%       request, not a guarantee: the answers are the model's; the results
%       are the database's.
%
%   The API key is kept in the MATLAB vault (setSecret / getSecret, under the
%   name "CarasLabDBApp chat API key"), never in the app's settings, and is
%   set with API key…. Settings (obj.Prefs.Chat) hold the API, model, base
%   URL, the server's command, the read-only connection (no password: it
%   goes in the password file), the time-out and the rounds of tool calls
%   one question may take. The status line says where questions and results
%   are sent.
%
%   Ask (Enter) sends the question; Stop (Esc while asking) ends it when the
%   model next sends text or before the next tool call (a call already
%   running finishes first). A question that is stopped or fails is taken
%   out of what the model sees; the window keeps it, marked. New
%   conversation (Ctrl+N) starts again.
%
%   See also CARASLABDBCHATTOOL, CARASLABDBAPP.CHATSERVERCOMMAND,
%   CARASLABDBAPP.CHATRESULTTEXT, CARASLABDBAPP.CHATSETTINGSPROBLEM.

    arguments
        obj (1,1) CarasLabDBApp
    end

    WINDOW_TAG = "CarasLabDBApp:chat";
    SECRET = "CarasLabDBApp chat API key";      % its name in the MATLAB vault
    TITLE = "Ask the database";
    old = findall(groot, "Type", "figure", "Tag", WINDOW_TAG);
    if ~isempty(old)
        figure(old(1));                 % one chat window: bring it forward
        return
    end
    if isempty(meta.class.fromName("aisdk.AIAgent")) || ...
            isempty(meta.class.fromName("aisdk.tool.MCPTool"))
        uialert(obj.Fig, "The chat needs the MATLAB AI Agent SDK, the submodule " + ...
            "external/matlab-ai-agent-sdk of this app's repository. In the repository's " + ...
            "folder run" + newline + "    git submodule update --init" + newline + ...
            "and start the app again (startCarasLabDBApp).", TITLE);
        return
    end

    % ---- state shared by the nested functions --------------------------------
    mcp = [];               % aisdk.MCPClient: the server's process
    agent = [];             % aisdk.AIAgent
    firstMessages = [];     % the agent's messages before any question
    calls = struct("Number", {}, "Time", {}, "Tool", {}, "Arguments", {}, ...
        "Text", {}, "IsError", {}, "Rows", {}, "Note", {});
    busy = false;
    stopRequested = false;
    closeRequested = false;
    convoBase = "";         % the conversation up to the answer being written
    answerBuf = "";         % the answer being written (streamed text, tool marks)
    lastPaint = tic;

    s0 = obj.Prefs.Chat;
    if strlength(strtrim(string(s0.Connection))) == 0
        % A start for the form: where the app itself connects, without a login.
        c = obj.Prefs.Connection;
        s0.Connection = sprintf("host=%s port=%d dbname=%s user=", ...
            string(c.Server), round(double(c.Port)), string(c.DatabaseName));
        obj.Prefs.Chat.Connection = s0.Connection;
    end

    % ---- window -------------------------------------------------------------
    pos = s0.Geometry;
    if isempty(pos) || numel(pos) ~= 4
        pos = local_center(1190, 680);
    end
    f = uifigure("Name", TITLE + " (read-only)", "Tag", WINDOW_TAG, ...
        "Position", reshape(double(pos), 1, 4), ...
        "KeyPressFcn", @(~,e) onKey(e), ...
        "CloseRequestFcn", @(~,~) onClose(), ...
        "DeleteFcn", @(~,~) disconnect());
    look = CarasLabDBApp.themeColors(f);        % the window's theme: light or dark
    g = uigridlayout(f, [4 1]);
    g.RowHeight = {40, '1x', 30, 30};
    g.ColumnWidth = {'1x'};
    g.Padding = [10 10 10 10];
    g.RowSpacing = 6;

    statusLbl = uilabel(g, "Text", "Starting…", "WordWrap", "on", ...
        "FontColor", look.Note);

    body = uigridlayout(g, [1 2]);
    body.ColumnWidth = {'1.3x', '1x'};
    body.Padding = [0 0 0 0];
    body.ColumnSpacing = 8;
    convoArea = uitextarea(body, "Editable", "off", "Value", {''}, ...
        "Tooltip", "The conversation. An answer is the model's account of the " + ...
        "results listed on the right; check its values there.");
    rg = uigridlayout(body, [3 1]);
    rg.RowHeight = {20, '1x', '1.4x'};
    rg.Padding = [0 0 0 0];
    rg.RowSpacing = 4;
    uilabel(rg, "Text", "Tool calls, and their results as the database returned them", ...
        "FontWeight", "bold");
    resTbl = uitable(rg, "RowName", {}, "ColumnName", {'#', 'Tool', 'Rows', 'Note'}, ...
        "ColumnWidth", {36, 'auto', 56, 'auto'}, "ColumnSortable", false, ...
        "SelectionType", "row", "Multiselect", "off", "Data", cell(0, 4), ...
        "CellSelectionCallback", @(~,e) onPickCall(e));
    resText = uitextarea(rg, "Editable", "off", "Value", {''}, ...
        "Tooltip", "The selected call: the arguments sent and the result exactly as " + ...
        "the server returned it. The text can be selected and copied.");

    askRow = uigridlayout(g, [1 3]);
    askRow.ColumnWidth = {'1x', 80, 80};
    askRow.Padding = [0 0 0 0];
    askField = uieditfield(askRow, "text", "Enable", "off", ...
        "Placeholder", "Ask a question about the database, then Enter", ...
        "ValueChangedFcn", @(~,~) ask());
    askBtn = CarasLabDBApp.withIcon(uibutton(askRow, "Text", "Ask", "FontWeight", "bold", "Enable", "off", ...
        "Tooltip", "Ask the question (Enter)", ...
        "ButtonPushedFcn", @(~,~) ask()), "ask");
    stopBtn = CarasLabDBApp.withIcon(uibutton(askRow, "Text", "Stop", "Enable", "off", ...
        "Tooltip", "Stop the question being answered (Esc)", ...
        "ButtonPushedFcn", @(~,~) onStop()), "stop");

    foot = uigridlayout(g, [1 8]);
    foot.ColumnWidth = {'1x', 144, 120, 100, 104, 98, 74, 64};
    foot.ColumnSpacing = 6;
    foot.Padding = [0 0 0 0];
    uilabel(foot, "Text", "Answers come from a language model: check every value " + ...
        "against the results.", "FontColor", look.Hint);
    newBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "New conversation", ...
        "Tooltip", "Start again: the model forgets the questions so far (Ctrl+N)", ...
        "ButtonPushedFcn", @(~,~) onNew()), "new");
    exportBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "Export → WS", ...
        "Tooltip", "Put the tool calls (chatResults) and the conversation " + ...
        "(chatConversation) in the base workspace (Ctrl+E)", ...
        "ButtonPushedFcn", @(~,~) onExport()), "export");
    keyBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "API key…", ...
        "Tooltip", "Set the API key, kept in your MATLAB vault", ...
        "ButtonPushedFcn", @(~,~) onApiKey()), "key");
    setBtn = CarasLabDBApp.withIcon(uibutton(foot, "Text", "Settings…", ...
        "Tooltip", "The model, the database tools' server and the read-only connection", ...
        "ButtonPushedFcn", @(~,~) onSettings()), "settings");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Shortcuts", "Tooltip", "Keyboard shortcuts (Ctrl+?)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.showShortcutHelp(f, "chat")), "keyboard");
    CarasLabDBApp.withIcon(uibutton(foot, "Text", "Help", ...
        "Tooltip", "More about this window, in the web browser (F1)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.openHelp("app.chat", f)), "help");
    uibutton(foot, "Text", "Close", "Tooltip", "Close (Esc)", ...
        "ButtonPushedFcn", @(~,~) onClose());

    drawnow;
    if strlength(CarasLabDBApp.chatSettingsProblem(obj.Prefs.Chat)) == 0
        connect();
    elseif ~onSettings() && isvalid(f)   % the first time: nothing is set yet
        connect();                  % cancelled: says what is missing
    end
    return

    % ---- starting ------------------------------------------------------------
    function connect()
        %CONNECT Start the server, check its tools, make the model's client.
        disconnect();
        s = obj.Prefs.Chat;
        problem = CarasLabDBApp.chatSettingsProblem(s);
        if strlength(problem) > 0
            setReady(false, "Not ready: " + problem + " (Settings…)");
            return
        end
        key = "";
        try
            if isSecret(SECRET)
                key = string(getSecret(SECRET));
            end
        catch keyErr
            setReady(false, "Not ready: the API key could not be read from your " + ...
                "MATLAB vault: " + string(keyErr.message));
            return
        end
        if string(s.Api) ~= "ollama" && strlength(key) == 0
            setReady(false, "Not ready: no API key. Set it with API key… (it is kept " + ...
                "in your MATLAB vault, not in the app's settings).");
            return
        end

        setStatus("Starting the database tools: " + string(s.ServerCommand) + " …");
        drawnow;
        try
            mcp = aisdk.MCPClient(CarasLabDBApp.chatServerCommand(s), ...
                Transport="stdio", TimeOut=double(s.TimeOut));
            serverTools = mcp.Tools;
        catch startErr
            disconnect();
            setReady(false, "Not ready: the database tools' server did not start (" + ...
                string(s.ServerCommand) + "): " + string(startErr.message));
            return
        end
        problem = CarasLabDBApp.chatReadOnlyProblem(serverTools);
        if strlength(problem) > 0
            disconnect();
            setReady(false, "Not ready: " + problem);
            return
        end
        % One call before the first question: the server refuses a login that
        % can write (--require-read-only-role), and a wrong connection shows
        % here rather than in the middle of an answer.
        try
            [probeName, probeArgs] = local_probe(serverTools);
            result = mcp.callTool(probeName, probeArgs{:});
            [probeText, probeFailed] = CarasLabDBApp.chatResultText(result);
            if probeFailed
                error("CarasLabDBApp:chatRefused", "%s", probeText);
            end
        catch probeErr
            disconnect();
            setReady(false, "Not ready: the database tools could not read: " + ...
                string(probeErr.message));
            return
        end

        tools = CarasLabDBChatTool.fromServer(serverTools, @callText);
        args = {"TimeOut", double(s.TimeOut), "StreamFcn", @onToken};
        if strlength(strtrim(string(s.BaseURL))) > 0
            args = [args, {"BaseURL", strtrim(string(s.BaseURL))}];
        end
        if strlength(key) > 0
            args = [args, {"APIKey", key}];
        end
        key = ""; %#ok<NASGU> the client keeps it; this copy is not needed
        try
            client = aisdk.LLMClient(string(s.Api), strtrim(string(s.Model)), args{:});
            agent = aisdk.AIAgent(client, SystemPrompt=CarasLabDBApp.chatSystemPrompt(), ...
                Tools=tools, DisplayMode="off", MaxIterations=double(s.MaxIterations));
            firstMessages = agent.Messages;
        catch clientErr
            disconnect();
            setReady(false, "Not ready: the model's client could not be made: " + ...
                string(clientErr.message));
            return
        end
        setReady(true, local_readyText(s));
    end

    function disconnect()
        %DISCONNECT Forget the model's client and stop the server's process.
        agent = [];
        firstMessages = [];
        if ~isempty(mcp)
            try
                if isvalid(mcp)
                    delete(mcp);
                end
            catch
            end
        end
        mcp = [];
    end

    % ---- asking --------------------------------------------------------------
    function ask()
        %ASK Send the question in the field to the model (Enter, Ask).
        if busy || ~isvalid(f)
            return
        end
        q = strtrim(string(askField.Value));
        if strlength(q) == 0
            return
        end
        if isempty(agent)
            uialert(f, "The chat is not ready. " + string(statusLbl.Text), TITLE);
            return
        end
        askField.Value = "";
        setBusy(true);
        stopRequested = false;
        convoBase = local_join(convoBase, "You: " + q) + newline + "Model: ";
        answerBuf = "";
        paint(true);

        before = agent.Messages;
        lastwarn("", "");
        failed = "";
        try
            response = run(agent, q);
            if strlength(strtrim(answerBuf)) == 0
                answerBuf = string(response);       % nothing was streamed
            end
        catch runErr
            % The question never happened, as far as the model is concerned.
            agent.Messages = before;
            if stopRequested
                failed = "(Stopped. This question and its partial answer are not part " + ...
                    "of what the model sees from now on.)";
            else
                failed = "(Error: " + string(runErr.message) + " This question is not " + ...
                    "part of what the model sees from now on.)";
            end
        end
        if strlength(failed) == 0 && stopRequested
            % Stop was pressed, but the model finished without sending more
            % text (a tool call was refused instead): still a stopped question.
            agent.Messages = before;
            failed = "(Stopped. This question and its answer are not part of what " + ...
                "the model sees from now on.)";
        end
        [~, warnId] = lastwarn();
        if strlength(failed) == 0 && string(warnId) == "aiAgent:MaxIterationsReached"
            failed = "(The model reached the limit of " + string(obj.Prefs.Chat.MaxIterations) + ...
                " rounds of tool calls; the answer may be incomplete.)";
        end
        if strlength(failed) > 0
            answerBuf = local_join(answerBuf, failed);
        end
        convoBase = convoBase + answerBuf + newline + newline;
        answerBuf = "";
        setBusy(false);
        if isvalid(f)
            paint(true);
        end
        if closeRequested
            onClose();
        elseif isvalid(f)
            try
                focus(askField);
            catch
            end
        end
    end

    function onToken(token)
        %ONTOKEN The model's text as it arrives (the client's StreamFcn).
        if stopRequested || ~isvalid(f)
            error("CarasLabDBApp:chatStopped", "Stopped.");
        end
        answerBuf = answerBuf + string(token);
        paint(false);
    end

    function text = callText(name, varargin)
        %CALLTEXT Call the server's tool NAME; the result's text, as the server wrote it.
        %   The function behind every CarasLabDBChatTool. Each call is listed
        %   and marked in the conversation; a result the server marks as an
        %   error is thrown, so that the model is told it is one.
        if stopRequested || ~isvalid(f)
            error("CarasLabDBApp:chatStopped", "Stopped before the next tool call.");
        end
        % The arguments as aisdk.MCPClient.callTool encodes and sends them.
        sentArgs = struct();
        for i = 1:2:numel(varargin)
            sentArgs.(varargin{i}) = varargin{i+1};
        end
        sent = string(jsonencode(sentArgs));
        n = numel(calls) + 1;
        setStatus("Reading: #" + n + " " + name + " " + sent);
        drawnow;
        try
            result = mcp.callTool(name, varargin{:});
            [text, isError] = CarasLabDBApp.chatResultText(result);
        catch callErr
            text = string(callErr.message);
            isError = true;
        end
        [rows, note] = local_describe(text, isError);
        calls(n) = struct("Number", n, "Time", datetime("now", "TimeZone", "local"), ...
            "Tool", string(name), "Arguments", sent, "Text", text, "IsError", isError, ...
            "Rows", rows, "Note", note);
        if isvalid(f)
            resTbl.Data = [resTbl.Data; {n, char(name), char(rows), char(note)}];
            mark = "[#" + n + " " + name;
            if strlength(rows) > 0, mark = mark + ": " + rows + " rows"; end
            if strlength(note) > 0, mark = mark + ", " + note; end
            answerBuf = local_join(answerBuf, mark + "]") + newline;
            paint(true);
            setStatus(local_readyText(obj.Prefs.Chat));
        end
        if isError
            error("CarasLabDBApp:chatToolError", "%s", text);
        end
    end

    function onStop()
        %ONSTOP Stop the question being answered (Esc, Stop).
        if busy
            stopRequested = true;
            setStatus("Stopping…");
        end
    end

    % ---- the other buttons ---------------------------------------------------
    function onNew()
        %ONNEW New conversation (Ctrl+N): the model forgets the questions so far.
        if busy
            return
        end
        clearConversation();
        if isempty(agent)
            connect();              % not ready yet: try again
        else
            agent.Messages = firstMessages;
        end
    end

    function clearConversation()
        convoBase = "";
        answerBuf = "";
        calls = calls([]);
        if isvalid(f)
            resTbl.Data = cell(0, 4);
            resText.Value = {''};
            paint(true);
        end
    end

    function onExport()
        %ONEXPORT The tool calls and the conversation to the base workspace (Ctrl+E).
        if busy
            return
        end
        assignin("base", "chatResults", calls);
        assignin("base", "chatConversation", convoBase);
        setStatus(sprintf("Exported to the base workspace: chatResults (%d tool calls, " + ...
            "each result as the server returned it) and chatConversation.", numel(calls)));
    end

    function onApiKey()
        %ONAPIKEY Set the API key in the MATLAB vault, then start again.
        if busy
            return
        end
        try
            if isSecret(SECRET)
                setSecret(SECRET, Overwrite=true);
            else
                setSecret(SECRET);
            end
        catch keyErr
            uialert(f, "The key was not stored: " + string(keyErr.message), "API key");
            return
        end
        connect();
    end

    function changed = onSettings()
        %ONSETTINGS The chat's settings; the chat starts again after OK.
        changed = false;
        if busy
            return
        end
        s = obj.Prefs.Chat;
        specs = struct("Key", {}, "Label", {}, "Type", {}, "Choices", {}, ...
            "Value", {}, "Editable", {}, "Placeholder", {});
        specs(end+1) = local_spec("Api", "API", "enum", s.Api, ...
            ["openai", "openai-responses", "ollama"], "");
        specs(end+1) = local_spec("Model", "Model", "text", s.Model, [], ...
            "the model's name, as the API spells it");
        specs(end+1) = local_spec("BaseURL", "Base URL", "text", s.BaseURL, [], ...
            "empty: the API's own address");
        specs(end+1) = local_spec("ServerCommand", "Database tools", "text", ...
            s.ServerCommand, [], "caraslabdb-mcp, or its full path");
        specs(end+1) = local_spec("Connection", "Read-only connection", "text", ...
            s.Connection, [], "host=labserver dbname=lab user=lab_chat (no password)");
        specs(end+1) = local_spec("TimeOut", "Time-out (s)", "number", s.TimeOut, [], "");
        specs(end+1) = local_spec("MaxIterations", "Rounds of tool calls", "number", ...
            s.MaxIterations, [], "");
        out = CarasLabDBApp.pFormDialog("Chat settings", specs, ...
            "The password of the read-only login goes in your password file, never here.", ...
            @accept, [], 0, "app.chat.settings");
        if ~out.OK || ~isvalid(f)
            return
        end
        v = out.Values;
        for k = ["Api", "Model", "BaseURL", "ServerCommand", "Connection", "TimeOut", ...
                "MaxIterations"]
            if isstring(v.(k))
                obj.Prefs.Chat.(k) = strtrim(v.(k));
            else
                obj.Prefs.Chat.(k) = v.(k);
            end
        end
        obj.savePrefs();
        changed = true;
        clearConversation();        % another model or server: start afresh
        connect();

        function accepted = accept(values, formFig)
            trial = obj.Prefs.Chat;
            for kk = ["Api", "Model", "BaseURL", "ServerCommand", "Connection", ...
                    "TimeOut", "MaxIterations"]
                trial.(kk) = values.(kk);
            end
            why = CarasLabDBApp.chatSettingsProblem(trial);
            accepted = strlength(why) == 0;
            if ~accepted
                uialert(formFig, why, "Chat settings");
            end
        end
    end

    function onPickCall(e)
        %ONPICKCALL Show the selected call's arguments and result in full.
        if isempty(e.Indices)
            return
        end
        k = e.Indices(1, 1);
        if k < 1 || k > numel(calls)
            return
        end
        entry = calls(k);
        head = "#" + entry.Number + "  " + entry.Tool + "  (" + ...
            string(entry.Time, "yyyy-MM-dd HH:mm:ss") + ")";
        if entry.IsError
            head = head + "  -- the server reported an error";
        end
        resText.Value = cellstr(splitlines(head + newline + newline + ...
            "Arguments sent:" + newline + entry.Arguments + newline + newline + ...
            "Result, as the server returned it:" + newline + entry.Text));
    end

    function onKey(e)
        %ONKEY Esc stops a question, or closes; Ctrl+N, Ctrl+E; Ctrl+? lists them.
        mods = string(e.Modifier);
        ctrl = any(mods == "control") || any(mods == "command");
        key  = string(e.Key);
        if ctrl && (ismember(key, ["slash", "questionmark", "help"]) || ...
                string(e.Character) == "?")
            CarasLabDBApp.showShortcutHelp(f, "chat");
        elseif key == "f1"
            CarasLabDBApp.openHelp("app.chat", f);
        elseif key == "escape"
            if busy
                onStop();
            else
                onClose();
            end
        elseif key == "n" && ctrl
            onNew();
        elseif key == "e" && ctrl
            onExport();
        end
    end

    function onClose()
        %ONCLOSE Close the window; the server's process is stopped with it.
        if busy
            stopRequested = true;       % ask() closes once the question has stopped
            closeRequested = true;
            setStatus("Stopping, then closing…");
            return
        end
        if isvalid(f)
            try
                obj.Prefs.Chat.Geometry = f.Position;
                obj.savePrefs();
            catch
            end
        end
        disconnect();
        if isvalid(f)
            delete(f);
        end
    end

    % ---- display -------------------------------------------------------------
    function paint(force)
        %PAINT Show the conversation; at most ten times a second unless FORCE.
        if ~isvalid(f)
            return
        end
        if force || toc(lastPaint) > 0.1
            convoArea.Value = cellstr(splitlines(convoBase + answerBuf));
            try
                scroll(convoArea, "bottom");
            catch
            end
            lastPaint = tic;
        end
        drawnow limitrate;          % also lets Stop and Close be pressed
    end

    function setStatus(text)
        if isvalid(f)
            statusLbl.Text = char(text);
        end
    end

    function setReady(ready, text)
        setStatus(text);
        if isvalid(f)
            askField.Enable = local_onOff(ready);
            askBtn.Enable = local_onOff(ready);
            if ~ready
                statusLbl.FontColor = look.Error;
            else
                statusLbl.FontColor = look.Note;
            end
        end
    end

    function setBusy(tf)
        busy = tf;
        if ~isvalid(f)
            return
        end
        askField.Enable = local_onOff(~tf);
        askBtn.Enable = local_onOff(~tf);
        stopBtn.Enable = local_onOff(tf);
        newBtn.Enable = local_onOff(~tf);
        exportBtn.Enable = local_onOff(~tf);
        keyBtn.Enable = local_onOff(~tf);
        setBtn.Enable = local_onOff(~tf);
        if tf
            setStatus("Asking… (Stop or Esc to stop)");
        else
            setStatus(local_readyText(obj.Prefs.Chat));
        end
    end
end

% =============================================================================
function [name, args] = local_probe(serverTools)
    %LOCAL_PROBE The first listed tool that needs no argument, with limit 1 if it takes one.
    for k = 1:numel(serverTools)
        schema = serverTools(k).InputSchema;
        if isstruct(schema) && isfield(schema, "required") && ~isempty(schema.required)
            continue
        end
        name = string(serverTools(k).Name);
        args = {};
        if isstruct(schema) && isfield(schema, "properties") && isstruct(schema.properties) ...
                && isfield(schema.properties, "limit")
            args = {"limit", 1};
        end
        return
    end
    error("CarasLabDBApp:chatProbe", "The server lists no tool that can be called without arguments.");
end

function [rows, note] = local_describe(text, isError)
    %LOCAL_DESCRIBE For the list of calls: how many rows, and whether the result was cut short.
    %   Only the envelope's row_count and truncated are read; the rows are
    %   shown as the server's text, never from this decoding.
    rows = "";
    note = "";
    if isError
        note = "error";
        return
    end
    try
        d = jsondecode(char(text));
    catch
        return
    end
    if isstruct(d) && isscalar(d) && isfield(d, "row_count") && isnumeric(d.row_count)
        rows = string(d.row_count);
        if isfield(d, "truncated") && isequal(d.truncated, true)
            note = "TRUNCATED: more rows matched";
        end
    elseif isstruct(d) && isscalar(d)
        rows = "1";
    end
end

function text = local_readyText(s)
    %LOCAL_READYTEXT What the chat reads, with which model, and where the data goes.
    url = strtrim(string(s.BaseURL));
    if strlength(url) == 0
        switch string(s.Api)
            case "ollama"
                url = "127.0.0.1:11434 (this computer)";
            otherwise
                url = "https://api.openai.com/v1";
        end
    end
    text = "Reading, read-only, as " + strtrim(string(s.Connection)) + ...
        ". Model " + strtrim(string(s.Model)) + " (" + string(s.Api) + "). Your questions " + ...
        "and the rows the tools return are sent to " + url + ".";
end

function s = local_spec(key, label, type, value, choices, placeholder)
    s = struct("Key", string(key), "Label", string(label), "Type", string(type), ...
        "Choices", string(choices), "Value", value, "Editable", true, ...
        "Placeholder", string(placeholder));
end

function out = local_join(a, b)
    %LOCAL_JOIN A, then B on a line of its own.
    if strlength(a) == 0 || endsWith(a, newline)
        out = a + b;
    else
        out = a + newline + b;
    end
end

function v = local_onOff(tf)
    if tf
        v = "on";
    else
        v = "off";
    end
end

function pos = local_center(w, h)
    su = get(groot, "ScreenSize");
    pos = [su(3)/2 - w/2, su(4)/2 - h/2, w, h];
end

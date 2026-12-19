function problem = chatSettingsProblem(s)
%CHATSETTINGSPROBLEM Why the chat's settings cannot be used ("" when they can).
%
%   problem = CarasLabDBApp.chatSettingsProblem(s)
%
%   S is the chat's settings (obj.Prefs.Chat): Api, Model, BaseURL,
%   ServerCommand, Connection, TimeOut, MaxIterations. Checked:
%     Api            "openai", "openai-responses" or "ollama" (the APIs of the
%                    MATLAB AI Agent SDK; "openai" is any API compatible
%                    with OpenAI's Chat Completions, given its BaseURL)
%     Model          given (no model is chosen for you)
%     BaseURL        empty (the API's own address) or one address with no
%                    spaces; for the OpenAI APIs it starts http:// or https://
%     ServerCommand  given: the program that serves the database tools
%                    (caraslabdb-mcp, or its full path)
%     Connection     CarasLabDBApp.chatConnectionProblem
%     TimeOut        seconds, more than 0
%     MaxIterations  a whole number from 1 to 50: the rounds of tool calls
%                    one question may take
%
%   See also CARASLABDBAPP/SHOWCHATWINDOW, CARASLABDBAPP.CHATCONNECTIONPROBLEM.

    arguments
        s (1,1) struct
    end

    problem = "";
    need = ["Api", "Model", "BaseURL", "ServerCommand", "Connection", "TimeOut", "MaxIterations"];
    missing = need(~isfield(s, need));
    if ~isempty(missing)
        problem = "The chat's settings lack " + strjoin(missing, ", ") + ".";
        return
    end
    api = string(s.Api);
    if ~isscalar(api) || ~ismember(api, ["openai", "openai-responses", "ollama"])
        problem = "API must be openai, openai-responses or ollama.";
        return
    end
    if strlength(strtrim(string(s.Model))) == 0
        problem = "Give the model's name, as the API spells it.";
        return
    end
    url = strtrim(string(s.BaseURL));
    if strlength(url) > 0
        if ~isempty(regexp(url, "\s", "once"))
            problem = "The base URL must be one address, without spaces.";
            return
        end
        if api ~= "ollama" && isempty(regexp(url, "^https?://", "once", "ignorecase"))
            problem = "The base URL must start with https:// (or http://).";
            return
        end
    end
    if strlength(strtrim(string(s.ServerCommand))) == 0
        problem = "Give the command of the database tools' server (caraslabdb-mcp, " + ...
            "or its full path).";
        return
    end
    problem = CarasLabDBApp.chatConnectionProblem(string(s.Connection));
    if strlength(problem) > 0
        return
    end
    t = s.TimeOut;
    if ~(isnumeric(t) && isscalar(t) && isfinite(t) && t > 0)
        problem = "The time-out must be a number of seconds, more than 0.";
        return
    end
    m = s.MaxIterations;
    if ~(isnumeric(m) && isscalar(m) && isfinite(m) && m == round(m) && m >= 1 && m <= 50)
        problem = "The rounds of tool calls must be a whole number from 1 to 50.";
    end
end

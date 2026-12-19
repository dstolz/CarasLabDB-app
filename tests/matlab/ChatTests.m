classdef ChatTests < matlab.unittest.TestCase
%CHATTESTS The chat's rules, without a database, a model or a network.
%
%   What the model is given of a tool's result is the server's text, byte
%   for byte: CarasLabDB.chatResultText takes it from the result as
%   aisdk.MCPClient decodes it, CarasLabDBChatTool returns it, and the
%   request the MATLAB AI Agent SDK would send to the model's API carries it
%   unchanged (the SDK's own test seam, sendRequestFcn, stands in for the
%   network). The contrast case shows what the SDK's own MCPTool path would
%   have sent instead: the result decoded and encoded again, with a key
%   renamed and a number rounded.
%
%   Also: a result the server marks as an error, or one with content that
%   is not text, is never passed on as a result; the chat refuses tools that
%   do not say they only read; the read-only connection may hold no
%   password; the server is started with --require-read-only-role.
%
%   The SDK is the submodule external/matlab-ai-agent-sdk; the tests that
%   need it are not run without it.
%
%   results = runtests("tests/matlab/ChatTests.m")
%
%   See also CARASLABDBCHATTOOL, CARASLABDBAPP.CHATRESULTTEXT,
%   CARASLABDBAPP/SHOWCHATWINDOW.

    properties (Constant)
        % The JSON text the lab database's MCP server writes for one row:
        % numeric as text with its scale, a jsonb column as its JSON text, a
        % key that is not a MATLAB name, a one-element list, an integer above
        % 2^53, text outside ASCII.
        ServerText = string(strjoin([
            "{"
            "  ""row_count"": 1,"
            "  ""limit"": 5,"
            "  ""truncated"": false,"
            "  ""next_cursor"": null,"
            "  ""rows"": ["
            "    {"
            "      ""event_id"": ""5f414130-352d-4a1d-a7a2-ca295a2237f7"","
            "      ""occurred_at"": ""2026-09-07T10:00:00-04:00"","
            "      ""sample_rate_hz"": ""30000.50"","
            "      ""verification_id"": 9007199254740993,"
            "      ""probe depth"": [7],"
            "      ""attributes"": ""{\""big\"": 12345678901234567890.123, \""probe depth\"": 1.50}"","
            "      ""notes"": ""depth 1200 µm, ok"""
            "    }"
            "  ]"
            "}"], newline))
    end

    methods (Static)
        function result = decodedResult(text, opts)
            %DECODEDRESULT A tools/call result as aisdk.MCPClient.callTool returns it.
            %   The JSON-RPC answer is built as the server sends it (the text,
            %   and the same rows as structuredContent) and decoded with
            %   jsondecode, as MCPClient.request does.
            arguments
                text (1,1) string
                opts.IsError (1,1) logical = false
                opts.Content = []
            end
            if isempty(opts.Content)
                content = "[{""type"":""text"",""text"":" + string(jsonencode(text)) + "}]";
            else
                content = opts.Content;
            end
            structured = "";
            if ~opts.IsError
                structured = ",""structuredContent"":" + text;
            end
            answer = "{""jsonrpc"":""2.0"",""id"":3,""result"":{""content"":" + content + ...
                structured + ",""isError"":" + string(jsonencode(opts.IsError)) + "}}";
            response = jsondecode(char(answer));
            result = response.result;
        end

        function tool = serverTool(name)
            %SERVERTOOL A tool as aisdk.MCPClient lists it (the fields the chat reads).
            tool = struct("Name", string(name), "Description", "Lists events.", ...
                "DisplayTitle", string(name), ...
                "Annotations", struct("readOnlyHint", true, "destructiveHint", false), ...
                "InputSchema", struct("type", "object", "properties", struct( ...
                    "subject_id", struct("anyOf", {{struct("type", "string"), struct("type", "null")}}), ...
                    "limit", struct("type", "integer"))));
        end

        function s = settings()
            s = struct("Api", "openai", "Model", "a-model", "BaseURL", "", ...
                "ServerCommand", "caraslabdb-mcp", ...
                "Connection", "host=labserver dbname=lab user=lab_chat", ...
                "TimeOut", 120, "MaxIterations", 12, "Geometry", []);
        end
    end

    methods (Access = private)
        function needSdk(tc)
            tc.assumeNotEmpty(meta.class.fromName("aisdk.AIAgent"), ...
                "The MATLAB AI Agent SDK (external/matlab-ai-agent-sdk) is not on the path.");
        end
    end

    methods (Test)
        % ---- the result's text ------------------------------------------------
        function theResultTextIsTheServersTextExactly(tc)
            [text, isError] = CarasLabDBApp.chatResultText(ChatTests.decodedResult(ChatTests.ServerText));
            tc.verifyEqual(text, ChatTests.ServerText);
            tc.verifyFalse(isError);
        end

        function decodingAndEncodingAgainWouldChangeTheData(tc)
            % The contrast: what the SDK's own MCPTool path would hand the
            % model is the decoded result encoded again.
            again = string(jsonencode(ChatTests.decodedResult(ChatTests.ServerText)));
            rows = jsondecode(char(ChatTests.ServerText));
            tc.verifyTrue(contains(again, """probeDepth"""), "a key is renamed");
            tc.verifyFalse(contains(again, """probe depth"":"), "the key as the server wrote it is gone");
            % 2^53 + 1 has no double: decoded and encoded again it is another number.
            tc.verifyFalse(contains(string(jsonencode(rows)), "9007199254740993"), ...
                "an integer above 2^53 is rounded");
            tc.verifyTrue(contains(ChatTests.ServerText, "9007199254740993"));
        end

        function severalTextItemsAreJoinedAndNothingElseIsTaken(tc)
            two = "[{""type"":""text"",""text"":""a""},{""type"":""text"",""text"":""b""}]";
            tc.verifyEqual(CarasLabDBApp.chatResultText( ...
                ChatTests.decodedResult("{}", Content=two)), "a" + newline + "b");
            image = "[{""type"":""text"",""text"":""a""},{""type"":""image"",""data"":""AA=="",""mimeType"":""image/png""}]";
            tc.verifyError(@() CarasLabDBApp.chatResultText( ...
                ChatTests.decodedResult("{}", Content=image)), "CarasLabDBApp:chatResult");
            tc.verifyError(@() CarasLabDBApp.chatResultText( ...
                ChatTests.decodedResult("{}", Content="[]")), "CarasLabDBApp:chatResult");
            tc.verifyError(@() CarasLabDBApp.chatResultText(struct("x", 1)), "CarasLabDBApp:chatResult");
        end

        function anErrorIsMarked(tc)
            msg = "Error executing tool get_species: Refused: connected as 'me', a role that can write";
            [text, isError] = CarasLabDBApp.chatResultText(ChatTests.decodedResult(msg, IsError=true));
            tc.verifyEqual(text, msg);
            tc.verifyTrue(isError);
        end

        % ---- the tools ---------------------------------------------------------
        function aToolKeepsTheServersDescriptionAndIsNotAskedAbout(tc)
            tc.needSdk();
            tool = CarasLabDBChatTool(ChatTests.serverTool("get_events"), @(varargin) "x");
            tc.verifyEqual(tool.Name, "get_events");
            tc.verifyEqual(tool.Annotations.readOnlyHint, true);
            tc.verifyEqual(tool.inputSchema(), ChatTests.serverTool("get_events").InputSchema);
            tc.verifyEqual(tool.ApprovalRequest, aisdk.tool.ApprovalRequest.never);
            tools = CarasLabDBChatTool.fromServer([ChatTests.serverTool("a"), ChatTests.serverTool("b")], ...
                @(varargin) "x");
            tc.verifyEqual([tools.Name], ["a", "b"]);
        end

        function aToolReturnsWhatItsFunctionReturnsWithItsNameAndArguments(tc)
            tc.needSdk();
            seen = {};
            tool = CarasLabDBChatTool(ChatTests.serverTool("get_events"), @call);
            out = evaluate(tool, struct("subject_id", "G-0421", "limit", 5));
            tc.verifyEqual(out, ChatTests.ServerText);
            tc.verifyEqual(seen, {"get_events", "subject_id", "G-0421", "limit", 5});

            function text = call(varargin)
                seen = varargin;
                text = CarasLabDBApp.chatResultText(ChatTests.decodedResult(ChatTests.ServerText));
            end
        end

        function theModelIsSentTheServersTextByteForByte(tc)
            % The whole way: the model asks for a tool, the tool's result is
            % the server's text, and the next request to the model's API
            % (captured where the SDK would send it) carries that text.
            tc.needSdk();
            requests = {};
            replies = {
                struct("role", "assistant", "content", "", ...
                    "tool_calls", {{struct("id", "call_1", "type", "function", ...
                        "function", struct("name", "get_events", ...
                            "arguments", '{"subject_id":"G-0421","limit":5}'))}})
                struct("role", "assistant", "content", "One event.")
            };
            client = aisdk.client.OpenAIClient("a-model", APIKey="not-a-key", ...
                BaseURL="https://example.invalid/v1");
            client.sendRequestFcn = @send;
            tool = CarasLabDBChatTool(ChatTests.serverTool("get_events"), ...
                @(varargin) CarasLabDBApp.chatResultText(ChatTests.decodedResult(ChatTests.ServerText)));
            agent = aisdk.AIAgent(client, Tools=tool, DisplayMode="off", ...
                SystemPrompt=CarasLabDBApp.chatSystemPrompt());

            answer = run(agent, "Which events does G-0421 have?");

            tc.verifyEqual(answer, "One event.");
            tc.assertNumElements(requests, 2);
            messages = requests{2}.messages;
            if ~iscell(messages)
                messages = num2cell(messages);
            end
            toolMessages = messages(cellfun(@(m) string(m.role) == "tool", messages));
            tc.assertNumElements(toolMessages, 1);
            tc.verifyEqual(string(toolMessages{1}.content), ChatTests.ServerText);
            % And the request body, as JSON, holds that text as one JSON string.
            tc.verifyTrue(contains(string(jsonencode(requests{2})), ...
                string(jsonencode(ChatTests.ServerText))));

            function response = send(parameters, ~, ~, ~, ~, ~)
                requests{end+1} = parameters;
                data = struct("choices", struct("message", replies{numel(requests)}), ...
                    "usage", struct("prompt_tokens", 0, "completion_tokens", 0, "total_tokens", 0));
                response = struct("StatusCode", "OK", "Body", struct("Data", data));
            end
        end

        function aToolErrorReachesTheModelAsAnError(tc)
            tc.needSdk();
            requests = {};
            replies = {
                struct("role", "assistant", "content", "", ...
                    "tool_calls", {{struct("id", "call_1", "type", "function", ...
                        "function", struct("name", "get_events", "arguments", '{}'))}})
                struct("role", "assistant", "content", "The tool refused.")
            };
            client = aisdk.client.OpenAIClient("a-model", APIKey="not-a-key", ...
                BaseURL="https://example.invalid/v1");
            client.sendRequestFcn = @send;
            tool = CarasLabDBChatTool(ChatTests.serverTool("get_events"), @refuse);
            agent = aisdk.AIAgent(client, Tools=tool, DisplayMode="off");
            run(agent, "Anything?");
            messages = requests{2}.messages;
            if ~iscell(messages)
                messages = num2cell(messages);
            end
            toolMessages = messages(cellfun(@(m) string(m.role) == "tool", messages));
            tc.verifyEqual(string(toolMessages{1}.content), "Error: Refused: 100% of 'it'");

            function text = refuse(varargin) %#ok<STOUT>
                error("CarasLabDBApp:chatToolError", "%s", "Refused: 100% of 'it'");
            end

            function response = send(parameters, ~, ~, ~, ~, ~)
                requests{end+1} = parameters;
                data = struct("choices", struct("message", replies{numel(requests)}), ...
                    "usage", struct("prompt_tokens", 0, "completion_tokens", 0, "total_tokens", 0));
                response = struct("StatusCode", "OK", "Body", struct("Data", data));
            end
        end

        function onlyToolsThatSayTheyOnlyReadAreTaken(tc)
            good = [ChatTests.serverTool("get_a"), ChatTests.serverTool("get_b")];
            tc.verifyEqual(CarasLabDBApp.chatReadOnlyProblem(good), "");
            bad = good;
            bad(2).Annotations = struct();
            bad(1).Annotations = struct("readOnlyHint", false);
            problem = CarasLabDBApp.chatReadOnlyProblem(bad);
            tc.verifyTrue(contains(problem, "get_a") && contains(problem, "get_b"));
            tc.verifyTrue(contains(problem, "readOnlyHint"));
            tc.verifyNotEqual(CarasLabDBApp.chatReadOnlyProblem(good([])), "");
        end

        % ---- settings ------------------------------------------------------------
        function theConnectionHoldsNoPasswordAndNamesALogin(tc)
            for ok = ["host=labserver dbname=lab user=lab_chat", "service=lab_chat", ...
                    "host=h user='lab chat'", "postgresql://lab_chat@labserver/lab", ...
                    "postgresql://labserver/lab?user=lab_chat"]
                tc.verifyEqual(CarasLabDBApp.chatConnectionProblem(ok), "", ok);
            end
            for withPassword = ["host=h user=u password=secret", "user=u PASSWORD = secret", ...
                    "postgresql://lab_chat:secret@labserver/lab", ...
                    "postgresql://lab_chat@labserver/lab?password=secret"]
                tc.verifyTrue(contains(CarasLabDBApp.chatConnectionProblem(withPassword), ...
                    "must not hold a password"), withPassword);
            end
            for noLogin = ["host=labserver dbname=lab", "host=labserver dbname=lab user=", ...
                    "postgresql://labserver/lab"]
                tc.verifyTrue(contains(CarasLabDBApp.chatConnectionProblem(noLogin), ...
                    "Name the read-only login"), noLogin);
            end
            tc.verifyNotEqual(CarasLabDBApp.chatConnectionProblem("  "), "");
            tc.verifyNotEqual(CarasLabDBApp.chatConnectionProblem("user=u" + newline + "host=h"), "");
        end

        function settingsAreCheckedAndNoModelIsChosen(tc)
            s = ChatTests.settings();
            tc.verifyEqual(CarasLabDBApp.chatSettingsProblem(s), "");
            cases = {
                "Api", "claude", "API must be"
                "Model", "", "model's name"
                "BaseURL", "api.example.org/v1", "https://"
                "BaseURL", "https://a b", "without spaces"
                "ServerCommand", "  ", "command"
                "Connection", "user=u password=p", "password"
                "TimeOut", 0, "time-out"
                "TimeOut", NaN, "time-out"
                "MaxIterations", 2.5, "whole number"
                "MaxIterations", 51, "whole number"};
            for k = 1:size(cases, 1)
                t = s;
                t.(cases{k, 1}) = cases{k, 2};
                tc.verifyTrue(contains(CarasLabDBApp.chatSettingsProblem(t), cases{k, 3}), ...
                    cases{k, 1} + ": " + string(cases{k, 2}));
            end
            local = s;
            local.Api = "ollama";
            local.BaseURL = "127.0.0.1:11434";
            tc.verifyEqual(CarasLabDBApp.chatSettingsProblem(local), "");
            tc.verifyTrue(contains(CarasLabDBApp.chatSettingsProblem(rmfield(s, "Model")), "Model"));
        end

        function theServerIsStartedReadOnlyWithTheConnection(tc)
            s = ChatTests.settings();
            s.ServerCommand = "C:\Program Files\lab\caraslabdb-mcp.exe";
            tc.verifyEqual(CarasLabDBApp.chatServerCommand(s), ...
                ["C:\Program Files\lab\caraslabdb-mcp.exe", "--require-read-only-role", ...
                 "--conninfo", "host=labserver dbname=lab user=lab_chat"]);
        end

        function theInstructionsKeepTheModelToTheResults(tc)
            p = CarasLabDBApp.chatSystemPrompt();
            for needle = ["only from the results", "exactly as the tool returned it", ...
                    "truncated", "get_counts", "show the values you used", "cannot change"]
                tc.verifyTrue(contains(p, needle), needle);
            end
        end
    end
end

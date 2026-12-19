classdef CarasLabDBChatTool < aisdk.tool.MCPTool
%CARASLABDBCHATTOOL A tool of the lab database's MCP server whose result reaches the model as the server's text.
%
%   tool = CarasLabDBChatTool(serverTool, callFcn)
%   tools = CarasLabDBChatTool.fromServer(serverTools, callFcn)
%
%   SERVERTOOL is one tool an aisdk.MCPClient lists (an element of its Tools
%   property; anything with Name, Description, DisplayTitle, Annotations and
%   InputSchema will do). CALLFCN is a function handle,
%
%       TEXT = CALLFCN(NAME, ARGNAME1, VALUE1, ...)
%
%   that calls the server's tool NAME and returns the text content of its
%   result as the server wrote it (CarasLabDBApp.chatResultText), or throws
%   when the server reports an error. The tool keeps the server's name,
%   description, annotations and input schema, and calls CALLFCN with its
%   own name and the model's arguments.
%
%   Why this class: an aisdk.tool.MCPTool returns the result as MATLAB
%   decoded it (jsondecode), and aisdk.AIAgent encodes it again (jsonencode)
%   before the model sees it. On the way a key that is not a MATLAB name is
%   renamed ("probe depth" becomes probeDepth), a one-element list becomes
%   a bare value and an integer above 2^53 is rounded; the server's
%   structuredContent goes the same way. The server's text content is the
%   JSON of the rows with every digit (numeric as text, json/jsonb as their
%   JSON text), and aisdk.AIAgent hands a string result to the model as it
%   is. So each tool here returns that text and nothing else.
%
%   Every tool is called without asking (ApprovalRequest "never"). The chat
%   window starts only when every tool the server lists says that it only
%   reads (CarasLabDBApp.chatReadOnlyProblem) and the server refuses a
%   login that can write (--require-read-only-role).
%
%   See also CARASLABDBAPP/SHOWCHATWINDOW, CARASLABDBAPP.CHATRESULTTEXT,
%   CARASLABDBAPP.CHATREADONLYPROBLEM.

    properties (SetAccess = private)
        Schema      % the tool's input schema, as the server listed it
    end

    methods
        function obj = CarasLabDBChatTool(serverTool, callFcn)
            arguments
                serverTool = []
                callFcn = []
            end
            if isempty(callFcn)
                return                  % no arguments: an empty element (array growth)
            end
            if ~isscalar(serverTool) || ~isa(callFcn, "function_handle") || ~isscalar(callFcn)
                error("CarasLabDBChatTool:badArg", ...
                    "Give one server tool and a function handle that calls it.");
            end
            name = string(serverTool.Name);
            obj.Name = name;
            obj.Description = string(serverTool.Description);
            obj.DisplayTitle = string(serverTool.DisplayTitle);
            obj.Annotations = serverTool.Annotations;
            obj.Schema = serverTool.InputSchema;
            obj.ApprovalRequest = aisdk.tool.ApprovalRequest.never;
            obj.Function = @(varargin) callFcn(name, varargin{:});
        end
    end

    methods (Hidden)
        function schema = inputSchema(obj)
            %INPUTSCHEMA The server's input schema (sent to the model with the tool).
            schema = obj.Schema;
        end
    end

    methods (Static)
        function tools = fromServer(serverTools, callFcn)
            %FROMSERVER One CarasLabDBChatTool per tool of SERVERTOOLS, in order.
            arguments
                serverTools
                callFcn (1,1) function_handle
            end
            tools = CarasLabDBChatTool.empty(1, 0);
            for k = 1:numel(serverTools)
                tools(k) = CarasLabDBChatTool(serverTools(k), callFcn);
            end
        end
    end
end

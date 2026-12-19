function cmd = chatServerCommand(s)
%CHATSERVERCOMMAND The command line that starts the database tools' server for the chat.
%
%   cmd = CarasLabDBApp.chatServerCommand(s)
%
%   S is the chat's settings (obj.Prefs.Chat). CMD is a string array, one
%   element per argument, for aisdk.MCPClient (stdio):
%
%       <ServerCommand> --require-read-only-role --conninfo <Connection>
%
%   ServerCommand is one program, a name on the PATH or a full path (spaces
%   in it are kept: it is one element). --require-read-only-role makes the
%   server refuse, on every call, a login that can write to the lab schema;
%   --conninfo names the read-only login. Check the settings first
%   (CarasLabDBApp.chatSettingsProblem): this function does not.
%
%   The server is the lab database server's MCP server (its
%   design_docs/mcp-server.md, "A desktop agent on a workstation").
%
%   See also CARASLABDBAPP/SHOWCHATWINDOW, CARASLABDBAPP.CHATSETTINGSPROBLEM.

    arguments
        s (1,1) struct
    end

    cmd = [strtrim(string(s.ServerCommand)), "--require-read-only-role", ...
        "--conninfo", strtrim(string(s.Connection))];
end

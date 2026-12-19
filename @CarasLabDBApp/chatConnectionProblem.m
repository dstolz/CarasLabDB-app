function problem = chatConnectionProblem(conninfo)
%CHATCONNECTIONPROBLEM Why CONNINFO may not be given to the database tools' server ("" when it may).
%
%   problem = CarasLabDBApp.chatConnectionProblem(conninfo)
%
%   CONNINFO is the libpq connection string (or postgresql:// URI) the chat
%   passes to the server as --conninfo: the read-only login it reads as,
%   e.g. "host=labserver dbname=lab user=lab_chat" or "service=lab_chat".
%
%   Refused:
%     - nothing given, or a line break in it;
%     - a password in any spelling (password=..., user:secret@ in a URI,
%       ?password= or &password= in one): a program's command line can be
%       read by anyone on the computer. The password belongs in the password
%       file (%APPDATA%\postgresql\pgpass.conf on Windows, ~/.pgpass
%       elsewhere). The server refuses one too, but by then it has been on a
%       command line;
%     - no login named (user=..., service=..., or a URI with a user): the
%       server would otherwise connect as the computer's own user name.
%
%   This is not a parser of connection strings; the server reads the string
%   and says what is wrong with it.
%
%   See also CARASLABDBAPP/SHOWCHATWINDOW, CARASLABDBAPP.CHATSERVERCOMMAND.

    arguments
        conninfo (1,1) string
    end

    problem = "";
    c = strtrim(conninfo);
    if strlength(c) == 0
        problem = "Give the connection of the read-only login the chat reads as, e.g. " + ...
            "host=labserver dbname=lab user=lab_chat, or service=lab_chat.";
        return
    end
    if contains(c, [string(newline), string(char(13))])
        problem = "The connection must be one line.";
        return
    end
    isUri = ~isempty(regexp(c, "^postgres(ql)?://", "once", "ignorecase"));
    hasPassword = ~isempty(regexp(c, "(^|\s)password\s*=", "once", "ignorecase"));
    if isUri
        hasPassword = hasPassword || ...
            ~isempty(regexp(c, "^postgres(ql)?://[^/@?]*:[^/@?]*@", "once", "ignorecase")) || ...
            ~isempty(regexp(c, "[?&]password=", "once", "ignorecase"));
    end
    if hasPassword
        problem = "The connection must not hold a password: anyone on the computer can " + ...
            "read a program's command line. Put the password in your password file " + ...
            "(%APPDATA%\postgresql\pgpass.conf on Windows, ~/.pgpass elsewhere).";
        return
    end
    if isUri
        namesLogin = ~isempty(regexp(c, "^postgres(ql)?://[^/@?]+@", "once", "ignorecase")) || ...
            ~isempty(regexp(c, "[?&](user|service)=[^&\s]", "once", "ignorecase"));
    else
        namesLogin = ~isempty(regexp(c, "(^|\s)(user|service)\s*=\s*('[^']+'|[^'\s]+)", ...
            "once", "ignorecase"));
    end
    if ~namesLogin
        problem = "Name the read-only login in the connection (user=..., or service=... " + ...
            "for an entry of pg_service.conf); otherwise the computer's own user name " + ...
            "would be used.";
    end
end

function varargout = startCarasLabDBApp(db, options)
%STARTCARASLABDBAPP Put the lab database client on the path and open the app.
%   startCarasLabDBApp
%   app = startCarasLabDBApp(db)
%   startCarasLabDBApp(Open=false)
%
%   The one entry point of this repository. It adds this repository's root
%   (which holds @CarasLabDBApp) to the MATLAB path, adds the client, the
%   submodule external/CarasLabDB-client, only through its useLabClient
%   (never genpath; one copy of +labclient per MATLAB), and opens the app:
%   a login dialog, or an open CarasLabDB connection DB.
%
%   The app is a person's tool. It records nothing through an outbox and
%   registers no tool with labclient.Sync.
%
%   Open=false only sets the path (the tests use it).
%
%   When the submodule is not there, the message says what to run:
%   git submodule update --init
%
%   See also CarasLabDBApp, useLabClient.

arguments
    db = []
    options.Open (1,1) logical = true
end

% The interface version this app was written for (labclient.Api.Version).
needed = 10;

root = string(fileparts(mfilename("fullpath")));
addpath(root);
folder = fullfile(root, "external", "CarasLabDB-client");
if ~isfile(fullfile(folder, "useLabClient.m"))
    error("CarasLabDBApp:clientMissing", ...
        "The lab database client is not in %s.\n" + ...
        "Run, in %s:\n    git submodule update --init\n" + ...
        "(or clone with: git clone --recurse-submodules <url>).", folder, root);
end
addpath(folder);                                % never genpath
[ok, why] = useLabClient(needed);
if ~ok
    error("CarasLabDBApp:clientUnusable", "%s", why);
end

app = [];
if options.Open
    if isempty(db)
        app = CarasLabDBApp();
    else
        app = CarasLabDBApp(db);
    end
end
if nargout > 0
    varargout{1} = app;
end
end

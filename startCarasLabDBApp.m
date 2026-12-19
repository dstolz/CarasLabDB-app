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
%   The MATLAB AI Agent SDK, the submodule external/matlab-ai-agent-sdk, is
%   put on the path too when it is there (its root, which holds +aisdk;
%   never genpath). Only the chat window (CarasLabDBApp/showChatWindow)
%   uses it, and without it everything else works; the window then says
%   what to run.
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
needed = 12;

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

% Optional: the chat window's SDK. The pinned submodule's copy is put in
% front of any other copy (an Add-On Explorer install, say), so the app
% runs against the version it was written for.
sdk = fullfile(root, "external", "matlab-ai-agent-sdk");
if isfolder(fullfile(sdk, "+aisdk"))
    addpath(sdk);                               % never genpath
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

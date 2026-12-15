function setup_test_paths()
%SETUP_TEST_PATHS Put the repository, the client and the client's test fixtures on the path.
%   The app's tests use LabScratchDb and the other shared fixtures of the
%   client's tests/matlab folder (the submodule external/CarasLabDB-client).
%   Only that folder is added, not its tests: runtests is always given the
%   app's own tests/matlab.

    repoRoot = fileparts(fileparts(mfilename("fullpath")));
    addpath(repoRoot);
    startCarasLabDBApp(Open=false);
    addpath(fullfile(repoRoot, "external", "CarasLabDB-client", "tests", "matlab"));
    addpath(fullfile(repoRoot, "tests"));
end

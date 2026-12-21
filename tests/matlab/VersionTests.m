classdef VersionTests < matlab.unittest.TestCase
%VERSIONTESTS The code version of the app, without a database or a display.
%
%   CarasLabDBApp.Version is two digits of the year and a capital letter
%   ("27A", then "27B", ...), the same as the file VERSION at the root of
%   the repository (tools/code_version.py checks that too, without MATLAB).
%   The Explorer window shows it in its title.
%
%   results = runtests("tests/matlab/VersionTests.m")
%
%   See also CARASLABDBAPP.

    methods (Test)
        function theAppHasACodeVersion(tc)
            v = CarasLabDBApp.Version;
            tc.verifyClass(v, "string");
            tc.verifyTrue(isscalar(v) && ~isempty(regexp(v, "^[0-9]{2}[A-Z]$", "once")), ...
                "like 27A: " + v);
            file = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))), "VERSION");
            tc.verifyEqual(v, strtrim(string(fileread(file))));
        end
    end
end

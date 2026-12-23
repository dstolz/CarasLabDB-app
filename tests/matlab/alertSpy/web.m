function stat = web(url, varargin)
%WEB Test double used by TAGGUITESTS: records each address the app would open; opens nothing.
%
%   This folder is on the path only while TagGuiTests runs, so that it
%   shadows MATLAB's web for the app's code: a test must never open a
%   browser. Each call appends the address to the groot appdata
%   "TagGuiTests_web" (a string row) and answers 0, as web does when the
%   browser opened -- or the number in the groot appdata "TagGuiTests_webStat"
%   when a test has set one.
%
%   See also TAGGUITESTS, UIALERT (in this folder).

    opened = getappdata(groot, "TagGuiTests_web");
    if isempty(opened)
        opened = strings(1, 0);
    end
    setappdata(groot, "TagGuiTests_web", [opened, string(url)]);
    stat = getappdata(groot, "TagGuiTests_webStat");
    if isempty(stat)
        stat = 0;
    end
end

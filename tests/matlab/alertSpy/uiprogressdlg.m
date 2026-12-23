function dlg = uiprogressdlg(fig, varargin)
%UIPROGRESSDLG Test double used by TAGGUITESTS: a progress dialog that shows nothing.
%
%   This folder is on the path only while TagGuiTests runs, so that it
%   shadows MATLAB's uiprogressdlg for the app's code. The app gets a
%   TagGuiTestsProgress, which keeps what the app tells it and opens nothing
%   on the screen (why: see TAGGUITESTSPROGRESS), registered in the groot
%   appdata "TagGuiTests_progressDialogs" for a failed gesture's report.
%   When the groot appdata "TagGuiTests_progressHook" holds a function
%   handle, the dialog calls it, as hook(dialog), each time the app asks
%   whether Stop was pressed: the one point at which a test can change a
%   file while the app is reading it. The real uiprogressdlg, whose handle
%   TagGuiTests stores in the groot appdata "TagGuiTests_realUiprogressdlg"
%   before this folder is added, is used by one test only, in a window of
%   its own that takes no gesture.
%
%   See also TAGGUITESTS, TAGGUITESTSPROGRESS, UICONFIRM (in this folder).

    if ~(isscalar(fig) && isgraphics(fig, "figure"))
        error("TagGuiTestsProgress:figure", "uiprogressdlg needs the window it is shown in.");
    end
    hook = getappdata(groot, "TagGuiTests_progressHook");
    if ~isa(hook, "function_handle")
        hook = [];
    end
    dlg = TagGuiTestsProgress(hook, varargin{:});
    shown = getappdata(groot, "TagGuiTests_progressDialogs");
    if isempty(shown)
        shown = {};
    end
    shown{end+1} = dlg;
    setappdata(groot, "TagGuiTests_progressDialogs", shown);
end

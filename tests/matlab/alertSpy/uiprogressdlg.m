function dlg = uiprogressdlg(fig, varargin)
%UIPROGRESSDLG Test double used by TAGGUITESTS: lets a test act while the app reports progress.
%
%   This folder is on the path only while TagGuiTests runs, so that it
%   shadows MATLAB's uiprogressdlg for the app's code. The real
%   uiprogressdlg, whose handle TagGuiTests stores in the groot appdata
%   "TagGuiTests_realUiprogressdlg" before this folder is added, is always
%   shown, inside a TagGuiTestsProgress that is registered in the groot
%   appdata "TagGuiTests_progressDialogs" and notes when the app closes it,
%   so that TagGuiTests.quiet can let the window settle after a progress
%   dialog before the next gesture. When the groot appdata
%   "TagGuiTests_progressHook" holds a function handle, the wrapper also
%   calls it, as hook(dialog), each time the app asks whether Stop was
%   pressed: the one point at which a test can change a file while the app
%   is reading it.
%
%   See also TAGGUITESTS, TAGGUITESTSPROGRESS, UICONFIRM (in this folder).

    real = getappdata(groot, "TagGuiTests_realUiprogressdlg");
    dlg = real(fig, varargin{:});
    hook = getappdata(groot, "TagGuiTests_progressHook");
    if ~isa(hook, "function_handle")
        hook = [];
    end
    dlg = TagGuiTestsProgress(dlg, hook);
    % Every dialog is registered, so that TagGuiTests.quiet can let the
    % window settle after it closes (see TAGGUITESTSPROGRESS).
    shown = getappdata(groot, "TagGuiTests_progressDialogs");
    if isempty(shown)
        shown = {};
    end
    shown{end+1} = dlg;
    setappdata(groot, "TagGuiTests_progressDialogs", shown);
end

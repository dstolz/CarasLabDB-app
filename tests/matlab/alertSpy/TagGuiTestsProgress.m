classdef TagGuiTestsProgress < handle
    %TAGGUITESTSPROGRESS The progress dialog the app is given while TagGuiTests runs: nothing on the screen.
    %
    %   Returned by the uiprogressdlg of this folder for every progress
    %   dialog the app opens. It keeps what the app tells it (Title,
    %   Message, Value, ...) and shows nothing: no real uiprogressdlg is
    %   opened in a window a test drives. On R2025a a window that a real one
    %   had opened and closed in sometimes took no gesture afterwards
    %   (MATLAB:uiautomation:Driver:GestureNotCompleted: every such failure
    %   was in the find-missing-files window, the one window with progress
    %   dialogs, with the window itself drawn and clear on the screen).
    %
    %   It takes what the real dialog takes and nothing else: a property the
    %   real one does not have is an error here too (SETTABLE; the test
    %   theRealProgressDialogTakesWhatTheAppGivesIt holds the real one to
    %   the same names), and Value is held to 0..1.
    %
    %   While a test has set the groot appdata "TagGuiTests_progressHook" it
    %   calls that hook, as hook(dialog), before it answers CancelRequested:
    %   the one point at which a test can change a file while the app is
    %   reading it. CancelRequested is always false: no test presses Stop.
    %   OPENEDAT and CLOSEDAT (NaN while open) are for a failed gesture's
    %   report.
    %
    %   See also UIPROGRESSDLG (in this folder), TAGGUITESTS.

    properties (Constant)
        % the properties of the real dialog that the app may give or set
        Settable = ["Title" "Message" "Value" "Indeterminate" "ShowPercentage" ...
            "Cancelable" "CancelText" "Icon"]
    end

    properties
        Title = ""
        Message = ""
        Value = 0
        Indeterminate = "off"
        ShowPercentage = "off"
        Cancelable = "off"
        CancelText = "Cancel"
        Icon = ""
    end

    properties (SetAccess = private)
        Hook             % function handle, called as Hook(obj); [] for none
        ClosedAt = NaN   % posixtime when the app closed it; NaN while it is open
        OpenedAt = NaN   % posixtime when the app opened it
    end

    properties (Dependent)
        CancelRequested
    end

    methods
        function obj = TagGuiTestsProgress(hook, varargin)
            %TAGGUITESTSPROGRESS A dialog with HOOK and the Name, Value pairs the app gave uiprogressdlg.
            if mod(numel(varargin), 2) ~= 0
                error("TagGuiTestsProgress:pairs", "uiprogressdlg takes Name, Value pairs after the figure.");
            end
            for k = 1:2:numel(varargin)
                name = string(varargin{k});
                if ~isscalar(name) || ~any(name == TagGuiTestsProgress.Settable)
                    error("TagGuiTestsProgress:unknownProperty", ...
                        "uiprogressdlg has no property '%s' that the app may set.", strjoin(name, " "));
                end
                obj.(char(name)) = varargin{k + 1};
            end
            obj.Hook = hook;
            obj.OpenedAt = posixtime(datetime("now"));
        end

        function set.Value(obj, v)
            if ~(isnumeric(v) && isscalar(v) && isreal(v) && v >= 0 && v <= 1)
                error("TagGuiTestsProgress:value", "Value must be a number from 0 to 1, as for the real dialog.");
            end
            obj.Value = double(v);
        end

        function v = get.CancelRequested(obj)
            if isa(obj.Hook, "function_handle")
                obj.Hook(obj);
            end
            v = false;
        end

        function close(obj)
            if isnan(obj.ClosedAt)
                obj.ClosedAt = posixtime(datetime("now"));
            end
        end

        function tf = isOpen(obj)
            %ISOPEN Whether the app has not closed the dialog yet.
            tf = isnan(obj.ClosedAt);
        end
    end
end

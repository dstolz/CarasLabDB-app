classdef TagGuiTestsProgress < handle
    %TAGGUITESTSPROGRESS A progress dialog that tells a test when it closed, and each time the app asks about Stop.
    %
    %   Returned by the uiprogressdlg of this folder for every progress dialog
    %   the app opens while TagGuiTests runs. It passes the properties the
    %   app uses on to the real dialog. While a test has set the groot
    %   appdata "TagGuiTests_progressHook" it calls that hook, as
    %   hook(dialog), before it answers CancelRequested. CLOSEDAT is when the
    %   app closed it (NaN while open): TagGuiTests.quiet lets the window
    %   settle after a progress dialog closes before the next gesture.
    %
    %   See also UIPROGRESSDLG (in this folder), TAGGUITESTS.

    properties (SetAccess = private)
        Real        % the real progress dialog
        Hook        % function handle, called as Hook(Real); [] for none
        ClosedAt = NaN   % posixtime when the app closed it; NaN while it is open
        OpenedAt = NaN   % posixtime when the app opened it
    end

    properties (Dependent)
        Title
        Message
        Value
        Indeterminate
        ShowPercentage
        CancelRequested
    end

    methods
        function obj = TagGuiTestsProgress(real, hook)
            obj.Real = real;
            obj.Hook = hook;
            obj.OpenedAt = posixtime(datetime("now"));
        end

        function v = get.CancelRequested(obj)
            if isa(obj.Hook, "function_handle")
                obj.Hook(obj.Real);
            end
            v = obj.Real.CancelRequested;
        end

        function v = get.Title(obj)
            v = obj.Real.Title;
        end

        function set.Title(obj, v)
            obj.Real.Title = v;
        end

        function v = get.Message(obj)
            v = obj.Real.Message;
        end

        function set.Message(obj, v)
            obj.Real.Message = v;
        end

        function v = get.Value(obj)
            v = obj.Real.Value;
        end

        function set.Value(obj, v)
            obj.Real.Value = v;
        end

        function v = get.Indeterminate(obj)
            v = obj.Real.Indeterminate;
        end

        function set.Indeterminate(obj, v)
            obj.Real.Indeterminate = v;
        end

        function v = get.ShowPercentage(obj)
            v = obj.Real.ShowPercentage;
        end

        function set.ShowPercentage(obj, v)
            obj.Real.ShowPercentage = v;
        end

        function close(obj)
            if isvalid(obj.Real)
                close(obj.Real);
            end
            if isnan(obj.ClosedAt)
                obj.ClosedAt = posixtime(datetime("now"));
            end
        end

        function tf = isOpen(obj)
            %ISOPEN Whether the dialog is still on the screen (not closed, its window not gone).
            tf = isnan(obj.ClosedAt) && ~isempty(obj.Real) && isvalid(obj.Real);
        end

        function delete(obj)
            if ~isempty(obj.Real) && isvalid(obj.Real)
                close(obj.Real);
            end
        end
    end
end

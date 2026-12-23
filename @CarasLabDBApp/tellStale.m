function answer = tellStale(fig, ME, what, changes, opts)
%TELLSTALE Show a save the database refused because the record was changed meanwhile.
%
%   answer = CarasLabDBApp.tellStale(fig, ME, what, changes) is "" when ME is
%   not CarasLabDB:rowChanged: the caller then reports the error as it does
%   any other. Otherwise nothing was written, the person is told so on FIG
%   (CarasLabDBApp.staleText) and ANSWER is their choice: "reload" to load
%   the form again, or "back" to keep the form with what they typed. Nothing
%   is ever sent again without them. This is the one place every edit in
%   place comes to (each update* is sent with Expect=).
%
%   Name=Value:
%       Show - as CarasLabDBApp.staleText takes it.
%
%   See also CARASLABDBAPP/STALETEXT, CARASLABDBAPP/EXPECTEDVALUES,
%   CARASLABDBAPP/CHECKUNCHANGED, CARASLABDBAPP/PTELLREFUSAL.

    arguments
        fig (1,1) matlab.ui.Figure
        ME (1,1) MException
        what (1,1) string
        changes struct
        opts.Show (1,1) function_handle = @(col, value) value
    end

    answer = "";
    if string(ME.identifier) ~= "CarasLabDB:rowChanged"
        return
    end
    answer = "back";
    choice = uiconfirm(fig, CarasLabDBApp.staleText(what, ME.message, changes, Show=opts.Show), ...
        "Changed by someone else", "Options", {'Reload form', 'Keep editing'}, ...
        "DefaultOption", 2, "CancelOption", 2, "Icon", "warning");
    if strcmp(choice, 'Reload form')
        answer = "reload";
    end
end

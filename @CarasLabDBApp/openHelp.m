function ok = openHelp(topic, fig)
%OPENHELP Open the help page of one window or action in the web browser (F1, Help).
%
%   ok = CarasLabDBApp.openHelp(topic, fig) opens CarasLabDBApp.helpUrl(topic)
%   in the system's web browser and returns true. When there is no page, the
%   browser cannot be opened, or online help is switched off on this computer
%   (CarasLabDBApp.helpSettings), nothing is opened, OK is false and an alert
%   on the window FIG says so, with the page's address where there is one.
%   Without FIG it is printed.
%
%   Only addresses made by helpUrl are opened: https, below the wiki's
%   address. Nothing about the database or the row shown is in them.
%
%   See also CARASLABDBAPP/HELPURL, CARASLABDBAPP/SHOWSHORTCUTHELP.

    arguments
        topic (1,1) string
        fig = []
    end

    ok = false;
    url = CarasLabDBApp.helpUrl(topic);
    if strlength(url) == 0
        local_say(fig, "There is no help page for this. Shortcuts (Ctrl+?) lists the keys.");
        return
    end
    if ~CarasLabDBApp.helpSettings().Enabled
        local_say(fig, "Online help is switched off on this computer. The page is" + newline + ...
            newline + url + newline + newline + ...
            "To switch it on: CarasLabDBApp.helpSettings(Enabled=true)");
        return
    end
    why = "";
    try
        stat = web(char(url), "-browser");
        ok = isempty(stat) || all(stat == 0);
    catch openErr
        why = newline + newline + string(openErr.message);
    end
    if ~ok
        local_say(fig, "The web browser could not be opened. The page is" + newline + newline + ...
            url + why);
    end
end

function local_say(fig, msg)
    %LOCAL_SAY An alert on FIG, or a line in the Command Window without one.
    if isa(fig, "matlab.ui.Figure") && isscalar(fig) && isvalid(fig)
        uialert(fig, msg, "Help", "Icon", "info");
    else
        fprintf("%s\n", msg);
    end
end

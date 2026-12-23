function s = helpSettings(opts)
%HELPSETTINGS Whether online help is used on this computer, and where it is.
%
%   s = CarasLabDBApp.helpSettings() is a struct with
%       Enabled   false when online help is switched off (no internet here)
%       BaseURL   the address of the wiki, "" for CarasLabDBApp.HelpBase
%
%   CarasLabDBApp.helpSettings(Enabled=false)      switches it off
%   CarasLabDBApp.helpSettings(Enabled=true)       and on again
%   CarasLabDBApp.helpSettings(BaseURL="https://...")   uses a copy of the
%       wiki elsewhere; "" goes back to the app's own. It must be an https
%       address (CarasLabDBApp:badHelpAddress otherwise, nothing is stored).
%
%   They are kept with the app's other preferences (getpref/setpref), also
%   while the app is open.
%
%   See also CARASLABDBAPP/OPENHELP, CARASLABDBAPP/HELPURL.

    arguments
        opts.Enabled logical {mustBeScalarOrEmpty} = logical.empty
        opts.BaseURL string {mustBeScalarOrEmpty} = string.empty
    end

    group = CarasLabDBApp.PrefGroup;
    s = struct("Enabled", true, "BaseURL", "");
    p = struct();
    if ispref(group, "Prefs")
        stored = getpref(group, "Prefs");
        if isstruct(stored) && isscalar(stored)
            p = stored;
        end
    end
    if isfield(p, "Help") && isstruct(p.Help) && isscalar(p.Help)
        h = p.Help;
        if isfield(h, "Enabled") && islogical(h.Enabled) && isscalar(h.Enabled)
            s.Enabled = h.Enabled;
        end
        if isfield(h, "BaseURL") && isstring(h.BaseURL) && isscalar(h.BaseURL) && ~ismissing(h.BaseURL)
            s.BaseURL = h.BaseURL;
        end
    end
    if isempty(opts.Enabled) && isempty(opts.BaseURL)
        return
    end

    if ~isempty(opts.Enabled)
        s.Enabled = opts.Enabled;
    end
    if ~isempty(opts.BaseURL)
        base = strtrim(opts.BaseURL);
        if ismissing(base) || (strlength(base) > 0 && ...
                isempty(regexp(base, CarasLabDBApp.HelpBasePattern, "once")))
            error("CarasLabDBApp:badHelpAddress", ...
                "The help's address must start with https:// and hold no spaces.");
        end
        s.BaseURL = base;
    end
    p.Help = s;
    setpref(group, "Prefs", p);
end

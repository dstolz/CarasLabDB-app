function url = helpUrl(topic, base)
%HELPURL The web page that explains one window or action of the app, or "".
%
%   url = CarasLabDBApp.helpUrl(topic) looks TOPIC up (for example
%   "app.husbandry") in wiki/help-topics.json beside this class folder and
%   returns the address of its page and section in the app's wiki. The
%   wiki's address is CarasLabDBApp.HelpBase, or the one this computer was
%   given (CarasLabDBApp.helpSettings).
%
%   url = CarasLabDBApp.helpUrl(topic, base) uses the wiki at BASE.
%
%   "" for a topic that is not in the map, a map that cannot be read, or an
%   address that is not an https one: nothing is thrown, since help must not
%   get in the way of the window it is about. The map is read when it is
%   first asked for, not when the app starts, and kept until MATLAB ends or
%   the function is cleared. No database, window or network is used.
%
%   See also CARASLABDBAPP/OPENHELP, CARASLABDBAPP/HELPSETTINGS.

    arguments
        topic (1,1) string
        base (1,1) string = ""
    end

    persistent sections         % containers.Map: topic -> "Page#anchor"
    url = "";
    try
        if isempty(sections)
            file = fullfile(fileparts(fileparts(mfilename("fullpath"))), "wiki", "help-topics.json");
            if ~isfile(file)
                return
            end
            map = jsondecode(fileread(file));
            found = containers.Map("KeyType", "char", "ValueType", "char");
            for k = 1:numel(map.topics)
                t = map.topics(k);
                found(t.topic) = [t.page '#' t.anchor];
            end
            sections = found;
        end
        if ismissing(topic) || ~isKey(sections, char(topic))
            return
        end
        section = string(sections(char(topic)));
        if strlength(base) == 0
            base = CarasLabDBApp.helpSettings().BaseURL;
        end
        if strlength(base) == 0
            base = CarasLabDBApp.HelpBase;
        end
        if isempty(regexp(base, CarasLabDBApp.HelpBasePattern, "once")) || ...
                isempty(regexp(section, '^[A-Za-z0-9-]+#[a-z0-9_-]+$', "once"))
            return
        end
        url = regexprep(base, '/+$', '') + "/" + section;
    catch
        url = "";
    end
end

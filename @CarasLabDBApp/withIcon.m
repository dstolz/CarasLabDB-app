function b = withIcon(b, name)
%WITHICON Give a button one of the app's icons, beside its text.
%
%   b = CarasLabDBApp.withIcon(b, name) sets the Icon of button B to
%   icons/<name>.svg and returns B. The button keeps its text: an icon helps
%   to find a button again, it never says alone what the button does. An icon
%   that is missing, or that this release does not take, leaves the button as
%   it was: a picture never keeps a window from opening.
%
%   See also CARASLABDBAPP/ICONFILE.

    arguments
        b (1,1)
        name (1,1) string
    end

    f = CarasLabDBApp.iconFile(name);
    if strlength(f) == 0
        return
    end
    try
        b.Icon = char(f);
    catch
        % no icon; the button's text and tooltip say what it does
    end
end

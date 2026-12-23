function f = iconFile(name)
%ICONFILE The file of one of the app's button icons, or "" when there is none.
%
%   f = CarasLabDBApp.iconFile(name) is the full path of icons/<name>.svg in
%   this class folder, or "" when that file is missing: a button then simply
%   has no icon. The drawings are the app's own, 16 by 16 pixels, in colours
%   that show on a light and on a dark window alike, so there is one file per
%   icon and no choice by theme.
%
%   See also CARASLABDBAPP/WITHICON.

    arguments
        name (1,1) string
    end

    f = string(fullfile(fileparts(mfilename("fullpath")), "icons", name + ".svg"));
    if ~isfile(f)
        f = "";
    end
end

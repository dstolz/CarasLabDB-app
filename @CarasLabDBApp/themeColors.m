function c = themeColors(where)
%THEMECOLORS The app's few colours with a meaning, for a window's theme.
%
%   c = CarasLabDBApp.themeColors(fig) gives the colours for the theme of the
%   figure FIG: on R2025a and later a uifigure follows the desktop's theme,
%   which may be dark; on R2024b there are no themes and the light colours
%   are given. c = CarasLabDBApp.themeColors("light") or ("dark") asks for
%   one of the two. No colour of text or background is written anywhere else
%   in the app. A window keeps the colours of the theme it was opened in.
%
%   Text colours: Text, Note, Hint (grey explanations), Error, Good, Caution,
%   and the muted rows of a table, GreyRow (no longer in force), DoneRow and
%   OffRow. TableText is a table's own text in that theme (never set).
%   Backgrounds: Window (what a label stands on), Table, NoticeBg (with
%   NoticeText), WarnRow, ErrorRow, OkRow, BadCell, Track and Fill (the
%   progress bar), Rule, the two weight bands LowBg / LowText and CriticalBg
%   / CriticalText (the forms page's, in both themes), and EventTypes, a
%   struct with a colour for each event type (the dashboard's).
%
%   See also CARASLABDBAPP/APPLYFILTERS, CARASLABDBAPP/SHOWHUSBANDRYENTRY.

    arguments
        where = "light"
    end

    dark = local_isDark(where);

    % The forms page's orange and red, with its text colour on them.
    c.LowBg = [0.918 0.416 0.047];          % #ea6a0c
    c.LowText = [0.114 0.141 0.200];        % #1d2433
    c.CriticalBg = [0.753 0.224 0.169];     % #c0392b
    c.CriticalText = [1 1 1];
    c.Fill = [0.30 0.62 0.36];

    types = ["birth", "55A868"; "surgery", "C44E52"; "recording", "4C72B0"; ...
        "behavior", "DD8452"; "husbandry", "8172B3"; "endpoint", "937860"; ...
        "histology", "DA8BC3"; "analysis", "3FA7B7"; "observation", "A39B2C"];
    scale = 1;

    if ~dark
        c.Window = [0.94 0.94 0.94];
        c.Table = [1 1 1];
        c.TableText = [0 0 0];
        c.Text = [0 0 0];
        c.Note = [0.25 0.25 0.25];
        c.Hint = [0.35 0.35 0.35];
        c.Error = [0.65 0.10 0.10];
        c.Good = [0.10 0.45 0.10];
        c.Caution = [0.55 0.30 0.00];
        c.GreyRow = [0.55 0.55 0.55];
        c.DoneRow = [0.45 0.45 0.45];
        c.OffRow = [0.50 0.50 0.50];
        c.NoticeBg = [1 0.96 0.80];
        c.NoticeText = [0.30 0.22 0];
        c.WarnRow = [1.00 0.95 0.75];
        c.ErrorRow = [1.00 0.85 0.85];
        c.OkRow = [0.85 0.95 0.85];
        c.BadCell = [1.00 0.80 0.80];
        c.Track = [0.88 0.88 0.88];
        c.Rule = [0.6 0.6 0.6];
    else
        c.Window = [0.15 0.15 0.15];
        c.Table = [0.12 0.12 0.12];
        c.TableText = [0.90 0.90 0.90];
        c.Text = [0.92 0.92 0.92];
        c.Note = [0.85 0.85 0.85];
        c.Hint = [0.72 0.72 0.72];
        c.Error = [1.00 0.55 0.50];
        c.Good = [0.55 0.85 0.55];
        c.Caution = [1.00 0.75 0.35];
        c.GreyRow = [0.62 0.62 0.62];
        c.DoneRow = [0.62 0.62 0.62];
        c.OffRow = [0.62 0.62 0.62];
        c.NoticeBg = [0.25 0.20 0.02];
        c.NoticeText = [1.00 0.92 0.65];
        c.WarnRow = [0.36 0.29 0.05];
        c.ErrorRow = [0.42 0.14 0.14];
        c.OkRow = [0.12 0.32 0.16];
        c.BadCell = [0.48 0.16 0.16];
        c.Track = [0.30 0.30 0.30];
        c.Rule = [0.45 0.45 0.45];
        scale = 0.55;                       % darkened, under the light text
    end

    c.EventTypes = struct();
    for i = 1:size(types, 1)
        h = char(types(i, 2));
        rgb = [hex2dec(h(1:2)), hex2dec(h(3:4)), hex2dec(h(5:6))] / 255;
        c.EventTypes.(char(types(i, 1))) = rgb * scale;
    end
end

% =============================================================================
function dark = local_isDark(where)
    %LOCAL_ISDARK Whether WHERE ("light", "dark" or a figure) is the dark theme.
    dark = false;
    try
        if isstring(where) || ischar(where)
            dark = lower(string(where)) == "dark";
        elseif isprop(where, "Theme")           % R2025a and later
            t = where.Theme;
            if ~isempty(t) && isprop(t, "BaseColorStyle")
                dark = lower(string(t.BaseColorStyle)) == "dark";
            end
        end
    catch
        dark = false;
    end
end

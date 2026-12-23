function buildUI(obj)
%BUILDUI Construct the main window: toolbar, filter panel, tabs and tables.
%
%   Applies remembered geometry and the active-view toggle from preferences,
%   builds the three rows of actions (Add; Selected row; Tools, with what
%   acts on the tab shown at its far end, directly above the tabs), the
%   browse tabs
%   (Projects/Subjects/Sessions/Events/Artifacts, and the colony's
%   Protocols/Assignments/Protocol use/Breeder pairs/Litters) plus the
%   Custom SQL tab, wires
%   callbacks, and selects the last-used tab.
%
%   All obj-touching construction is done here in the primary method (a class
%   method with access to private members and permission to reference the
%   restricted callbacks); only obj-free geometry helpers are local functions.
%
%   See also CARASLABDBAPP, CARASLABDBAPP/REFRESHACTIVETAB.

    obj.TabKeys = ["projects", "subjects", "sessions", "events", "artifacts", ...
        "protocols", "assignments", "usage", "pairs", "litters"];

    % ---- main figure --------------------------------------------------------
    pos = obj.Prefs.Geometry;
    if isempty(pos) || numel(pos) ~= 4
        pos = local_center(1180, 720);
    else
        pos = local_clampToMonitor(reshape(double(pos), 1, 4));
    end
    obj.Fig = uifigure("Name", "CarasLabDB Explorer " + CarasLabDBApp.Version, "Position", pos, ...
        "CloseRequestFcn", @(s,e) obj.pOnClose(s,e), ...
        "KeyPressFcn", @(s,e) obj.onKeyPress(s,e));
    look = CarasLabDBApp.themeColors(obj.Fig);  % the window's theme: light or dark

    root = uigridlayout(obj.Fig, [5 1]);
    root.RowHeight = {28, 28, 28, '1x', 24};
    root.ColumnWidth = {'1x'};
    root.RowSpacing = 4;
    root.Padding = [6 6 6 6];

    % Three rows of actions, each with its name in front, and a vertical
    % rule between the groups of a row. The buttons are found by their text
    % (tests), and every one says its shortcut in its tooltip.
    NAME = 86;      % width of a row's name
    RULE = 1;       % width of the rule between two groups
    icon = @(b, name) CarasLabDBApp.withIcon(b, name);

    % ---- row 1: add a record, in the order of the tabs ----------------------
    ab = local_actionRow(root, 1, ...
        {NAME, 110, 112, 114, 102, 158, RULE, 118, '1x', 98, 74}, "actions:add");
    uilabel(ab, "Text", "Add", "FontWeight", "bold");
    icon(uibutton(ab, "Text", "Add Project", ...
        "Tooltip", "Add a project, with its people and links (Ctrl+Shift+P)", ...
        "ButtonPushedFcn", @(~,~) obj.onAddMenu("project")), "addproject");
    obj.UI.Actions = struct();      % the buttons that depend on the tab (pUpdateActions)
    obj.UI.Actions.subject = icon(uibutton(ab, "Text", "Add Subject", ...
        "ButtonPushedFcn", @(~,~) obj.onAddMenu("subject")), "addsubject");
    icon(uibutton(ab, "Text", "Add Session", "Tooltip", "Add a session (Ctrl+Shift+N)", ...
        "ButtonPushedFcn", @(~,~) obj.onAddMenu("session")), "addsession");
    icon(uibutton(ab, "Text", "Add Event", ...
        "Tooltip", "Add an event: surgery, recording, behavior, … (Ctrl+Shift+E)", ...
        "ButtonPushedFcn", @(~,~) obj.onAddMenu("event")), "addevent");
    obj.UI.Actions.colony = icon(uibutton(ab, "Text", "Add colony record…", ...
        "ButtonPushedFcn", @(s,e) obj.onColonyAdd(s,e)), "addcolony");
    local_rule(ab, look);
    icon(uibutton(ab, "Text", "Husbandry…", ...
        "Tooltip", "Enter today's weights and water for all animals (Ctrl+H)", ...
        "ButtonPushedFcn", @(s,e) obj.onHusbandry(s,e)), "husbandry");
    uilabel(ab, "Text", "");   % spacer
    icon(uibutton(ab, "Text", "Shortcuts", "Tooltip", "Keyboard shortcuts (Ctrl+?)", ...
        "ButtonPushedFcn", @(~,~) CarasLabDBApp.showShortcutHelp(obj.Fig, "main")), "keyboard");
    icon(uibutton(ab, "Text", "Help", ...
        "Tooltip", "More about this window, in the web browser (F1)", ...
        "ButtonPushedFcn", @(s,e) obj.onHelp(s,e)), "help");

    % ---- row 2: the selected row --------------------------------------------
    % What each one does on the tab shown, and whether it applies there at
    % all, is CarasLabDBApp.rowAction's; pUpdateActions sets it. Retract is
    % last, apart from the everyday actions.
    rb = local_actionRow(root, 2, ...
        {NAME, 138, 86, 110, RULE, 44, 116, 102, 142, RULE, 112, '1x'}, "actions:row");
    uilabel(rb, "Text", "Selected row", "FontWeight", "bold");
    obj.UI.Actions.edit = icon(uibutton(rb, "Text", "Edit / Supersede", ...
        "ButtonPushedFcn", @(s,e) obj.onEditSelected(s,e)), "edit");
    obj.UI.Actions.tags = icon(uibutton(rb, "Text", "Tags…", ...
        "ButtonPushedFcn", @(s,e) obj.onEditTags(s,e)), "tags");
    obj.UI.Actions.variables = icon(uibutton(rb, "Text", "Variables…", ...
        "ButtonPushedFcn", @(s,e) obj.onEditVariables(s,e)), "variables");
    local_rule(rb, look);
    uilabel(rb, "Text", "Its file", "HorizontalAlignment", "right", ...
        "Tooltip", "The file of the row selected on the Files tab");
    obj.UI.Actions.locate = icon(uibutton(rb, "Text", "Locate file…", ...
        "ButtonPushedFcn", @(s,e) obj.onLocateFile(s,e)), "locate");
    obj.UI.Actions.copies = icon(uibutton(rb, "Text", "Copy of…", ...
        "ButtonPushedFcn", @(s,e) obj.onArtifactCopies(s,e)), "copies");
    obj.UI.Actions.disposition = icon(uibutton(rb, "Text", "File disposition…", ...
        "ButtonPushedFcn", @(s,e) obj.onFileDisposition(s,e)), "disposition");
    local_rule(rb, look);
    obj.UI.Actions.retract = icon(uibutton(rb, "Text", "Retract…", ...
        "ButtonPushedFcn", @(s,e) obj.onRetract(s,e)), "retract");
    uilabel(rb, "Text", "");   % spacer

    % ---- row 3: files on the NAS | the database | the tab shown --------------
    tb = local_actionRow(root, 3, ...
        {NAME, 152, 148, RULE, 104, 80, '1x', 54, 92, 122, 92}, "actions:tools");
    uilabel(tb, "Text", "Tools", "FontWeight", "bold");
    icon(uibutton(tb, "Text", "Copy / move files…", ...
        "Tooltip", "Copy or move files to another folder; their records follow (Ctrl+M)", ...
        "ButtonPushedFcn", @(s,e) obj.onCopyMoveFiles(s,e)), "transfer");
    icon(uibutton(tb, "Text", "Scan directories…", ...
        "Tooltip", "The NAS directories searched for new files, and how often (Ctrl+Shift+D)", ...
        "ButtonPushedFcn", @(s,e) obj.onScanDirectories(s,e)), "scandirs");
    local_rule(tb, look);
    icon(uibutton(tb, "Text", "Integrity…", ...
        "Tooltip", "Show the database integrity report (Ctrl+I)", ...
        "ButtonPushedFcn", @(s,e) obj.onIntegrity(s,e)), "integrity");
    icon(uibutton(tb, "Text", "Ask…", ...
        "Tooltip", "Ask the database questions in plain language; it only reads, and every " + ...
        "tool call is listed with its result (Ctrl+Shift+A)", ...
        "ButtonPushedFcn", @(s,e) obj.onChat(s,e)), "ask");
    uilabel(tb, "Text", "");   % spacer
    uilabel(tb, "Text", "This tab", "FontWeight", "bold", "HorizontalAlignment", "right");
    icon(uibutton(tb, "Text", "Refresh", ...
        "Tooltip", "Read the tab shown from the database again (Ctrl+R)", ...
        "ButtonPushedFcn", @(s,e) obj.onReload(s,e)), "refresh");
    icon(uibutton(tb, "Text", "Export → WS", ...
        "Tooltip", "Export the table shown to the MATLAB workspace (Ctrl+E)", ...
        "ButtonPushedFcn", @(s,e) obj.onExport(s,e)), "export");
    obj.UI.ActiveOnly = uicheckbox(tb, "Text", "Active only", ...
        "Value", logical(obj.Prefs.UseActiveViews), ...
        "Tooltip", "Show current rows only. Untick to see every version, " + ...
            "including superseded and retracted rows.", ...
        "ValueChangedFcn", @(s,e) obj.onRefresh(s,e));

    % ---- body: filter panel | tab group ------------------------------------
    body = uigridlayout(root, [1 2]);
    body.Layout.Row = 4; body.Layout.Column = 1;
    body.ColumnWidth = {330, '1x'};
    body.Padding = [0 0 0 0];
    body.ColumnSpacing = 6;

    % ---- filter panel -------------------------------------------------------
    panel = uipanel(body, "Title", "Search & Filter");
    panel.Layout.Row = 1; panel.Layout.Column = 1;

    nRows = obj.NumFilterRows;
    fg = uigridlayout(panel, [nRows + 5, 1]);
    fg.RowHeight = [{28, 30, 30, 22}, repmat({30}, 1, nRows), {34}];
    fg.ColumnWidth = {'1x'};
    fg.RowSpacing = 5;
    fg.Padding = [8 8 8 8];

    uilabel(fg, "Text", "Quick subject search", "FontWeight", "bold");

    qrow = uigridlayout(fg, [1 2]);
    qrow.ColumnWidth = {'1x', 80};
    qrow.Padding = [0 0 0 0];
    obj.UI.QuickSearch = uieditfield(qrow, "text", ...
        "Placeholder", "subject_id contains…", ...
        "Tooltip", "Part of a subject id, e.g. 0123. Enter applies.", ...
        "ValueChangedFcn", @(s,e) obj.onRefresh(s,e));
    obj.UI.QuickRegex = uicheckbox(qrow, "Text", "regex", ...
        "Tooltip", "Read the search text as a regular expression", ...
        "ValueChangedFcn", @(s,e) obj.onRefresh(s,e));

    % Tag filter, same grammar as the web dashboard (see buildWhere): all
    % tokens must hold, -tok must not, ns:* = any tag of ns, a bare word is
    % tag:<word>. Enter applies it, like the other filter fields.
    trow = uigridlayout(fg, [1 2]);
    trow.ColumnWidth = {40, '1x'};
    trow.Padding = [0 0 0 0];
    uilabel(trow, "Text", "Tags", "FontWeight", "bold");
    obj.UI.TagFilter = uieditfield(trow, "text", ...
        "Value", char(obj.Prefs.LastTagFilter), ...
        "Placeholder", "stage:raw -qc:fail topic:*", ...
        "Tooltip", "Space-separated tags that must all be present; -tag excludes; " + ...
            "ns:* = any tag of ns; a bare word = tag:word. Enter applies.", ...
        "ValueChangedFcn", @(s,e) obj.onRefresh(s,e));

    uilabel(fg, "Text", "Column filters (all must hold)", "FontWeight", "bold");

    modes = {'Exact', 'Contains', 'Regex', 'Range'};
    obj.UI.Filter = struct("Col", {}, "Mode", {}, "Val", {}, "Val2", {});
    for i = 1:nRows
        fr = uigridlayout(fg, [1 4]);
        fr.ColumnWidth = {'1.1x', '0.9x', '1x', '1x'};
        fr.Padding = [0 0 0 0];
        fr.ColumnSpacing = 4;
        colDd = uidropdown(fr, "Items", {'(none)'}, "Value", '(none)');
        modeDd = uidropdown(fr, "Items", modes, "Value", 'Exact');
        % A uifigure does not forward keystrokes to the figure KeyPressFcn
        % while a text field has focus, so Enter is applied here instead.
        valEd = uieditfield(fr, "text", "Placeholder", "value", ...
            "Tooltip", "Value to match. On a date column, a date written " + ...
                "yyyy-MM-dd means that whole day.", ...
            "ValueChangedFcn", @(s,e) obj.onRefresh(s,e));
        val2Ed = uieditfield(fr, "text", "Placeholder", "…to (range)", ...
            "Tooltip", "Upper end of a Range. A date written yyyy-MM-dd " + ...
                "includes that whole day.", ...
            "ValueChangedFcn", @(s,e) obj.onRefresh(s,e));
        obj.UI.Filter(i) = struct("Col", colDd, "Mode", modeDd, ...
            "Val", valEd, "Val2", val2Ed);
    end

    brow = uigridlayout(fg, [1 2]);
    brow.ColumnWidth = {'1x', '1x'};
    brow.Padding = [0 0 0 0];
    icon(uibutton(brow, "Text", "Apply", "Tooltip", "Apply filters (Enter)", ...
        "ButtonPushedFcn", @(s,e) obj.onRefresh(s,e)), "filter");
    icon(uibutton(brow, "Text", "Clear", "Tooltip", "Clear filters (Esc)", ...
        "ButtonPushedFcn", @(s,e) obj.onClearFilters(s,e)), "clear");

    % ---- tab group with browse tabs ----------------------------------------
    % Above the tabs, a notice while colony records are entered in the lab's
    % master log and not here; without it its row has no height (pUpdateActions).
    right = uigridlayout(body, [2 1]);
    right.Layout.Row = 1; right.Layout.Column = 2;
    right.RowHeight = {0, '1x'};
    right.ColumnWidth = {'1x'};
    right.RowSpacing = 0;
    right.Padding = [0 0 0 0];
    obj.UI.NoticeGrid = right;
    obj.UI.Notice = uilabel(right, "Tag", "colony:notice", "WordWrap", "on", "Visible", "off", ...
        "Text", "Until cut-over, colony records (animals, pairs, litters, protocols, births, " + ...
            "endpoints) are entered in the master log and copied in from it. The approved " + ...
            "numbers are still set here: Protocol use or Protocols tab.", ...
        "FontColor", look.NoticeText, "BackgroundColor", look.NoticeBg);
    tg = uitabgroup(right);
    tg.Layout.Row = 2; tg.Layout.Column = 1;
    tg.SelectionChangedFcn = @(s,e) obj.onTabChanged(s,e);
    obj.UI.TabGroup = tg;

    defs = obj.pTabDefs();
    obj.UI.Tabs = struct();
    obj.UI.Tables = struct();
    for k = 1:numel(defs)
        d = defs(k);
        tabH = uitab(tg, "Title", d.Title, "Tag", char(d.Key));
        try
            tabH.Tooltip = local_tabTip(d.Key);
        catch
            % what the tab holds, for a new user; the title is enough without it
        end
        tgrid = uigridlayout(tabH, [1 1]);
        tgrid.Padding = [4 4 4 4];
        tblH = uitable(tgrid, ...
            "ColumnSortable", true, ...
            "SelectionType", "row", ...
            "Multiselect", "off", ...
            "RowName", {});
        % Keep the selection's position in the sorted display, so that
        % pSelectedId can cross-check the row before anything is edited.
        % If this release has no SelectionChangedFcn the table still works;
        % pSelectedId then refuses to act on a row of a sorted table.
        tabKey = d.Key;
        try
            tblH.SelectionChangedFcn = @(~, e) obj.onTableSelection(tabKey, e);
        catch
        end
        obj.DisplaySel.(char(tabKey)) = [];
        obj.UI.Tabs.(d.Key) = tabH;
        obj.UI.Tables.(d.Key) = tblH;
    end

    % ---- Custom SQL tab -----------------------------------------------------
    sqlTab = uitab(tg, "Title", "Custom SQL", "Tag", "sql");
    sg = uigridlayout(sqlTab, [4 1]);
    sg.RowHeight = {28, 140, 34, '1x'};
    sg.ColumnWidth = {'1x'};
    sg.Padding = [6 6 6 6];
    sg.RowSpacing = 6;

    sqlTop = uigridlayout(sg, [1 3]);
    sqlTop.ColumnWidth = {90, '1x', 90};
    sqlTop.Padding = [0 0 0 0];
    uilabel(sqlTop, "Text", "Recall:", "HorizontalAlignment", "right");
    obj.UI.SqlHistory = uidropdown(sqlTop, ...
        "Items", local_historyItems(obj.Prefs.SqlHistory), ...
        "Value", "(history)", ...
        "ValueChangedFcn", @(s,e) obj.pRecallSql(s,e));
    icon(uibutton(sqlTop, "Text", "Run", "Tooltip", "Run query (Ctrl+Enter)", ...
        "ButtonPushedFcn", @(~,~) obj.runCustomSQL()), "run");

    obj.UI.SqlEditor = uitextarea(sg, "Value", cellstr(splitlines(obj.Prefs.LastSql)));
    obj.UI.SqlEditor.FontName = "monospaced";

    % Say what the panel does, not more: one statement in a READ ONLY
    % transaction stops an accidental write; it is not an access control.
    uilabel(sg, "Text", ...
        "Runs one SELECT/WITH statement in a READ ONLY transaction that is rolled back (60 s limit). " + ...
        "Use Export → WS to capture results.", ...
        "WordWrap", "on", ...
        "Tooltip", "A guard against accidental writes, not a security boundary: " + ...
            "what you may read or change is decided by your database login.", ...
        "FontColor", look.Hint);

    obj.UI.SqlResults = uitable(sg, "ColumnSortable", true, "RowName", {});

    % ---- status bar ---------------------------------------------------------
    obj.UI.Status = uilabel(root, "Text", "Ready.", "HorizontalAlignment", "left");
    obj.UI.Status.Layout.Row = 5; obj.UI.Status.Layout.Column = 1;
    % Who the entries of this session are recorded under, by name where the
    % person can be read (the id alone says little to the person reading it).
    person = obj.Db.CurrentPersonId;
    if ismissing(person)
        who = "(no person set)";
    else
        who = person;
        try
            P = obj.Db.getPersons(PersonId = person);
            if height(P) > 0
                who = string(P.full_name(1));
            end
        catch
            who = person;
        end
    end
    obj.pStatus("Connected · schema " + obj.Db.Schema + " · person " + who);

    % ---- restore last tab, then populate filter columns --------------------
    keys = string({tg.Children.Tag});
    want = obj.Prefs.LastTab;
    if ~ismember(want, keys)
        want = defs(1).Key;
    end
    tg.SelectedTab = tg.Children(find(keys == want, 1));
    obj.pPopulateFilterColumns();
    obj.pUpdateActions();
end

% ---- obj-free helpers --------------------------------------------------------
function g = local_actionRow(root, row, widths, tag)
    %LOCAL_ACTIONROW One row of the main window's actions; its children fill it from the left.
    g = uigridlayout(root, [1 numel(widths)], "Tag", tag);
    g.Layout.Row = row;
    g.Layout.Column = 1;
    g.ColumnWidth = widths;
    g.ColumnSpacing = 6;
    g.Padding = [0 0 0 0];
end

function local_rule(g, look)
    %LOCAL_RULE A vertical rule between two groups of actions.
    uipanel(g, "BorderType", "none", "BackgroundColor", look.Rule);
end

function tip = local_tabTip(key)
    %LOCAL_TABTIP What a browse tab holds, in a few words.
    switch key
        case "projects",    tip = "The lab's projects, with their people and links";
        case "subjects",    tip = "The animals";
        case "sessions",    tip = "Recording and behavior sessions of a subject";
        case "events",      tip = "What was done: births, surgeries, recordings, behavior, " + ...
                "husbandry, histology, analyses, …";
        case "artifacts",   tip = "The files on lab storage, each with the event that made it";
        case "protocols",   tip = "IACUC protocols, and whether they are expired";
        case "assignments", tip = "Which protocol each subject is on";
        case "usage",       tip = "Animals used against the approved number, per protocol and species";
        case "pairs",       tip = "The breeding colony's pairs";
        case "litters",     tip = "The litters of the breeding pairs";
        otherwise,          tip = "";
    end
end

function items = local_historyItems(hist)
    items = ["(history)"; hist(:)];
    items = cellstr(items);
end

function pos = local_center(w, h)
    su = get(groot, "ScreenSize");
    pos = [max(1, su(3)/2 - w/2), max(1, su(4)/2 - h/2), w, h];
end

function pos = local_clampToMonitor(pos)
    %LOCAL_CLAMPTOMONITOR Keep remembered geometry on a monitor that still exists.
    %   Geometry saved while docked on a second display would otherwise reopen
    %   the window off-screen, where it cannot be reached or moved back.
    mons = get(groot, "MonitorPositions");
    if isempty(mons)
        return
    end
    areas = zeros(size(mons, 1), 1);
    for i = 1:size(mons, 1)
        areas(i) = local_overlap(pos, mons(i, :));
    end
    [bestArea, best] = max(areas);
    if bestArea <= 0
        best = 1;               % nothing visible anywhere -> primary monitor
    end
    m = mons(best, :);
    w = min(pos(3), m(3));
    h = min(pos(4), m(4));
    x = min(max(pos(1), m(1)), m(1) + m(3) - w);
    y = min(max(pos(2), m(2)), m(2) + m(4) - h);
    pos = [x, y, w, h];
end

function a = local_overlap(p, m)
    dx = max(0, min(p(1) + p(3), m(1) + m(3)) - max(p(1), m(1)));
    dy = max(0, min(p(2) + p(4), m(2) + m(4)) - max(p(2), m(2)));
    a = dx * dy;
end

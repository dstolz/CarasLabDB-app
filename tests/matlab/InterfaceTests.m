classdef InterfaceTests < matlab.unittest.TestCase
%INTERFACETESTS The app's icons, tooltips and shortcut lists, read from its files.
%
%   results = runtests("tests/matlab/InterfaceTests.m")
%
%   No database, network or display: the windows are not opened. The tests
%   read the source of @CarasLabDBApp (which icon a button is given, whether
%   it has a tooltip, which keys a window's KeyPressFcn takes) and call the
%   static methods that need no window. What a window looks like is
%   TagGuiTests' and a person's to say.
%
%   See also CARASLABDBAPP/ICONFILE, CARASLABDBAPP/WITHICON,
%   CARASLABDBAPP/ROWACTION, CARASLABDBAPP/SHOWSHORTCUTHELP.

    properties (Constant)
        % each window's name in showShortcutHelp, and the file that takes its keys
        Windows = ["main", "CarasLabDBApp"; "form", "pFormDialog"; "login", "loginDialog"; ...
            "export", "exportToWorkspace"; "tags", "showTagEditor"; ...
            "variables", "showVariableEditor"; "project", "showProjectEditor"; ...
            "retract", "showRetractDialog"; "disposition", "showFileDispositionDialog"; ...
            "husbandry", "showHusbandryEntry"; "integrity", "showIntegrityReport"; ...
            "findfile", "showFindFileDialog"; "fileaccess", "showFileAccessDialog"; ...
            "scandirs", "showScanDirectoriesDialog"; "transfer", "showFileTransferDialog"; ...
            "copies", "showArtifactCopyDialog"; "chat", "showChatWindow"]
    end

    methods (Test)
        function everyIconTheCodeNamesIsAnSvgFile(tc)
            used = InterfaceTests.iconsUsed();
            tc.assertNotEmpty(used);
            for name = used
                f = CarasLabDBApp.iconFile(name);
                tc.verifyTrue(strlength(f) > 0 && isfile(f), "icons/" + name + ".svg is there");
            end
            listing = dir(fullfile(InterfaceTests.appFolder(), "icons", "*"));
            listing = listing(~[listing.isdir]);
            [~, names, ext] = fileparts(string({listing.name}));
            tc.verifyEqual(unique(ext), ".svg", "nothing but SVG files in the icon folder");
            tc.verifyEqual(sort(reshape(names, 1, [])), sort(used), "every icon file is used");
        end

        function theIconsAreWellFormedAndSmall(tc)
            listing = dir(fullfile(InterfaceTests.appFolder(), "icons", "*.svg"));
            tc.assertNotEmpty(listing);
            parser = matlab.io.xml.dom.Parser;
            for k = 1:numel(listing)
                f = fullfile(listing(k).folder, listing(k).name);
                txt = string(fileread(f));
                tc.verifyWarningFree(@() parser.parseString(char(txt)), listing(k).name + " is well-formed XML");
                tc.verifyTrue(startsWith(txt, "<svg xmlns=""http://www.w3.org/2000/svg"" " + ...
                    "width=""16"" height=""16"" viewBox=""0 0 16 16"">"), ...
                    listing(k).name + " is an SVG of 16 by 16 pixels");
                tc.verifyFalse(contains(txt, ["<text", "<image", "<script", "href"]), ...
                    listing(k).name + " is drawn from shapes only (no font, no other file)");
            end
        end

        function aMissingIconLeavesTheButtonAsItIs(tc)
            tc.verifyEqual(CarasLabDBApp.iconFile("no_such_icon"), "");
            tc.verifyTrue(endsWith(CarasLabDBApp.iconFile("refresh"), "refresh.svg"));
            b = struct("Text", "Refresh");      % stands in for a button
            tc.verifyEqual(CarasLabDBApp.withIcon(b, "no_such_icon"), b);
            b = CarasLabDBApp.withIcon(b, "refresh");
            tc.verifyEqual(string(b.Icon), CarasLabDBApp.iconFile("refresh"));
            tc.verifyEqual(b.Text, "Refresh", "the text stays");
        end

        function theShortcutListIsATableOfTwoColumns(tc)
            % shortcutRows: the keys in the first column and what they do in
            % the second; a line that goes on has an empty first column; what
            % every window has ends the keys; an empty row, then the notes, a
            % label in the first column and a sentence in the second alone.
            lines = [ ...
                "Ctrl+S           Save the row"; ...
                "Ctrl+Shift+N     Add a row, and say"; ...
                "                 where it goes"; ...
                ""; ...
                "File names:      the whole name"; ...
                "Nothing is deleted and nothing is overwritten by it."];
            always = ["F1               More about this window"; "Ctrl+?           Show this list"];
            rows = CarasLabDBApp.shortcutRows(lines, always);
            tc.verifyEqual(rows, [ ...
                "Ctrl+S",       "Save the row"; ...
                "Ctrl+Shift+N", "Add a row, and say"; ...
                "",             "where it goes"; ...
                "F1",           "More about this window"; ...
                "Ctrl+?",       "Show this list"; ...
                "",             ""; ...
                "File names:",  "the whole name"; ...
                "",             "Nothing is deleted and nothing is overwritten by it."]);
            tc.verifyEqual(CarasLabDBApp.shortcutRows(lines(1), strings(0, 1)), ["Ctrl+S", "Save the row"], ...
                "no notes: no empty row");
            tc.verifyEqual(CarasLabDBApp.shortcutRows(strings(0, 1)), strings(0, 2));
            % Every list of the app, as it is written, gives a table: no row
            % without text in its second column but the one that parts the notes.
            help = InterfaceTests.source("showShortcutHelp");
            tc.verifySubstring(help, "CarasLabDBApp.shortcutRows(lines(1:end - 2), lines(end - 1:end))");
            tc.verifySubstring(help, """ColumnName"", {'Keys', 'What they do'}");
        end

        function everyButtonHasATooltip(tc)
            % In the call that makes it, or from rowAction for the
            % main window's buttons that depend on the tab (obj.UI.Actions).
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            n = 0;
            for k = 1:numel(listing)
                src = InterfaceTests.source(erase(string(listing(k).name), ".m"));
                calls = regexp(src, '[^\n]*uibutton\(.*?"ButtonPushedFcn"', "match");
                for c = reshape(string(calls), 1, [])
                    n = n + 1;
                    tc.verifyTrue(contains(c, """Tooltip""") || contains(c, "obj.UI.Actions."), ...
                        listing(k).name + ": " + extractBefore(c + blanks(120), 120));
                end
            end
            tc.verifyGreaterThan(n, 60, "the buttons were found in the source");
        end

        function rowActionSaysWhereAnActionApplies(tc)
            entities = ["project", "subject", "session", "event", "artifact", ...
                "protocol", "assignment", "usage", "pair", "litter", ""];
            applies = struct( ...
                "edit", ["project", "subject", "session", "event", "protocol", "usage", "pair", "litter"], ...
                "tags", ["project", "subject", "session", "event", "artifact"], ...
                "variables", ["project", "subject", "session", "event", "artifact"], ...
                "locate", "artifact", "copies", "artifact", "disposition", "artifact", ...
                "retract", ["event", "artifact", "assignment"], ...
                "colony", entities);
            for action = reshape(string(fieldnames(applies)), 1, [])
                for entity = entities
                    [enabled, tip, label] = CarasLabDBApp.rowAction(action, entity);
                    what = action + " on '" + entity + "'";
                    tc.verifyEqual(enabled, ismember(entity, applies.(action)), what);
                    tc.verifySubstring(tip, "Ctrl+", what + ": the tooltip names a shortcut");
                    tc.verifyGreaterThan(strlength(label), 0, what);
                end
            end
            [~, ~, label] = CarasLabDBApp.rowAction("retract", "assignment");
            tc.verifyEqual(label, "Withdraw…", "an assignment is withdrawn, not retracted");
            tc.verifyError(@() CarasLabDBApp.rowAction("nothing", "event"), ...
                "MATLAB:validators:mustBeMember");
        end

        function theShortcutListsAreWhatTheWindowsTake(tc)
            % showShortcutHelp's list of each window against the keys its
            % KeyPressFcn tests for. Ctrl+? is added to every list, and every
            % window takes it. Enter in the tag editor and in the chat is
            % the text box's own (ValueChangedFcn), so no KeyPressFcn has it.
            help = InterfaceTests.source("showShortcutHelp");
            tc.verifySubstring(help, "Ctrl+?           Show this list");
            tc.verifySubstring(help, """F1               More about this window, in the web browser""", ...
                "added to every list, as Ctrl+? is");
            contexts = regexp(help, 'case "(\w+)"', "tokens");
            contexts = string([contexts{:}]);
            tc.verifyEqual(sort(contexts), sort(InterfaceTests.Windows(:, 1)'), ...
                "every list belongs to a window named here");
            for w = InterfaceTests.Windows'
                listed = InterfaceTests.listedKeys(help, w(1));
                [bound, body] = InterfaceTests.boundKeys(InterfaceTests.source(w(2)));
                if ismember(w(1), ["tags", "chat"])
                    listed = setdiff(listed, "Enter");
                end
                tc.verifyNotEmpty(bound, w(1));
                tc.verifyEqual(union(listed, "F1"), bound, "the shortcuts of window '" + w(1) + "'");
                tc.verifySubstring(body, "showShortcutHelp(", w(1) + ": Ctrl+? opens the list");
                buttons = InterfaceTests.source(InterfaceTests.buttonFile(w));
                tc.verifySubstring(buttons, """Text"", ""Shortcuts""", w(1) + ": a button opens it too");
                tc.verifySubstring(buttons, """Text"", ""Help""", w(1) + ": and one the help page");
            end
        end
    end

    methods (Test)
        function everyTopicTheCodeNamesHasItsPage(tc)
            % Each window's F1 and Help name a topic, and each topic named
            % anywhere in the app is in wiki/help-topics.json. That the page
            % and its heading exist is tests/check_wiki.py's.
            base = "https://example.invalid/wiki";
            n = 0;
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            for k = 1:numel(listing)
                src = InterfaceTests.source(erase(string(listing(k).name), ".m"));
                t = regexp(src, '"(app(?:\.[a-z]+)+)"', "tokens");
                if isempty(t)
                    continue
                end
                for topic = unique(string([t{:}]))
                    n = n + 1;
                    tc.verifyTrue(startsWith(CarasLabDBApp.helpUrl(topic, base), base + "/"), ...
                        topic + " (" + listing(k).name + ")");
                end
            end
            tc.verifyGreaterThan(n, 20, "the topics were found in the source");
            for w = InterfaceTests.Windows'
                [~, body] = InterfaceTests.boundKeys(InterfaceTests.source(w(2)));
                tc.verifyTrue(contains(body, "CarasLabDBApp.openHelp(") || ...
                    (w(1) == "main" && contains(body, "obj.onHelp()")), w(1) + ": F1 opens its page");
            end
        end

        function helpUrlGivesAnHttpsPageOrNothing(tc)
            base = "https://example.invalid/wiki";
            url = CarasLabDBApp.helpUrl("app.husbandry", base);
            tc.verifyTrue(startsWith(url, base + "/") && contains(url, "#"), url);
            tc.verifyEqual(CarasLabDBApp.helpUrl("app.husbandry", base + "/"), url, "one slash only");
            tc.verifyTrue(startsWith(CarasLabDBApp.helpUrl("app.husbandry", CarasLabDBApp.HelpBase), ...
                "https://github.com/"));
            for topic = ["", "app.nothing", "app.Husbandry", string(missing)]
                tc.verifyEqual(CarasLabDBApp.helpUrl(topic, base), "", "no such topic");
            end
            for bad = ["http://example.invalid/wiki", "file:///tmp/wiki", "https://", ...
                    "https://example.invalid/a b", "javascript:alert(1)", "https://example.invalid/?q="]
                tc.verifyEqual(CarasLabDBApp.helpUrl("app.husbandry", bad), "", bad);
            end
        end

        function helpCanBeSwitchedOffAndPointedElsewhere(tc)
            had = ispref("CarasLabDBApp", "Prefs");
            saved = [];
            if had
                saved = getpref("CarasLabDBApp", "Prefs");
                rmpref("CarasLabDBApp", "Prefs");
            end
            tc.addTeardown(@() InterfaceTests.restorePrefs(had, saved));
            s = CarasLabDBApp.helpSettings();
            tc.verifyEqual(s, struct("Enabled", true, "BaseURL", ""), "the default");
            CarasLabDBApp.helpSettings(Enabled=false);
            CarasLabDBApp.helpSettings(BaseURL="https://example.invalid/wiki");
            s = CarasLabDBApp.helpSettings();
            tc.verifyEqual(s, struct("Enabled", false, "BaseURL", "https://example.invalid/wiki"));
            tc.verifyTrue(startsWith(CarasLabDBApp.helpUrl("app.main"), "https://example.invalid/wiki/"));
            tc.verifyFalse(CarasLabDBApp.openHelp("app.main"), "switched off: no browser is opened");
            tc.verifyError(@() CarasLabDBApp.helpSettings(BaseURL="http://example.invalid"), ...
                "CarasLabDBApp:badHelpAddress");
            tc.verifyEqual(CarasLabDBApp.helpSettings(), s, "a refused address changes nothing");
        end
    end

    methods (Static, Access = private)
        function restorePrefs(had, saved)
            if had
                setpref("CarasLabDBApp", "Prefs", saved);
            elseif ispref("CarasLabDBApp", "Prefs")
                rmpref("CarasLabDBApp", "Prefs");
            end
        end

        function d = appFolder()
            d = string(fileparts(which("CarasLabDBApp")));
        end

        function txt = source(name)
            txt = string(fileread(fullfile(InterfaceTests.appFolder(), name + ".m")));
            txt = replace(txt, sprintf("\r\n"), newline);
        end

        function names = iconsUsed()
            %ICONSUSED The names the code gives withIcon: ...), "name") after a button's callback.
            names = strings(1, 0);
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            for k = 1:numel(listing)
                src = InterfaceTests.source(erase(string(listing(k).name), ".m"));
                t = regexp(src, '"ButtonPushedFcn", @\([^)]*\) [^\n]*\), "([a-z]+)"\)', "tokens");
                if ~isempty(t)
                    names = [names, reshape(string([t{:}]), 1, [])]; %#ok<AGROW>
                end
            end
            names = unique(names);
        end

        function keys = listedKeys(help, context)
            %LISTEDKEYS The keys at the start of the lines of one window's list, sorted.
            block = regexp(help, "case """ + context + """\s*lines = \[(.*?)""\];", "tokens", "once");
            t = regexp(string(block), '"((?:Ctrl\+(?:Shift\+)?)?(?:[A-Z]|Enter|Esc|Delete|Up)) {2,}', "tokens");
            keys = unique(string([t{:}]));
        end

        function [keys, body] = boundKeys(src)
            %BOUNDKEYS The keys a window's KeyPressFcn tests for, written as the lists write them.
            body = regexp(src, 'function onKey(?:Press)?\((.*?)\n\s*function ', "tokens", "once");
            body = string(body);
            keys = strings(1, 0);
            for line = reshape(splitlines(body), 1, [])
                if isempty(regexp(line, '^\s*(?:else)?if ', "once"))
                    continue
                end
                t = regexp(line, 'key == "(\w+)"', "tokens");
                for k = string([t{:}])
                    switch k
                        case "return",  name = "Enter";
                        case "escape",  name = "Esc";
                        case "delete",  name = "Delete";
                        case "uparrow", name = "Up";
                        otherwise,      name = upper(k);
                    end
                    if contains(line, "&& shift"), name = "Shift+" + name; end
                    if contains(line, "&& ctrl"),  name = "Ctrl+" + name;  end
                    keys(end+1) = name; %#ok<AGROW>
                end
            end
            keys = unique(keys);
        end

        function f = buttonFile(w)
            %BUTTONFILE The file that builds window W: the main window's buttons are in buildUI.
            f = w(2);
            if w(1) == "main"
                f = "buildUI";
            end
        end
    end
end

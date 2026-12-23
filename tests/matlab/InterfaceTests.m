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
                "colony", entities, "subject", entities);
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

        function whatTheMasterLogHoldsIsNotOfferedUntilCutOver(tc)
            % colonyOffers follows the list of lab.fn_colony_entry_guard, and
            % says the reason; with the switch on "database" (or an answer
            % this app does not know) everything is offered.
            held = {
                "add", ["subject", "pair", "litter", "protocol", "assignment", "birth", "endpoint"]
                "edit", ["pair", "litter", "protocol", "assignment", "birth", "endpoint"]
                "withdraw", "assignment"
                "retract", ["birth", "endpoint"]
                "field", ["project_id", "sex", "date_of_birth", "notes"]
                "variable", ["subject:marking", "subject:lab member", "subject:slide box", ...
                    "subject:housed with which non-littermates", "project:data log number"]};
            free = {
                "add", ["project", "session", "usage", "surgery", "recording", "behavior", ...
                    "husbandry", "histology", "analysis"]
                "edit", ["project", "subject", "session", "event", "usage", "surgery", "observation", ""]
                "withdraw", ""
                "retract", ["surgery", "observation", "husbandry", ""]
                "field", ["subject_id", "species_code", "strain", "genotype", "source"]
                "variable", ["subject:baseline weight", "session:marking", "subject:data log number", "subject:-"]};
            for k = 1:size(held, 1)
                for what = held{k, 2}
                    label = held{k, 1} + " " + what;
                    [offered, why] = CarasLabDBApp.colonyOffers("master_log", held{k, 1}, what);
                    tc.verifyFalse(offered, label);
                    tc.verifySubstring(why, "entered in the master log until cut-over", label);
                    for where = ["database", "elsewhere"]
                        [offered, why] = CarasLabDBApp.colonyOffers(where, held{k, 1}, what);
                        tc.verifyTrue(offered, label + ", " + where);
                        tc.verifyEqual(why, "", label + ", " + where);
                    end
                end
                for what = free{k, 2}
                    [offered, why] = CarasLabDBApp.colonyOffers("master_log", free{k, 1}, what);
                    tc.verifyTrue(offered, free{k, 1} + " " + what);
                    tc.verifyEqual(why, "");
                end
            end
        end

        function buttonsSayTheMasterLogUntilCutOver(tc)
            % rowAction with where colony records are entered: what is
            % closed is disabled, with its shortcut and the reason in the
            % tooltip; every other answer is the one without the switch.
            entities = ["project", "subject", "session", "event", "artifact", ...
                "protocol", "assignment", "usage", "pair", "litter", ""];
            closedOn = struct( ...
                "edit", ["protocol", "assignment", "pair", "litter"], ...
                "tags", strings(1, 0), "variables", strings(1, 0), "locate", strings(1, 0), ...
                "copies", strings(1, 0), "disposition", strings(1, 0), ...
                "retract", "assignment", ...
                "colony", setdiff(entities, ["usage", "protocol"]), "subject", entities);
            for action = reshape(string(fieldnames(closedOn)), 1, [])
                for entity = entities
                    what = action + " on '" + entity + "'";
                    [on, tip, label] = CarasLabDBApp.rowAction(action, entity);
                    [on1, tip1, label1, closed] = CarasLabDBApp.rowAction(action, entity, "database");
                    tc.verifyEqual({on1, tip1, label1, closed}, {on, tip, label, ""}, what);
                    [on1, tip1, label1, closed] = CarasLabDBApp.rowAction(action, entity, "master_log");
                    tc.verifyEqual(label1, label, what);
                    if action == "colony" && entity == "protocol"
                        % approved numbers are not held: it stays for them
                        tc.verifyTrue(on1, what);
                        tc.verifyEqual(closed, "", what);
                        tc.verifySubstring(tip1, "approved number", what);
                        tc.verifySubstring(tip1, "master log until cut-over", what);
                        tc.verifySubstring(tip1, "(Ctrl+Shift+B)", what);
                    elseif ismember(entity, closedOn.(action))
                        tc.verifyFalse(on1, what);
                        tc.verifyTrue(startsWith(tip1, label + " (Ctrl+"), what + ": its shortcut");
                        tc.verifyTrue(endsWith(tip1, closed), what + ": the reason");
                        tc.verifySubstring(closed, "Colony records are entered in the master log until " + ...
                            "cut-over; they are copied in from it.");
                        tc.verifySubstring(closed, "Protocol use tab", what);
                    else
                        tc.verifyEqual({on1, tip1, closed}, {on, tip, ""}, what);
                    end
                end
            end
        end

        function aRefusalIsShownInTheDatabasesWords(tc)
            sentence = "colony records are entered in the master log until cut-over: " + ...
                "subject SUBJ-ID-0123 was not added";
            hint = "Enter it in the master log; the scheduled copy brings it into the database.";
            want = sentence + newline + newline + hint;
            context = "CONTEXT:  PL/pgSQL function lab.fn_require_colony_entry(text) line 15 at RAISE";
            tc.verifyEqual(CarasLabDBApp.refusalText("Driver Error: ERROR:  " + sentence + newline + ...
                "HINT:  " + hint + newline + context), want);
            tc.verifyEqual(CarasLabDBApp.refusalText("Driver Error: ERROR:  " + sentence + sprintf("\r\n") + ...
                "  Hint: " + hint), want);
            tc.verifyEqual(CarasLabDBApp.refusalText("ERROR: " + sentence + newline + context), sentence);
            tc.verifyEqual(CarasLabDBApp.refusalText(sentence), sentence, "without the driver's words");
            % and no window shows it in any other way: whatever writes what
            % the master log holds hands its error to pTellRefusal first
            for name = ["showSubjectEditor", "showColonyEditor", "showEventEditor", ...
                    "showVariableEditor", "showRetractDialog"]
                tc.verifySubstring(InterfaceTests.source(name), "obj.pTellRefusal(", name);
            end
        end

        function theAppMakesNoSubjectId(tc)
            % The next pup ids are the database's (CarasLabDB.nextPupIds).
            tc.verifyFalse(isfile(fullfile(InterfaceTests.appFolder(), "pupIds.m")));
            tc.verifyFalse(ismember("pupIds", string(methods("CarasLabDBApp"))));
            tc.verifySubstring(InterfaceTests.source("pPupsSection"), "obj.Db.nextPupIds(n)");
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            for k = 1:numel(listing)
                src = char(InterfaceTests.source(erase(string(listing(k).name), ".m")));
                tc.verifyEmpty(regexp(src, 'SUBJ-ID-(?:\[|%|"|'')', "once"), listing(k).name + ...
                    ": no pattern of the lab's ids and none put together");
            end
        end

        function theBrowseTabsHeadTheirColumnsInWords(tc)
            % Every column a tab offers has a heading of its own, no two the
            % same on one tab; a column the table does not know keeps its name.
            tabs = regexp(InterfaceTests.source("CarasLabDBApp"), ...
                '"Key", "(\w+)", "Title".*?"Columns", \[(.*?)\]', "tokens");
            tc.assertNumElements(tabs, 10);
            for k = 1:numel(tabs)
                key = string(tabs{k}{1});
                cols = regexp(string(tabs{k}{2}), '"(\w+)"', "tokens");
                cols = string([cols{:}]);
                words = CarasLabDBApp.columnHeading(key, cols);
                tc.verifySize(words, size(cols), key);
                tc.verifyFalse(any(words == cols), key + ": every column has words");
                tc.verifyNumElements(unique(words), numel(words), key + ": no heading twice");
            end
            tc.verifyEqual(CarasLabDBApp.columnHeading("subjects", ...
                ["subject_id", "project_id", "species_code", "date_of_birth", "a_new_column"]), ...
                ["Subject", "Project", "Species", "Born", "a_new_column"]);
            tc.verifyEqual(CarasLabDBApp.columnHeading("projects", ["project_id", "name"]), ...
                ["Project id", "Project"], "a tab's own key is not a reference");
        end

        function aReferenceShowsTheRecordsName(tc)
            T = table(["u1"; "u2"; missing], int16([1; 2; 3]), ["a"; "b"; "c"], ...
                'VariableNames', {'project_id', 'storage_root_id', 'subject_id'});
            names = struct("project", struct("Id", "U1", "Name", "Alpha"), ...
                "root", struct("Id", "1", "Name", "NAS"));
            shown = CarasLabDBApp.displayRows(T, "subjects", names);
            tc.verifyEqual(shown.project_id, ["Alpha"; "u2"; missing], ...
                "an id with no name, and a missing one, stay");
            tc.verifyEqual(shown.storage_root_id, ["NAS"; "2"; "3"]);
            tc.verifyEqual(shown.subject_id, T.subject_id);
            shown = CarasLabDBApp.displayRows(T, "projects", names);
            tc.verifyEqual(shown.project_id, T.project_id, "the Projects tab's own key");
            tc.verifyEqual(CarasLabDBApp.displayRows(T, "subjects", struct()), T, "no names read");
        end

        function theColoursCanBeReadInBothThemes(tc)
            % WCAG contrast of every text colour on what it stands on: 4.5 or
            % more. In the light theme the muted rows and the dashboard's
            % event colours are what they always were, a little less.
            for theme = ["light", "dark"]
                c = CarasLabDBApp.themeColors(theme);
                pairs = {
                    c.Text, c.Window; c.Note, c.Window; c.Hint, c.Window
                    c.Error, c.Window; c.Good, c.Window; c.Caution, c.Window
                    c.NoticeText, c.NoticeBg; c.LowText, c.LowBg; c.CriticalText, c.CriticalBg
                    c.TableText, c.Table; c.TableText, c.WarnRow; c.TableText, c.ErrorRow
                    c.TableText, c.OkRow; c.TableText, c.BadCell};
                for i = 1:size(pairs, 1)
                    tc.verifyGreaterThanOrEqual(InterfaceTests.contrast(pairs{i, 1}, pairs{i, 2}), ...
                        4.5, theme + ", pair " + i);
                end
                least = 4.5;
                if theme == "light", least = 3; end
                for muted = ["GreyRow", "DoneRow", "OffRow"]
                    tc.verifyGreaterThanOrEqual(InterfaceTests.contrast(c.(muted), c.Table), ...
                        least, theme + ", " + muted);
                end
                if theme == "light", least = 4; end
                for type = reshape(string(fieldnames(c.EventTypes)), 1, [])
                    tc.verifyGreaterThanOrEqual( ...
                        InterfaceTests.contrast(c.TableText, c.EventTypes.(type)), least, ...
                        theme + ", " + type);
                end
            end
            light = CarasLabDBApp.themeColors("light");
            tc.verifyEqual(light.Hint, [0.35 0.35 0.35]);
            tc.verifyEqual(light.NoticeBg, [1 0.96 0.80]);
            tc.verifyEqual(CarasLabDBApp.themeColors(struct()), light, "no theme: the light one");
        end

        function noColourIsWrittenOutsideTheOnePlace(tc)
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            for k = 1:numel(listing)
                name = erase(string(listing(k).name), ".m");
                if name == "themeColors", continue; end
                src = char(InterfaceTests.source(name));
                tc.verifyEmpty(regexp(src, '(?:Color"?\s*[,=]|colour\s*=)\s*\[[0-9.]', "once"), name);
            end
        end

        function everyEditInPlaceSendsWhatItLoaded(tc)
            % Every update* call of the client passes Expect=: the database
            % refuses the write when somebody else changed the row.
            calls = "db\.(update[A-Z]\w*|setProtocolSpeciesLimit)\([^;]*;";
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            n = 0;
            for k = 1:numel(listing)
                src = InterfaceTests.source(erase(string(listing(k).name), ".m"));
                % a comment line: "." would run on over line ends, so [^\n]
                src = regexprep(src, "(?m)^[ \t]*%[^\n]*$", "");
                found = regexp(src, "(?i)" + calls, "match");
                for c = reshape(string(found), 1, [])
                    n = n + 1;
                    tc.verifySubstring(c, "Expect=", listing(k).name);
                end
            end
            tc.verifyEqual(n, 10, "the calls were found in the source");
        end

        function aFormThatWritesSaysSave(tc)
            % "Save" is pFormDialog's button; only the choice of a new
            % event's type asks for "OK".
            listing = dir(fullfile(InterfaceTests.appFolder(), "*.m"));
            ok = strings(1, 0);
            for k = 1:numel(listing)
                name = erase(string(listing(k).name), ".m");
                calls = regexp(InterfaceTests.source(name), 'pFormDialog\([^;]*;', "match");
                for c = reshape(string(calls), 1, [])
                    if contains(c, """OK""") && name ~= "pFormDialog"
                        ok(end+1) = name; %#ok<AGROW>
                        tc.verifySubstring(c, "New event", name);
                    end
                end
            end
            tc.verifyEqual(ok, "showEventEditor");
            form = InterfaceTests.source("pFormDialog");
            tc.verifySubstring(form, "button (1,1) string {mustBeMember(button, [""Save"", ""OK""])} = ""Save""");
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

        function r = contrast(a, b)
            %CONTRAST The WCAG contrast ratio of two RGB colours.
            L = [local_luminance(a), local_luminance(b)];
            r = (max(L) + 0.05) / (min(L) + 0.05);

            function y = local_luminance(rgb)
                lin = rgb / 12.92;
                high = rgb > 0.03928;
                lin(high) = ((rgb(high) + 0.055) / 1.055) .^ 2.4;
                y = dot([0.2126 0.7152 0.0722], lin);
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

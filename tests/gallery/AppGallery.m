classdef (SharedTestFixtures = {LabScratchDb}) AppGallery < matlab.unittest.TestCase
%APPGALLERY Pictures of the app's windows, for whoever cannot start the app.
%
%   Run by MAKE_GALLERY (in this folder), not by run_matlab_tests: this is
%   no test of anything and is kept out of tests/matlab, whose every test
%   class is run. Each method opens one window on made-up rows in the
%   scratch database of LABSCRATCHDB, copies the screen (Xvfb's screen file,
%   TAGGUITESTS_FRAMEBUFFER) into the folder of APPGALLERY_DIR and closes
%   the window. tests/screen_to_log.py --gallery then prints the pictures.
%
%   Each picture is two files: gallery-<name>.xwd, the whole screen, and
%   gallery-<name>.txt, the window's place on it as "x y width height" in
%   pixels from the screen's top left corner.
%
%   A modal window blocks in uiwait, so it is opened from the method while a
%   timer waits until it is up, takes the picture and ends the wait, as the
%   GUI tests drive theirs (TAGGUITESTS). Nothing is pressed and nothing is
%   saved in any window.
%
%   See also LABSCRATCHDB, TAGGUITESTS.

    properties
        Db      % CarasLabDB of the scratch database
        App     % the CarasLabDBApp shown
    end

    properties (Constant)
        Settle = 2          % seconds a window is given to finish once it is seen on the screen
        DrawLimit = 40      % seconds a window may take to appear on the screen at all
        TimeLimit = 90      % seconds one picture may take before every window is closed
        World = "AppGallery_world"      % groot appdata: the ids of the rows (STOCK)
    end

    methods (TestClassSetup)
        function stock(tc)
            %STOCK The rows the pictures show.
            fx = tc.getSharedTestFixtures("LabScratchDb");
            tc.assumeTrue(fx.Available, fx.Reason);
            tc.Db = fx.Db;

            had = ispref("CarasLabDBApp", "Prefs");
            saved = [];
            if had
                saved = getpref("CarasLabDBApp", "Prefs");
            end
            tc.addTeardown(@() AppGallery.restorePrefs(had, saved));
            tc.addTeardown(@() AppGallery.forget());

            db = fx.Db;
            at = @(day, hour) datetime(2026, 12, day, hour, 0, 0, "TimeZone", "local");
            gerbil = "meriones_unguiculatus";
            w.Project = db.addProject(Name="Hearing in noise", ...
                Description="Detection of tones in background noise", ProtocolIds="R-JAN-25-03", ...
                StartedOn=datetime(2026, 1, 5));
            second = db.addProject(Name="Cortical plasticity", StartedOn=datetime(2026, 6, 1));
            subjects = "SUBJ-ID-" + ["0120", "0121", "0122", "0123", "0124", "0125"];
            sexes = ["F", "M", "F", "M", "F", "M"];
            weights = [71.9, 78.4, 69.5, 80.2, 66.3, 75];
            for k = 1:numel(subjects)
                project = w.Project;
                if k > 4, project = second; end
                db.addSubject(SubjectId=subjects(k), ProjectId=project, SpeciesCode=gerbil, ...
                    Sex=sexes(k), DateOfBirth=datetime(2026, 5, 10 + k));
                db.addHusbandryEvent(SubjectId=subjects(k), OccurredAt=at(18, 9), ...
                    Measure="weight", WeightG=weights(k));
                db.setVariable("subject", subjects(k), "baseline weight", 80, Units="g");
            end
            w.Subject = subjects(4);
            db.addSurgeryEvent(SubjectId=w.Subject, OccurredAt=at(3, 10), ...
                Procedure="electrode implant", TargetRegion="auditory cortex", Hemisphere="L");
            w.Artifacts = strings(1, 0);
            for k = 1:3
                label = "2026-12-" + string(9 + k) + "_rec";
                folder = "recordings/" + w.Subject + "/" + label;
                session = db.addSession(SubjectId=w.Subject, Label=label, StorageRootId=fx.RootId, ...
                    RelativePath=folder, StartedAt=at(9 + k, 13), Rig="rig1");
                w.Event = db.addRecordingEvent(SubjectId=w.Subject, SessionId=session, ...
                    OccurredAt=at(9 + k, 13), AcquisitionSystemCode="intan_rhx", ...
                    SampleRateHz=30000, NChannels=64, DurationS=1800.5, Notes="quiet, no movement");
                files = ["amplifier.dat", "info.rhd"];
                for n = 1:numel(files)
                    [~, ~, ext] = fileparts(files(n));
                    w.Artifacts(end+1) = db.addArtifact(ProducedByEventId=w.Event, ...
                        StorageRootId=fx.RootId, RelativePath=folder + "/" + files(n), ...
                        Checksum=LabScratchDb.checksum(900 + 10*k + n), SizeBytes=4096*k*n, ...
                        Role="raw", Format=extractAfter(ext, 1), SubjectId=w.Subject, SessionId=session);
                end
            end
            db.addTag("artifact", w.Artifacts(end), ["stage:raw", "auditory_cortex"]);
            db.addProtocol(Code="R-JAN-25-03", Title="Hearing in noise in gerbils", ...
                ApprovedOn=datetime(2025, 1, 15), ExpiresOn=datetime(2028, 1, 14));
            db.setProtocolSpeciesLimit("R-JAN-25-03", gerbil, 40);
            db.addProtocol(Code="R-NEW-26-01", Title="A protocol without a number yet");
            for k = 1:4
                db.assignProtocol(subjects(k), "R-JAN-25-03", AssignedOn=datetime(2026, 8, 3));
            end
            db.addBreederPair(PairCode="BP-07", DamSubjectId=subjects(1), SireSubjectId=subjects(2), ...
                ArrivedOn=datetime(2026, 9, 1));
            db.addLitter(LitterId="BP-07-1", PairCode="BP-07", LitterNumber=1, ...
                BornOn=datetime(2026, 11, 20), NPups=5, ScheduledWeanOn=datetime(2026, 12, 20));
            setappdata(groot, AppGallery.World, w);
        end
    end

    methods (TestMethodSetup)
        function openApp(tc)
            if ispref("CarasLabDBApp", "Prefs")
                rmpref("CarasLabDBApp", "Prefs");
            end
            % A window that waits for an answer nobody gives ends with this.
            watchdog = timer("StartDelay", AppGallery.TimeLimit, "TimerFcn", ...
                @(~, ~) delete(findall(groot, "Type", "figure")));
            start(watchdog);
            tc.addTeardown(@() AppGallery.stopTimers(watchdog));
            tc.App = CarasLabDBApp(tc.Db);
            tc.addTeardown(@() AppGallery.closeApp(tc.App));
        end
    end

    methods (Test)
        function mainSubjects(tc)
            tc.tab("subjects", "01-main-subjects");
        end
        function mainArtifacts(tc)
            tc.tab("artifacts", "02-main-artifacts");
        end
        function mainAssignments(tc)
            tc.tab("assignments", "03-main-assignments");
        end
        function mainLittersUntilCutOver(tc)
            % the notice, and the buttons it disables, while colony records
            % are entered in the lab's master log
            fx = tc.getSharedTestFixtures("LabScratchDb");
            tc.addTeardown(@() fx.Admin.runCommand("UPDATE lab.colony_entry SET entered_in = 'database'"));
            fx.Admin.runCommand("UPDATE lab.colony_entry SET entered_in = 'master_log'");
            fig = tc.App.Fig;
            feval(fig.KeyPressFcn, fig, struct("Key", 'r', "Modifier", {{'control'}}, "Character", ''));
            tc.tab("litters", "13-main-litters-master-log");
        end
        function mainCustomSql(tc)
            tc.tab("sql", "04-main-custom-sql");
        end
        function shortcutHelp(tc)
            CarasLabDBApp.showShortcutHelp(tc.App.Fig, "main");
            list = findall(groot, "Type", "figure", "Tag", CarasLabDBApp.ShortcutsTag);
            closer = onCleanup(@() delete(list(isvalid(list))));
            AppGallery.capture(list(1), "05-shortcut-help");
        end
        function subjectEditor(tc)
            w = AppGallery.world();
            tc.dialog(@() tc.App.showSubjectEditor("edit", w.Subject), "06-subject-editor");
        end
        function eventEditor(tc)
            w = AppGallery.world();
            tc.dialog(@() tc.App.showEventEditor("supersede", "", w.Event), "07-event-editor");
        end
        function tagEditor(tc)
            w = AppGallery.world();
            tc.dialog(@() tc.App.showTagEditor("artifact", w.Artifacts(end)), "08-tag-editor");
        end
        function husbandryGrid(tc)
            tc.dialog(@() tc.App.showHusbandryEntry(), "09-husbandry", @AppGallery.typeWeights);
        end
        function approvedNumberForm(tc)
            % the form as Add colony record… on the Protocols tab opens it,
            % for a protocol with no number yet
            tc.dialog(@() tc.App.showColonyEditor("limit", "edit", "R-NEW-26-01"), ...
                "14-approved-number");
        end
        function colonyEditor(tc)
            tc.dialog(@() tc.App.showColonyEditor("litter", "add", ""), "10-add-litter");
        end
        function findMissingFiles(tc)
            w = AppGallery.world();
            tc.dialog(@() tc.App.showFindFileDialog(w.Artifacts(1:2)'), "11-find-missing-files");
        end
        function copyOrMoveFiles(tc)
            tc.dialog(@() tc.App.showFileTransferDialog(), "12-copy-move-files");
        end
    end

    methods (Access = private)
        function tab(tc, key, name)
            %TAB A picture of the main window on tab KEY.
            fig = tc.App.Fig;
            group = findall(fig, "Type", "uitabgroup");
            group.SelectedTab = findall(fig, "Type", "uitab", "Tag", key);
            feval(group.SelectionChangedFcn, group, []);    % a choice made by code calls nothing
            % The tab's own part of the window, right of the filters: a table
            % on a tab shown for the first time is drawn a while after the tab.
            AppGallery.capture(fig, name, [0.32 0.97]);
        end

        function dialog(~, openFcn, name, prepare)
            %DIALOG A picture of the modal window OPENFCN opens; PREPARE(f) is called on it first.
            if nargin < 4
                prepare = [];
            end
            t = timer("StartDelay", 0.5, "Period", 0.5, "ExecutionMode", "fixedSpacing", ...
                "TasksToExecute", 120, "TimerFcn", @(t, ~) AppGallery.drive(t, name, prepare));
            stopper = onCleanup(@() AppGallery.stopTimers(t));
            start(t);
            openFcn();                  % returns when DRIVE has ended the window's wait
            clear stopper
        end
    end

    methods (Static, Access = private)
        function drive(t, name, prepare)
            %DRIVE Timer callback of DIALOG: once a window waits, take its picture and let it go.
            f = findall(groot, "Type", "figure");
            f = f(arrayfun(@(x) strcmp(get(x, "WaitStatus"), "waiting"), f));
            if isempty(f)
                return                  % not open yet, or still being built
            end
            stop(t);
            f = f(1);
            try
                if ~isempty(prepare)
                    prepare(f);
                end
                AppGallery.capture(f, name);
            catch ME
                fprintf("(no picture %s: %s)\n", name, ME.message);
            end
            if isvalid(f)
                uiresume(f);
            end
        end

        function typeWeights(f)
            %TYPEWEIGHTS Weights as if typed, so that the three colours of the grid are seen.
            list = findall(f, "Type", "uitable");
            list.Data(1:3, 5) = {'79.1'; '67.2'; '63.8'};
            feval(list.CellEditCallback, list, []);
        end

        function capture(f, name, across)
            %CAPTURE Copy the screen and note where window F is on it.
            %   ACROSS, [from to] as parts of the window's width, is where
            %   something must be drawn before the picture is taken (the
            %   whole width when left out).
            if nargin < 3
                across = [0 1];
            end
            figure(f);
            folder = string(getenv("APPGALLERY_DIR"));
            screen = string(getenv("TAGGUITESTS_FRAMEBUFFER"));
            if strlength(folder) == 0 || ~isfile(screen)
                fprintf("(no picture %s: APPGALLERY_DIR and TAGGUITESTS_FRAMEBUFFER are needed)\n", name);
                return
            end
            % The first window of a MATLAB takes seconds to appear: a picture
            % taken before that is of an empty screen. So wait until the
            % window's place on the screen holds more than one colour, then
            % give it the time to finish.
            t0 = tic;
            seen = false;
            while ~seen && toc(t0) < AppGallery.DrawLimit
                drawnow;
                pause(0.2);
                seen = AppGallery.shown(screen, f, across);
            end
            if ~seen
                fprintf("(picture %s: nothing was drawn in the window's part [%g %g] after %d s)\n", ...
                    name, across(1), across(2), AppGallery.DrawLimit);
            end
            t0 = tic;
            while toc(t0) < AppGallery.Settle
                drawnow;
                pause(0.1);
            end
            if ~isfolder(folder)
                mkdir(folder);
            end
            file = fullfile(folder, "gallery-" + name);
            copyfile(screen, file + ".xwd", "f");
            p = f.Position;
            whole = get(groot, "ScreenSize");
            fid = fopen(file + ".txt", "w");
            fprintf(fid, "%d %d %d %d\n", round([p(1) - 1, whole(4) - (p(2) - 1) - p(4), p(3), p(4)]));
            fclose(fid);
            fprintf("Picture %s taken.\n", name);
        end

        function tf = shown(screen, f, across)
            %SHOWN Whether window F is drawn on the screen file SCREEN (an X window dump).
            %   True when one of a dozen rows across the window's place, from
            %   ACROSS(1) to ACROSS(2) of its width, holds more than one
            %   colour. A file that cannot be read as a dump answers false;
            %   nothing here throws.
            tf = false;
            try
                fid = fopen(screen, "r", "ieee-be");
                if fid < 0
                    return
                end
                closer = onCleanup(@() fclose(fid));
                h = fread(fid, 25, "uint32=>double");
                if numel(h) < 25 || h(2) ~= 7
                    return
                end
                width = h(5);
                height = h(6);
                bytesPerPixel = h(12) / 8;
                bytesPerLine = h(13);
                first = h(1) + 12 * h(20);          % header, then the colour table
                if bytesPerPixel < 1 || bytesPerPixel ~= floor(bytesPerPixel)
                    return
                end
                p = f.Position;
                whole = get(groot, "ScreenSize");
                x0 = max(0, round(p(1) - 1 + across(1) * p(3)));
                y0 = max(0, round(whole(4) - (p(2) - 1) - p(4)));
                x1 = min(width, round(p(1) - 1 + across(2) * p(3)));
                y1 = min(height, round(whole(4) - (p(2) - 1)));
                if x1 - x0 < 2 || y1 - y0 < 2
                    return
                end
                for part = 0.2:0.05:0.8
                    y = y0 + floor((y1 - y0) * part);
                    if fseek(fid, first + y * bytesPerLine + x0 * bytesPerPixel, "bof") ~= 0
                        return
                    end
                    row = fread(fid, (x1 - x0) * bytesPerPixel, "uint8=>double");
                    if numel(row) ~= (x1 - x0) * bytesPerPixel
                        return
                    end
                    px = reshape(row, bytesPerPixel, []);
                    if any(any(px ~= px(:, 1)))
                        tf = true;
                        return
                    end
                end
            catch
                tf = false;
            end
        end

        function w = world()
            w = getappdata(groot, AppGallery.World);
        end

        function forget()
            if isappdata(groot, AppGallery.World)
                rmappdata(groot, AppGallery.World);
            end
        end

        function closeApp(app)
            if ~isempty(app) && isvalid(app)
                delete(app);
            end
            delete(findall(groot, "Type", "figure"));
        end

        function stopTimers(t)
            if isvalid(t)
                stop(t);
                delete(t);
            end
        end

        function restorePrefs(had, saved)
            if had
                setpref("CarasLabDBApp", "Prefs", saved);
            elseif ispref("CarasLabDBApp", "Prefs")
                rmpref("CarasLabDBApp", "Prefs");
            end
        end
    end
end

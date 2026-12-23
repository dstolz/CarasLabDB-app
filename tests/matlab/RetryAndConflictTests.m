classdef RetryAndConflictTests < matlab.unittest.TestCase
%RETRYANDCONFLICTTESTS What the editors decide after a failed save and before an edit.
%
%   The database-free rules of two things, without a database or a window:
%   what is said and allowed when writing an event or a husbandry batch
%   raised an error (CarasLabDBApp.saveOutcome, batchOutcome,
%   batchConflict, sameDayWeightLines), and whether someone else changed a record while its
%   form was open (CarasLabDBApp.rowConflicts, conflictText), what a form
%   sends as the values it was loaded with (expectedValues) and what is said
%   when the database refuses the write for them (rowChangedColumns,
%   staleText).
%
%   results = runtests("tests/matlab/RetryAndConflictTests.m")
%
%   See also CARASLABDBAPP.

    properties (Constant)
        Id = "0f8b6c1e-2d3a-4b5c-8d9e-0a1b2c3d4e5f"
    end

    methods (Test)
        % ---- one event ------------------------------------------------------
        function aStoredEventIsReportedAsSaved(tc)
            found = table("husbandry", datetime(2026, 12, 22, 9, 30, 0, "TimeZone", "America/New_York"), ...
                'VariableNames', {'event_type', 'occurred_at'});
            o = CarasLabDBApp.saveOutcome("connection lost", tc.Id, found);
            tc.verifyEqual(o.Kind, "saved");
            tc.verifySubstring(o.Message, "WAS saved");
            tc.verifySubstring(o.Message, "husbandry event");
            tc.verifySubstring(o.Message, "2026-12-22 09:30:00");
            tc.verifySubstring(o.Message, tc.Id);
            tc.verifyFalse(contains(o.Message, "Nothing was saved"));
        end

        function anEventNotThereIsReportedAsNotSaved(tc)
            o = CarasLabDBApp.saveOutcome("weight_g is not allowed", tc.Id, table());
            tc.verifyEqual(o.Kind, "notSaved");
            tc.verifyEqual(o.Message, "Nothing was saved: weight_g is not allowed");
        end

        function anUnansweredLookupIsUnknown(tc)
            o = CarasLabDBApp.saveOutcome("connection lost", tc.Id, []);
            tc.verifyEqual(o.Kind, "unknown");
            tc.verifySubstring(o.Message, "not known");
            tc.verifySubstring(o.Message, tc.Id);
            tc.verifyFalse(contains(o.Message, "Nothing was saved"));
        end

        % ---- a husbandry batch ----------------------------------------------
        function aFailedSheetIsNeverReportedAsNotSaved(tc)
            % Whatever the database answers: the error is told, and that
            % Save can be pressed again without writing a reading twice.
            kinds = ["none", "unknown", "recorded"];
            found = {strings(0, 1), [], ["SUBJ-ID-0422"; "SUBJ-ID-0423"]};
            for i = 1:numel(kinds)
                o = CarasLabDBApp.batchOutcome("connection lost", found{i});
                tc.verifyEqual(o.Kind, kinds(i));
                tc.verifySubstring(o.Message, "connection lost");
                tc.verifySubstring(o.Message, "Press Save again to find out");
                tc.verifySubstring(o.Message, "No reading is written twice");
                tc.verifyFalse(contains(o.Message, "Nothing was saved"), kinds(i));
            end
        end

        function whatTheDatabaseHoldsOfAFailedSheetIsSaid(tc)
            o = CarasLabDBApp.batchOutcome("e", strings(0, 1));
            tc.verifySubstring(o.Message, "holds none of its readings at this moment");
            o = CarasLabDBApp.batchOutcome("e", []);
            tc.verifySubstring(o.Message, "could not be asked");
            tc.verifySubstring(o.Message, "Events tab");
            o = CarasLabDBApp.batchOutcome("e", ["SUBJ-ID-0422"; "SUBJ-ID-0423"]);
            tc.verifySubstring(o.Message, "SUBJ-ID-0422" + newline + "SUBJ-ID-0423");
        end

        function aConflictThatCannotBeReadOffersNothing(tc)
            typed = tc.typedSheet();
            stored = tc.storedSheet();
            for none = {[], stored([], :)}
                o = CarasLabDBApp.batchConflict(typed, none{1});
                tc.verifyEqual(o.Kind, "unknown");
                tc.verifyEmpty(o.Options);
                tc.verifyEmpty(o.NewRows, "nothing is offered as not stored");
                tc.verifySubstring(o.Message, "Nothing was written now");
                tc.verifySubstring(o.Message, "could not be read");
            end
        end

        function aConflictShowsStoredAgainstTypedAndOffersOnlyTheNewRows(tc)
            % Row 1 as typed, 2 another weight, 3 blank now, 4 new, 5 blank.
            o = CarasLabDBApp.batchConflict(tc.typedSheet(), tc.storedSheet());
            tc.verifyEqual(o.Kind, "compared");
            tc.verifyEqual(o.Differ, [2; 3]);
            tc.verifyEqual(o.NewRows, 4);
            tc.verifyEqual(o.Options, {'Save those not stored', 'Close', 'Keep editing'});
            tc.verifySubstring(o.Message, "Nothing was written now");
            tc.verifySubstring(o.Message, ...
                "SUBJ-ID-0422:  stored 68.2 g; health: ok; on the screen 86.2 g; health: ok");
            tc.verifySubstring(o.Message, ...
                "SUBJ-ID-0423:  stored water 5 ml; note: shy; on the screen nothing");
            tc.verifySubstring(o.Message, "Stored as on the screen: SUBJ-ID-0421" + newline);
            tc.verifySubstring(o.Message, "Not stored:" + newline + "SUBJ-ID-0424:  70 g" + newline);
            tc.verifySubstring(o.Message, "writes these 1 reading(s) and no other at " + ...
                "2026-12-22 09:30:00, measure 'weight'");
            tc.verifySubstring(o.Message, "Ctrl+D");
            tc.verifyFalse(contains(o.Message, "SUBJ-ID-0425"), "a row blank in both");
        end

        function aConflictWithNoNewRowOffersNoWrite(tc)
            typed = tc.typedSheet();
            typed.weight_text(4) = "";
            o = CarasLabDBApp.batchConflict(typed, tc.storedSheet());
            tc.verifyEmpty(o.NewRows);
            tc.verifyEqual(o.Options, {'Close', 'Keep editing'});
            tc.verifyFalse(contains(o.Message, "Not stored"));
        end

        function anotherTimeOrMeasureIsADifference(tc)
            stored = tc.storedSheet();
            stored.same_time(:) = false;
            stored.at_text(:) = "2026-12-22 09:10:00";
            o = CarasLabDBApp.batchConflict(tc.typedSheet(), stored);
            tc.verifyEqual(o.Differ, [1; 2; 3]);
            tc.verifySubstring(o.Message, "SUBJ-ID-0421:  stored 71.9 g at 2026-12-22 09:10:00, " + ...
                "measure 'weight'; on the screen 71.9 g at 2026-12-22 09:30:00, measure 'weight'");

            stored = tc.storedSheet();
            stored.measure(:) = "health_check";
            o = CarasLabDBApp.batchConflict(tc.typedSheet(), stored);
            tc.verifyEqual(o.Differ, [1; 2; 3]);
        end

        function eachValueOfAReadingIsCompared(tc)
            stored = tc.storedSheet();
            stored = stored(1, :);
            typed = tc.typedSheet();
            typed = typed(1, :);
            for col = ["weight_text", "water_text", "health_status", "notes"]
                other = typed;
                other.(col) = "3";
                o = CarasLabDBApp.batchConflict(other, stored);
                tc.verifyEqual(o.Differ, 1, col);
            end
            % one number written in two ways is one number
            typed.weight_text = "1e-05";
            stored.weight_text = "0.00001";
            o = CarasLabDBApp.batchConflict(typed, stored);
            tc.verifyEmpty(o.Differ);
        end

        function whatBecameOfAStoredReadingIsSaid(tc)
            stored = tc.storedSheet();
            stored.state(1) = "retracted since";
            stored.state(2) = "corrected since";
            o = CarasLabDBApp.batchConflict(tc.typedSheet(), stored);
            tc.verifySubstring(o.Message, "SUBJ-ID-0421 (retracted since)");
            tc.verifySubstring(o.Message, "stored 68.2 g; health: ok (corrected since); on the screen");
        end

        function weightsOfTheDayAreListedForTheSubjectsWritten(tc)
            readings = table(["SUBJ-ID-0421"; "SUBJ-ID-0421"; "SUBJ-ID-0422"; "SUBJ-ID-0423"], ...
                ["09:30"; "08:00"; "09:30"; "09:30"], ...
                ["weight"; "weight"; "health_check"; "weight"], ...
                ["71.9"; "70.50"; string(missing); "65"], [true; false; true; true], ...
                'VariableNames', {'subject_id', 'at_time', 'measure', 'weight_text', 'same_time'});
            lines = CarasLabDBApp.sameDayWeightLines(readings, ["SUBJ-ID-0421"; "SUBJ-ID-0422"]);
            tc.verifyEqual(lines, [ ...
                "SUBJ-ID-0421:  71.9 g already recorded at this same time (09:30, measure weight)", ...
                "SUBJ-ID-0421:  70.50 g already recorded that day (08:00, measure weight)"]);
            tc.verifyEmpty(CarasLabDBApp.sameDayWeightLines(readings, "SUBJ-ID-0422"));
        end

        % ---- another person's change ----------------------------------------
        function unchangedColumnsAreNoConflict(tc)
            row = tc.sampleRow();
            [c, gone] = CarasLabDBApp.rowConflicts(row, row, ...
                ["notes", "strain", "size", "n", "at", "day", "empty"]);
            tc.verifyFalse(gone);
            tc.verifyEmpty(c, "NULL equals NULL, empty text equals empty text");
        end

        function onlyTheColumnsToBeWrittenAreCompared(tc)
            loaded = tc.sampleRow();
            now = loaded;
            now.notes = "B's note";
            now.size = 3;
            c = CarasLabDBApp.rowConflicts(loaded, now, ["strain", "size"]);
            tc.assertNumElements(c, 1);
            tc.verifyEqual(c(1).Col, "size");
            tc.verifyEqual(c(1).Was, 2);
            tc.verifyEqual(c(1).Now, 3);
        end

        function eachKindOfChangeIsSeen(tc)
            loaded = tc.sampleRow();
            now = loaded;
            now.notes = "B's note";
            now.strain = "x";                   % was NULL
            now.n = 5;                          % was NULL (NaN)
            now.at = loaded.at + seconds(1);
            now.day = loaded.day;               % was NaT: stays
            now.empty = string(missing);        % empty text is not NULL
            c = CarasLabDBApp.rowConflicts(loaded, now, ["notes", "strain", "n", "at", "day", "empty"]);
            tc.verifyEqual([c.Col], ["notes", "strain", "n", "at", "empty"]);
        end

        % ---- what Expect= is given --------------------------------------
        function loadedValuesAreExpectedAsTheirColumnsTakeThem(tc)
            row = table("u-1", string(missing), {'M'}, "", NaN, int16(2), 4, true, ...
                datetime(2026, 7, 2, 10, 0, 0), datetime(2026, 5, 1), NaT, "09:00", "", ...
                'VariableNames', {'project_id', 'strain', 'sex', 'notes', 'pair_with', ...
                'storage_root_id', 'n_pups', 'is_active', 'started_at', 'born_on', 'ended_at', ...
                'window_start_text', 'window_end_text'});
            e = CarasLabDBApp.expectedValues(row, string(row.Properties.VariableNames));
            tc.verifyEqual(e.project_id, "u-1");
            tc.verifyTrue(ismissing(e.strain), "NULL text");
            tc.verifyEqual(e.sex, "M", "a cell of a text column");
            tc.verifyEqual(e.notes, "", "an empty text that is stored is not NULL");
            tc.verifyTrue(isnan(e.pair_with));
            tc.verifyEqual(e.storage_root_id, int16(2), "a number in its own class");
            tc.verifyEqual(e.n_pups, 4);
            tc.verifyEqual(e.is_active, true);
            tc.verifyNotEmpty(e.started_at.TimeZone, "an unzoned time is made local");
            tc.verifyEqual(string(e.started_at, "yyyy-MM-dd HH:mm"), "2026-07-02 10:00", ...
                "the same clock time");
            tc.verifyEqual(e.born_on, datetime(2026, 5, 1));
            tc.verifyTrue(isnat(e.ended_at), "a time that is NULL");
            hours = CarasLabDBApp.expectedValues(row, ["window_start", "window_end"]);
            tc.verifyEqual(hours.window_start, "09:00", "from window_start_text");
            tc.verifyTrue(ismissing(hours.window_end), "no hours is NULL, not an empty text");
        end

        function aZonedTimeKeepsItsZone(tc)
            at = datetime(2026, 7, 2, 10, 0, 0, "TimeZone", "Asia/Tokyo");
            e = CarasLabDBApp.expectedValues(table(at, 'VariableNames', {'ended_at'}), "ended_at");
            tc.verifyEqual(e.ended_at, at);
            tc.verifyEqual(string(e.ended_at.TimeZone), "Asia/Tokyo");
        end

        function onlyTheColumnsAskedForAreExpected(tc)
            row = table("a", "b", 'VariableNames', {'notes', 'strain'});
            e = CarasLabDBApp.expectedValues(row, ["notes", "notes"]);
            tc.verifyEqual(string(fieldnames(e)), "notes");
        end

        function aColumnTheFormDidNotLoadIsRefused(tc)
            row = table("a", 'VariableNames', {'notes'});
            tc.verifyError(@() CarasLabDBApp.expectedValues(row, ["notes", "strain"]), ...
                "CarasLabDBApp:unknownColumn");
            tc.verifyError(@() CarasLabDBApp.expectedValues(row([], :), "notes"), ...
                "CarasLabDBApp:notOneRow");
        end

        % ---- a write the database refused as stale -----------------------
        function theColumnsThatDifferAreReadFromTheRefusal(tc)
            message = "lab.subject was not changed: the row no longer holds what was expected. " + ...
                "sex holds ""F""; notes holds ""a; strain holds b" + newline + "c""; " + ...
                "limit_note holds no value (NULL) (as the database holds it now; it may have " + ...
                "changed again since). Nothing was written; read the row again.";
            held = CarasLabDBApp.rowChangedColumns(message, ["notes", "sex", "limit_note"]);
            tc.verifyEqual([held.Col], ["sex", "notes", "limit_note"]);
            tc.verifyEqual(held(1).Held, "F");
            tc.verifyEqual(held(2).Held, "a; strain holds b" + newline + "c", ...
                "a value is taken whole");
            tc.verifyTrue(ismissing(held(3).Held));
            tc.verifyEmpty(CarasLabDBApp.rowChangedColumns(message, "note"), ...
                "note is not found in limit_note");
        end

        function aStaleSaveSaysLoadedHeldAndTyped(tc)
            message = "lab.subject was not changed: the row no longer holds what was expected. " + ...
                "sex holds ""F"" (as the database holds it now; it may have changed again " + ...
                "since). Nothing was written; read the row again.";
            changes = struct("Label", {"Sex", "Strain"}, "Old", {"""U""", "(empty)"}, ...
                "New", {"""M""", """mine"""}, "Col", {"sex", "strain"});
            msg = CarasLabDBApp.staleText("subject SUBJ-ID-0123", message, changes);
            tc.verifySubstring(msg, "Somebody changed this record while you had it open. " + ...
                "Nothing was written.");
            tc.verifySubstring(msg, "Sex:  you started from ""U"", the database now holds ""F"", " + ...
                "you typed ""M""");
            tc.verifySubstring(msg, "Not written either: Strain = ""mine"".");
            tc.verifySubstring(msg, "Reload form");
            tc.verifySubstring(msg, "Keep editing");
            tc.verifyFalse(contains(msg, ["Nothing was saved", "autumn", "lab.subject"]));

            msg = CarasLabDBApp.staleText("the approved numbers of R-1", ...
                "lab.protocol_species_limit was not changed: there is no approved number.", ...
                changes);
            tc.verifySubstring(msg, "there is no approved number.", ...
                "the database's words when it names no column");

            at = struct("Label", "Started at", "Old", "2026-11-01 01:30:00", ...
                "New", "2026-11-01 03:00:00", "Col", "started_at");
            msg = CarasLabDBApp.staleText("session s", "x: started_at holds ""2026-11-01 " + ...
                "01:30:00-05"" (as the database holds it now).", at);
            tc.verifySubstring(msg, "autumn");
        end

        function theSameTextFromACellAndAStringColumnIsNoConflict(tc)
            loaded = table({'M'}, 'VariableNames', {'sex'});
            tc.verifyEmpty(CarasLabDBApp.rowConflicts(loaded, table("M", 'VariableNames', {'sex'}), "sex"));
        end

        function aRowThatIsGoneIsSaid(tc)
            loaded = tc.sampleRow();
            [c, gone] = CarasLabDBApp.rowConflicts(loaded, loaded([], :), "notes");
            tc.verifyTrue(gone);
            tc.verifyEmpty(c);
        end

        function aColumnThatCannotBeCheckedIsRefused(tc)
            loaded = tc.sampleRow();
            tc.verifyError(@() CarasLabDBApp.rowConflicts(loaded, loaded, "nothing"), ...
                "CarasLabDBApp:unknownColumn");
        end

        function theMessageNamesTheFieldAndBothValues(tc)
            conflicts = struct("Col", "notes", "Was", "old text", "Now", "B's text");
            msg = CarasLabDBApp.conflictText("subject SUBJ-ID-0421", conflicts, ...
                struct("Label", "Notes", "Col", "notes"));
            tc.verifySubstring(msg, "subject SUBJ-ID-0421");
            tc.verifySubstring(msg, "Nothing was written");
            tc.verifySubstring(msg, "Notes:  you started from ""old text"", it is now ""B's text""");
        end
    end

    methods (Static, Access = private)
        function T = typedSheet()
            %TYPEDSHEET A grid of five animals; the last row is blank.
            none = strings(5, 1);
            T = table("SUBJ-ID-042" + (1:5)', repmat("2026-12-22 09:30:00", 5, 1), ...
                repmat("weight", 5, 1), ["71.9"; "86.2"; ""; "70"; ""], none, ...
                [""; "ok"; ""; ""; ""], none, ...
                'VariableNames', {'subject_id', 'at_text', 'measure', 'weight_text', ...
                'water_text', 'health_status', 'notes'});
        end

        function T = storedSheet()
            %STOREDSHEET What an earlier save of that grid stored: rows 1 to 3.
            none = string(missing);
            T = table((1:3)', repmat("2026-12-22 09:30:00", 3, 1), true(3, 1), ...
                repmat("weight", 3, 1), ["71.9"; "68.2"; none], [none; none; "5"], ...
                [none; "ok"; none], [none; none; "shy"], strings(3, 1), ...
                'VariableNames', {'row', 'at_text', 'same_time', 'measure', 'weight_text', ...
                'water_text', 'health_status', 'notes', 'state'});
        end

        function row = sampleRow()
            row = table("A's note", string(missing), 2, NaN, ...
                datetime(2026, 12, 22, 9, 0, 0, "TimeZone", "America/New_York"), ...
                NaT, "", ...
                'VariableNames', {'notes', 'strain', 'size', 'n', 'at', 'day', 'empty'});
        end
    end
end

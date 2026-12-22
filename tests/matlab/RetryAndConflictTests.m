classdef RetryAndConflictTests < matlab.unittest.TestCase
%RETRYANDCONFLICTTESTS What the editors decide after a failed save and before an edit.
%
%   The database-free rules of two things, without a database or a window:
%   what is said and allowed when writing an event or a husbandry batch
%   raised an error (CarasLabDBApp.saveOutcome, batchOutcome,
%   sameDayWeightLines), and whether someone else changed a record while its
%   form was open (CarasLabDBApp.rowConflicts, conflictText).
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
        function aBatchNotThereMayBeSavedAgain(tc)
            o = CarasLabDBApp.batchOutcome("no such subject", ["SUBJ-ID-0421"; "SUBJ-ID-0422"], strings(0, 1));
            tc.verifyEqual(o.Kind, "notSaved");
            tc.verifyEqual(o.Message, "Nothing was saved: no such subject");
            tc.verifyEmpty(o.Options);
        end

        function aBatchThatCannotBeLookedUpIsUnknown(tc)
            o = CarasLabDBApp.batchOutcome("connection lost", "SUBJ-ID-0421", []);
            tc.verifyEqual(o.Kind, "unknown");
            tc.verifyEmpty(o.Options);
            tc.verifyFalse(contains(o.Message, "Nothing was saved"));
        end

        function readingsAlreadyThereAreNamedAndTheRestMayBeWritten(tc)
            o = CarasLabDBApp.batchOutcome("", ["SUBJ-ID-0421"; "SUBJ-ID-0422"], ...
                ["SUBJ-ID-0422"; "SUBJ-ID-0422"]);
            tc.verifyEqual(o.Kind, "recorded");
            tc.verifyEqual(o.Present, "SUBJ-ID-0422");
            tc.verifyEqual(o.Rest, "SUBJ-ID-0421");
            tc.verifyEqual(o.Options, {'Write the rest', 'Write all again', 'Go back'});
            tc.verifySubstring(o.Message, "SUBJ-ID-0422");
        end

        function whenAllAreThereThereIsNoRestToWrite(tc)
            o = CarasLabDBApp.batchOutcome("connection lost", "SUBJ-ID-0421", "SUBJ-ID-0421");
            tc.verifyEqual(o.Kind, "recorded");
            tc.verifyEmpty(o.Rest);
            tc.verifyEqual(o.Options, {'Close', 'Write again', 'Go back'});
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
        function row = sampleRow()
            row = table("A's note", string(missing), 2, NaN, ...
                datetime(2026, 12, 22, 9, 0, 0, "TimeZone", "America/New_York"), ...
                NaT, "", ...
                'VariableNames', {'notes', 'strain', 'size', 'n', 'at', 'day', 'empty'});
        end
    end
end

classdef FileRecoveryTests < matlab.unittest.TestCase
%FILERECOVERYTESTS The judgments behind finding a missing file, without a database or a display.
%
%   CarasLabDBApp.fileAccess -- whether a recorded file can be reached on
%   this computer, and if not, why -- CarasLabDBApp.recoveryVerdict -- what
%   a search found, in plain language -- CarasLabDBApp.checkHistory -- what
%   the file's recorded checks say -- and CarasLabDBApp.entryBytes, the
%   sizes of a folder listing. They are what the file-location window and
%   the find-missing-files dialog show; the dialogs themselves are tested
%   in TagGuiTests (find files, locate file).
%
%   The rules under test: a file is reported missing only when its storage
%   location is reachable and its folder can be listed; a match is only
%   ever a checksum match; an incomplete search is never "No match"; the
%   time a result was first found is never given as the latest check; a
%   listed file's size is its own.
%
%   results = runtests("tests/matlab/FileRecoveryTests.m")
%
%   See also CARASLABDBAPP.FILEACCESS, CARASLABDBAPP.RECOVERYVERDICT,
%   CARASLABDBAPP.CHECKHISTORY, CARASLABDBAPP.ENTRYBYTES, TAGGUITESTS.

    properties
        Mount string = ""       % a storage root made for the test
    end

    methods (TestMethodSetup)
        function makeMount(tc)
            tc.Mount = string(tempname);
            mkdir(tc.Mount);
            tc.addTeardown(@() rmdir(tc.Mount, "s"));
            FileRecoveryTests.write(tc.Mount, "keep.txt", uint8('k'));   % not empty: mounted
        end
    end

    methods (Test)
        % ---- fileAccess: what is not "missing" ------------------------------
        function aRootNotMappedIsNotMissing(tc)
            a = CarasLabDBApp.fileAccess("", "G-1/s1/raw.dat");
            tc.verifyEqual(a.State, "not_mapped");
            tc.verifyFalse(a.Missing);
            tc.verifyFalse(a.CanSearch);
        end

        function aShareThatIsNotThereIsNotMissing(tc)
            a = CarasLabDBApp.fileAccess(string(tempname), "G-1/s1/raw.dat", RootName="nas-main");
            tc.verifyEqual(a.State, "unavailable");
            tc.verifyEqual(a.Title, "The storage location cannot be reached from this computer.");
            tc.verifySubstring(a.Message, "has NOT been reported missing");
            tc.verifyFalse(a.Missing);
            tc.verifyFalse(a.CanSearch, "nothing to search while the NAS is not there");
        end

        function anEmptyShareIsNotMissing(tc)
            empty = string(tempname);
            mkdir(empty);
            tc.addTeardown(@() rmdir(empty, "s"));
            a = CarasLabDBApp.fileAccess(empty, "G-1/s1/raw.dat");
            tc.verifyEqual(a.State, "root_empty", "an unmounted share looks like an empty folder");
            tc.verifyFalse(a.Missing);
            tc.verifyFalse(a.CanSearch);
        end

        function aFolderOfAnotherRootIsRefused(tc)
            FileRecoveryTests.write(tc.Mount, ".caraslabdb-root.json", ...
                uint8('{"name": "nas-other", "root_id": 9}'));
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/raw.dat", RootName="nas-main");
            tc.verifyEqual(a.State, "wrong_root");
            tc.verifySubstring(a.Message, "is storage location nas-other, not nas-main");
            tc.verifyFalse(a.Missing);
            b = CarasLabDBApp.fileAccess(tc.Mount, "", RootName="nas-other");
            tc.verifyEqual(b.State, "root_ok", "its own marker is accepted");
        end

        function aFolderThatCannotBeListedIsNotMissing(tc)
            tc.assumeFalse(ispc, "chmod permissions are a Unix test");
            FileRecoveryTests.write(tc.Mount, "G-1/s1/raw.dat", uint8('r'));
            locked = fullfile(tc.Mount, "G-1", "s1");
            system("chmod 000 '" + locked + "'");
            tc.addTeardown(@() system("chmod 755 '" + locked + "'"));
            tc.assumeTrue(isempty(dir(locked)), "this account lists folders without permission (root?)");
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/s1/raw.dat");
            tc.verifyEqual(a.State, "folder_unreadable");
            tc.verifySubstring(a.Message, "has NOT been reported missing");
            tc.verifyFalse(a.Missing);
            tc.verifyFalse(a.CanSearch);
        end

        function aFileThatCannotBeReadIsAccessDenied(tc)
            tc.assumeFalse(ispc, "chmod permissions are a Unix test");
            FileRecoveryTests.write(tc.Mount, "G-1/raw.dat", uint8('r'));
            file = fullfile(tc.Mount, "G-1", "raw.dat");
            system("chmod 000 '" + file + "'");
            tc.addTeardown(@() system("chmod 644 '" + file + "'"));
            fid = fopen(file, "r");
            if fid >= 0
                fclose(fid);
            end
            tc.assumeTrue(fid < 0, "this account reads files without permission (root?)");
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/raw.dat");
            tc.verifyEqual(a.State, "access_denied");
            tc.verifyEqual(a.Title, "The file is there, but this computer may not read it.");
            tc.verifyFalse(a.Missing);
            tc.verifyFalse(a.CanSearch);
        end

        % ---- fileAccess: present, changed, missing --------------------------
        function aFileInItsPlaceIsPresent(tc)
            FileRecoveryTests.write(tc.Mount, "G-1/s1/raw.dat", uint8('abc'));
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/s1/raw.dat", ExpectedBytes=3, ...
                RootName="nas-main");
            tc.verifyEqual(a.State, "present");
            tc.verifyEqual(a.LocalPath, string(fullfile(tc.Mount, "G-1", "s1", "raw.dat")));
            tc.verifyFalse(a.Missing);
            tc.verifyFalse(a.CanSearch);
            b = CarasLabDBApp.fileAccess(tc.Mount, "G-1\s1\raw.dat");
            tc.verifyEqual(b.State, "present", "a backslash is read as '/', as the database does");
        end

        function aFileOfAnotherSizeIsNotTheRecording(tc)
            FileRecoveryTests.write(tc.Mount, "G-1/raw.dat", uint8('abcd'));
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/raw.dat", ExpectedBytes=3);
            tc.verifyEqual(a.State, "changed");
            tc.verifySubstring(a.Message, "changed or replaced");
            tc.verifyFalse(a.Missing, "something is there; it is not reported missing");
            tc.verifyTrue(a.CanSearch, "the original may be elsewhere");
        end

        function aMovedFileIsMissingAndTheSearchStartsInItsFolder(tc)
            FileRecoveryTests.write(tc.Mount, "G-1/s1/renamed.dat", uint8('abc'));
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/s1/raw.dat", ExpectedBytes=3);
            tc.verifyEqual(a.State, "missing");
            tc.verifyEqual(a.Title, "Recording not found at its expected location.");
            tc.verifyTrue(a.Missing);
            tc.verifyTrue(a.CanSearch);
            tc.verifyEqual(a.Folder, string(fullfile(tc.Mount, "G-1", "s1")), ...
                "a renamed file is in the folder it was in");
        end

        function aMovedFolderStartsTheSearchHigher(tc)
            FileRecoveryTests.write(tc.Mount, "G-1/other/x.dat", uint8('x'));
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/s1/deep/raw.dat");
            tc.verifyEqual(a.State, "missing");
            tc.verifyEqual(a.Folder, string(fullfile(tc.Mount, "G-1")), ...
                "the deepest folder of the path that is still there");
        end

        function aFolderAtThePathIsNotTheFile(tc)
            FileRecoveryTests.write(tc.Mount, "G-1/raw.dat/inside.txt", uint8('x'));
            a = CarasLabDBApp.fileAccess(tc.Mount, "G-1/raw.dat");
            tc.verifyEqual(a.State, "not_a_file");
            tc.verifyFalse(a.Missing);
        end

        function fileAccessOnlyReads(tc)
            FileRecoveryTests.write(tc.Mount, "G-1/raw.dat", uint8('abc'));
            file = fullfile(tc.Mount, "G-1", "raw.dat");
            before = dir(file);
            CarasLabDBApp.fileAccess(tc.Mount, "G-1/raw.dat", ExpectedBytes=3);
            CarasLabDBApp.fileAccess(tc.Mount, "G-1/gone.dat");
            after = dir(file);
            tc.verifyEqual([after.bytes, after.datenum], [before.bytes, before.datenum]);
            listing = dir(fullfile(tc.Mount, "**", "*"));
            names = string({listing(~[listing.isdir]).name});
            tc.verifyEqual(sort(names), sort(["keep.txt", "raw.dat"]), "nothing was added");
        end

        % ---- recoveryVerdict ------------------------------------------------
        function oneChecksumMatchIsVerified(tc)
            [kind, label, text] = CarasLabDBApp.recoveryVerdict(FileRecoveryTests.found(1, 0, 0, false));
            tc.verifyEqual([kind, label], ["verified", "Verified match"]);
            tc.verifySubstring(text, "checksum");
        end

        function identicalCopiesAreMultipleMatches(tc)
            [kind, label, text] = CarasLabDBApp.recoveryVerdict(FileRecoveryTests.found(2, 0, 1, false));
            tc.verifyEqual([kind, label], ["multiple", "Multiple matches"]);
            tc.verifySubstring(text, "Nothing is chosen for you");
        end

        function aNameOrSizeAloneIsNeverAMatch(tc)
            % Files with the name and the size, but other contents.
            [kind, label] = CarasLabDBApp.recoveryVerdict(FileRecoveryTests.found(0, 0, 3, false));
            tc.verifyEqual([kind, label], ["none", "No match"]);
            % Candidates of the right size that were not read to the end.
            [kind, label, text] = CarasLabDBApp.recoveryVerdict(FileRecoveryTests.found(0, 2, 0, false));
            tc.verifyEqual([kind, label], ["possible", "Possible match"]);
            tc.verifySubstring(text, "cannot be used until it is verified");
        end

        function anIncompleteSearchIsNeverNoMatch(tc)
            c = FileRecoveryTests.found(0, 0, 0, true);
            c.Why = "2 folder(s) could not be opened";
            [kind, label, text] = CarasLabDBApp.recoveryVerdict(c);
            tc.verifyEqual([kind, label], ["incomplete", "Search incomplete"]);
            tc.verifySubstring(text, "2 folder(s) could not be opened");
            c.Unverified = 1;
            tc.verifyEqual(CarasLabDBApp.recoveryVerdict(c), "possible", ...
                "an unread candidate is said as such, not as a finished search");
        end

        function aCompleteSearchWithNothingIsNoMatch(tc)
            [kind, label, text] = CarasLabDBApp.recoveryVerdict(FileRecoveryTests.found(0, 0, 0, false));
            tc.verifyEqual([kind, label], ["none", "No match"]);
            tc.verifySubstring(text, "Searched in nas-main:G-1 completely");
        end

        % ---- checkHistory ---------------------------------------------------
        function theLatestCheckIsWhenTheResultWasLastFound(tc)
            % One 'ok' result: first found on day 0, found again at every
            % check up to day 19. The database keeps it as one row.
            day0 = FileRecoveryTests.onDay(0);
            h = CarasLabDBApp.checkHistory("ok", day0, FileRecoveryTests.onDay(19));
            tc.verifyEqual(h.LatestStatus, "ok");
            tc.verifyEqual(h.LatestAt, FileRecoveryTests.onDay(19), ...
                "the latest check is the last time the result was found, not the first");
            tc.verifyEqual(h.LatestSince, day0, "since when the checks find it");
            tc.verifyEqual(h.LastSeen, FileRecoveryTests.onDay(19), "last found at the latest check");
            tc.verifyTrue(isnat(h.GoneSince), "no check has missed it");
        end

        function lastSeenIsTheLastOkCheckAndGoneSinceTheFirstMiss(tc)
            % Newest result first, as the client returns them.
            status = ["missing"; "error"; "missing"; "ok"; "missing"];
            first = FileRecoveryTests.onDay([10; 8; 6; 1; 0]);
            last = FileRecoveryTests.onDay([15; 8; 7; 5; 0]);
            h = CarasLabDBApp.checkHistory(status, first, last);
            tc.verifyEqual(h.LatestStatus, "missing");
            tc.verifyEqual(h.LatestAt, FileRecoveryTests.onDay(15), "the latest check that missed it");
            tc.verifyEqual(h.LatestSince, FileRecoveryTests.onDay(10));
            tc.verifyEqual(h.LastSeen, FileRecoveryTests.onDay(5), ...
                "the last check that found it (day 5), not the first of that result (day 1)");
            tc.verifyEqual(h.GoneSince, FileRecoveryTests.onDay(6), ...
                "the first check of the oldest 'missing' result after it was last found");
        end

        function aFileNeverFoundHasNoLastSeen(tc)
            h = CarasLabDBApp.checkHistory(["mismatch"; "missing"], ...
                FileRecoveryTests.onDay([4; 2]), FileRecoveryTests.onDay([4; 3]));
            tc.verifyTrue(isnat(h.LastSeen), "no 'ok' result");
            tc.verifyEqual(h.GoneSince, FileRecoveryTests.onDay(2), ...
                "only 'missing' says it was not there: a mismatch found a file");
            tc.verifyEqual(h.LatestAt, FileRecoveryTests.onDay(4));
        end

        function noChecksSayNothing(tc)
            h = CarasLabDBApp.checkHistory(strings(0, 1), NaT(0, 1), NaT(0, 1));
            tc.verifyEqual(h.LatestStatus, "");
            tc.verifyTrue(isnat(h.LatestAt) && isnat(h.LatestSince));
            tc.verifyTrue(isnat(h.LastSeen) && isnat(h.GoneSince));
        end

        % ---- entryBytes -----------------------------------------------------
        function anEntryWithoutASizeKeepsItsPlace(tc)
            % What DIR gives for a link that leads nowhere: bytes is [].
            d = struct("name", {"a.dat", "dangling", "b.dat"}, "bytes", {3, [], 5}, ...
                "isdir", {false, false, false});
            sizes = CarasLabDBApp.entryBytes(d);
            tc.verifyEqual(sizes, [3 NaN 5], "b.dat keeps its own size");
            tc.verifyNumElements([d.bytes], 2, "which is what [d.bytes] loses");
            tc.verifyEqual(CarasLabDBApp.entryBytes(d([])), zeros(1, 0));
        end

        function theSizesOfAListingAreOnePerEntry(tc)
            FileRecoveryTests.write(tc.Mount, "one.dat", uint8('1'));
            FileRecoveryTests.write(tc.Mount, "four.dat", uint8('4444'));
            if ~ispc
                % A link that leads nowhere, where the platform has them.
                link = string(fullfile(tc.Mount, "dangling.dat"));
                system("ln -s '" + string(fullfile(tc.Mount, "nowhere")) + "' '" + link + "'");
                tc.addTeardown(@() system("rm -f '" + link + "'"));
            end
            d = dir(char(tc.Mount));
            sizes = CarasLabDBApp.entryBytes(d);
            tc.assertNumElements(sizes, numel(d), "one size per entry");
            names = string({d.name});
            tc.verifyEqual(sizes(names == "one.dat"), 1);
            tc.verifyEqual(sizes(names == "four.dat"), 4);
            tc.verifyEqual(sizes(names == "keep.txt"), 1);
        end
    end

    methods (Static, Access = private)
        function t = onDay(n)
            %ONDAY Noon (UTC) N days after 2026-11-01, one per element of N.
            t = datetime(2026, 11, 1, 12, 0, 0, "TimeZone", "UTC") + days(n);
        end

        function c = found(verified, unverified, differs, incomplete)
            c = struct("Verified", verified, "Unverified", unverified, "Differs", differs, ...
                "Incomplete", incomplete, "Why", "", "Where", "nas-main:G-1");
        end

        function write(root, rel, bytes)
            %WRITE Write BYTES to the file REL ('/' separators) below folder ROOT.
            file = fullfile(root, strjoin(split(rel, "/"), filesep));
            folder = fileparts(file);
            if ~isfolder(folder)
                mkdir(folder);
            end
            fid = fopen(file, "w");
            assert(fid >= 0, "cannot write " + file);
            fwrite(fid, bytes, "uint8");
            fclose(fid);
        end
    end
end

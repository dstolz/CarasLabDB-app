classdef FileTransferTests < matlab.unittest.TestCase
%FILETRANSFERTESTS Copying and moving files, and the file-name patterns, without a database or a display.
%
%   CarasLabDBApp.transferFile -- one file copied or moved, verified by its
%   checksum, recorded through a function the caller gives, never
%   overwriting -- CarasLabDBApp.namePattern, the simplified file-name
%   patterns of the Copy or move files window, and
%   CarasLabDBApp.destinationRootProblem, its judgment of the storage
%   location files are put in. The window itself, with the records it
%   writes, is tested in TagGuiTests (copy and move files).
%
%   The rules under test: nothing is overwritten; a file whose checksum is
%   not the expected one is not transferred; when the record cannot be
%   written, or the transfer is stopped, the transfer is undone and nothing
%   has changed; a move removes the original only after its copy is
%   verified and recorded; nothing is put under a folder that is another
%   storage location's, is empty or cannot be reached.
%
%   results = runtests("tests/matlab/FileTransferTests.m")
%
%   See also CARASLABDBAPP.TRANSFERFILE, CARASLABDBAPP.NAMEPATTERN,
%   CARASLABDBAPP.DESTINATIONROOTPROBLEM, TAGGUITESTS.

    properties
        Root string = ""        % a folder made for the test
    end

    methods (TestMethodSetup)
        function makeRoot(tc)
            tc.Root = string(tempname);
            mkdir(tc.Root);
            tc.addTeardown(@() rmdir(tc.Root, "s"));
            mkdir(fullfile(tc.Root, "from"));
            mkdir(fullfile(tc.Root, "to"));
        end
    end

    methods (Test)
        % ---- namePattern -------------------------------------------------------
        function aStarIsAnyTextAndTheWholeNameMustMatch(tc)
            tc.verifyEqual(FileTransferTests.matches("*.dat", ...
                ["a.dat", "raw.dat", "a.dat.bak", "a.mat", ".dat", "dat"]), ...
                logical([1 1 0 0 1 0]));
            tc.verifyEqual(FileTransferTests.matches("raw.dat", ["raw.dat", "xraw.dat", "raw.data", "rawxdat"]), ...
                logical([1 0 0 0]), "a dot is a dot, and the pattern is the whole name");
        end

        function questionMarkHashAndBrackets(tc)
            tc.verifyEqual(FileTransferTests.matches("G-04##_s?.dat", ...
                ["G-0421_s1.dat", "G-04a1_s1.dat", "G-0421_s12.dat", "G-0421_s.dat"]), logical([1 0 0 0]));
            tc.verifyEqual(FileTransferTests.matches("run[123].dat", ["run1.dat", "run4.dat", "run.dat"]), ...
                logical([1 0 0]));
            tc.verifyEqual(FileTransferTests.matches("run[!12].dat", ["run1.dat", "run3.dat", "runx.dat"]), ...
                logical([0 1 1]));
            tc.verifyEqual(FileTransferTests.matches("run[^12].dat", ["run2.dat", "run3.dat"]), logical([0 1]));
            tc.verifyEqual(FileTransferTests.matches("[a-c]*", ["apple", "cat", "dog"]), logical([1 1 0]));
        end

        function semicolonsSeparateAlternatives(tc)
            tc.verifyEqual(FileTransferTests.matches(" *.dat ;*.mat; ", ["a.dat", "b.mat", "c.txt"]), ...
                logical([1 1 0]));
        end

        function otherCharactersAreLiteral(tc)
            tc.verifyEqual(FileTransferTests.matches("a+b(1){2}$^|.dat", ["a+b(1){2}$^|.dat", "aab1.dat"]), ...
                logical([1 0]));
        end

        function caseIsTheCallersChoice(tc)
            re = CarasLabDBApp.namePattern("*.DAT");
            tc.verifyEmpty(regexp('a.dat', char(re), 'once'));
            tc.verifyNotEmpty(regexp('a.dat', char(re), 'once', 'ignorecase'));
        end

        function anEmptyPatternMatchesEverything(tc)
            [re, why] = CarasLabDBApp.namePattern("   ");
            tc.verifyEqual(re, "");
            tc.verifyEqual(why, "");
        end

        function aMalformedPatternIsRefused(tc)
            for p = ["run[12.dat", "run].dat", "a[].dat", "[z-a].dat", ";;"]
                [re, why] = CarasLabDBApp.namePattern(p);
                tc.verifyEqual(re, "", p);
                tc.verifyNotEqual(why, "", p);
            end
        end

        function aRegularExpressionIsUsedAsWritten(tc)
            [re, why] = CarasLabDBApp.namePattern("^raw\.dat$", Regex=true);
            tc.verifyEqual(why, "");
            tc.verifyEqual(re, "^raw\.dat$");
            for p = ["raw(", "raw)", "[abc", "ab\"]
                [re, why] = CarasLabDBApp.namePattern(p, Regex=true);
                tc.verifyEqual(re, "", p);
                tc.verifyNotEqual(why, "", p);
            end
        end

        % ---- destinationRootProblem ------------------------------------------
        function aMountedRootTakesFiles(tc)
            % tc.Root holds the folders "from" and "to": it is not empty.
            tc.verifyEqual(CarasLabDBApp.destinationRootProblem(tc.Root, "nas-main"), "", ...
                "a folder with something in it and no marker of another root");
            FileTransferTests.writeTo(tc.path(".caraslabdb-root.json"), ...
                uint8('{"name": "nas-main", "root_id": 3}'));
            tc.verifyEqual(CarasLabDBApp.destinationRootProblem(tc.Root, "nas-main"), "", ...
                "its own marker is accepted");
            tc.verifyEqual(CarasLabDBApp.destinationRootProblem(tc.Root, ""), "", ...
                "no root named: only that it is there and not empty");
        end

        function aFolderOfAnotherRootTakesNoFiles(tc)
            FileTransferTests.writeTo(tc.path(".caraslabdb-root.json"), ...
                uint8('{"name": "nas-other", "root_id": 9}'));
            why = CarasLabDBApp.destinationRootProblem(tc.Root, "nas-main");
            tc.verifySubstring(why, "is storage location nas-other, not nas-main");
            FileTransferTests.writeTo(tc.path(".caraslabdb-root.json"), uint8('not json {'));
            why = CarasLabDBApp.destinationRootProblem(tc.Root, "nas-main");
            tc.verifySubstring(why, "cannot be read", "a marker that cannot be read is not taken for this root's");
        end

        function anEmptyOrAbsentMountPointTakesNoFiles(tc)
            % An unmounted share: its mount point is an empty folder, or is not there.
            why = CarasLabDBApp.destinationRootProblem(tc.path("to"), "nas-main");
            tc.verifySubstring(why, "has nothing in it");
            tc.verifySubstring(why, "storage location nas-main");
            why = CarasLabDBApp.destinationRootProblem(tc.path("not-there"), "nas-main");
            tc.verifySubstring(why, "cannot be reached or listed from this computer");
            why = CarasLabDBApp.destinationRootProblem("", "nas-main");
            tc.verifySubstring(why, "does not know where storage location nas-main is");
            for p = [tc.path("to"), tc.path("not-there"), ""]
                why = CarasLabDBApp.destinationRootProblem(p, "nas-main");
                tc.verifyTrue(endsWith(why, "."), "a sentence a caller can add to: " + why);
            end
            tc.verifyEmpty(FileTransferTests.listing(tc.path("to")), "the judgment writes nothing");
            tc.verifyFalse(isfolder(tc.path("not-there")), "and makes no folder");
        end

        function aCopyIsIdenticalAndTheOriginalStays(tc)
            bytes = FileTransferTests.bytes(5000);
            src = tc.write("from/a.dat", bytes);
            jf = java.io.File(char(src));
            jf.setLastModified(jf.lastModified() - 3600000);
            mtime = jf.lastModified();
            dst = tc.path("to/a.dat");
            calls = zeros(0, 2);
            out = CarasLabDBApp.transferFile(src, dst, ChunkBytes=1024, ...
                ProgressFcn=@(d, c) local_seen(d, c));
            tc.verifyEqual(out.Method, "copy");
            tc.verifyEqual(FileTransferTests.read(dst), bytes);
            tc.verifyEqual(FileTransferTests.read(src), bytes, "the original is unchanged");
            tc.verifyEqual(out.Hash, CarasLabDB.fileChecksum(dst));
            tc.verifyFalse(out.SourceRemoved);
            tc.verifyEqual(double(java.io.File(char(dst)).lastModified()), double(mtime), ...
                "the copy keeps the original's modification time");
            tc.verifyEqual(calls(end, :), [10000 10000], "a copy costs twice its size, and ends at its cost");
            tc.verifyTrue(all(diff(calls(:, 1)) >= 0), "progress never goes back");
            tc.verifyEqual(FileTransferTests.listing(tc.path("to")), "a.dat", "no temporary file is left");

            function local_seen(d, c)
                calls(end+1, :) = [d c];
            end
        end

        function md5IsComputedWhenAsked(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            out = CarasLabDBApp.transferFile(src, tc.path("to/a.dat"), Algo="md5", ...
                Expected="900150983CD24FB0D6963F7D28E17F72");
            tc.verifyEqual(out.Hash, "900150983cd24fb0d6963f7d28e17f72", "upper-case Expected is fine");
        end

        function aFileWithAnotherChecksumIsNotCopied(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            dst = tc.path("to/a.dat");
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, Expected=repmat('0', 1, 64)), ...
                "CarasLabDBApp:checksumMismatch");
            tc.verifyFalse(isfile(dst));
            tc.verifyEmpty(FileTransferTests.listing(tc.path("to")), "nothing is left in the destination");
            tc.verifyEqual(FileTransferTests.read(src), uint8('abc'));
        end

        function nothingIsEverOverwritten(tc)
            src = tc.write("from/a.dat", uint8('new'));
            dst = tc.write("to/a.dat", uint8('old'));
            for mode = ["copy", "move"]
                tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, Mode=mode), ...
                    "CarasLabDBApp:destinationTaken", mode);
                tc.verifyEqual(FileTransferTests.read(dst), uint8('old'), mode);
                tc.verifyEqual(FileTransferTests.read(src), uint8('new'), mode);
            end
            mkdir(fullfile(tc.Root, "to", "b.dat"));
            tc.verifyError(@() CarasLabDBApp.transferFile(src, tc.path("to/b.dat")), ...
                "CarasLabDBApp:destinationTaken", "a folder of that name is not replaced either");
        end

        function aMissingFolderOrSourceIsRefused(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            tc.verifyError(@() CarasLabDBApp.transferFile(src, tc.path("nowhere/a.dat")), ...
                "CarasLabDBApp:folderMissing");
            tc.verifyError(@() CarasLabDBApp.transferFile(tc.path("from/none.dat"), tc.path("to/a.dat")), ...
                "CarasLabDBApp:sourceMissing");
        end

        function aCopyWhoseRecordFailsIsRemoved(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            dst = tc.path("to/a.dat");
            err = [];
            try
                CarasLabDBApp.transferFile(src, dst, ...
                    RecordFcn=@(info) FileTransferTests.refuse("the database said no"));
            catch err
            end
            tc.assertNotEmpty(err, "a failed record is an error");
            tc.verifyEqual(string(err.identifier), "CarasLabDBApp:notRecorded");
            tc.verifySubstring(err.message, "the database said no");
            tc.verifySubstring(err.message, "nothing changed");
            tc.verifyFalse(isfile(dst), "the unrecorded copy is not left behind");
            tc.verifyEqual(FileTransferTests.read(src), uint8('abc'));
        end

        function theRecordIsGivenTheVerifiedCopy(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            dst = tc.path("to/a.dat");
            seen = [];
            out = CarasLabDBApp.transferFile(src, dst, RecordFcn=@(info) local_record(info));
            tc.verifyEqual(out.Recorded, "stored");
            tc.verifyEqual(seen.Hash, CarasLabDB.fileChecksum(dst));
            tc.verifyEqual(seen.Dst, dst);
            tc.verifyEqual(seen.Bytes, 3);
            tc.verifyTrue(isfile(seen.Dst), "the copy is in place when it is recorded");
            tc.verifyNotEmpty(seen.HashedAt.TimeZone, "times are zoned");
            tc.verifyLessThanOrEqual(seen.HashedAt, seen.TransferredAt);

            function r = local_record(info)
                seen = info;
                tc.verifyTrue(isfile(info.Dst));
                r = "stored";
            end
        end

        function aStoppedCopyLeavesNothing(tc)
            src = tc.write("from/a.dat", FileTransferTests.bytes(8000));
            dst = tc.path("to/a.dat");
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, ChunkBytes=1000, ...
                ProgressFcn=@(d, ~) local_stopAt(d, 3000)), "Test:stop");
            tc.verifyEmpty(FileTransferTests.listing(tc.path("to")), "no partial copy is left");
            tc.verifyEqual(FileTransferTests.read(src), FileTransferTests.bytes(8000));
            % ... also while the copy is being checked
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, ChunkBytes=1000, ...
                ProgressFcn=@(d, ~) local_stopAt(d, 9000)), "Test:stop");
            tc.verifyEmpty(FileTransferTests.listing(tc.path("to")));
        end

        % ---- transferFile: moves -----------------------------------------------
        function aMoveWithinAVolumeRenamesAndChecks(tc)
            bytes = FileTransferTests.bytes(3000);
            src = tc.write("from/a.dat", bytes);
            chk = CarasLabDB.fileChecksum(src);
            dst = tc.path("to/a.dat");
            out = CarasLabDBApp.transferFile(src, dst, Mode="move", Expected=chk, ...
                RecordFcn=@(info) "stored");
            tc.verifyEqual(out.Method, "rename");
            tc.verifyFalse(isfile(src));
            tc.verifyEqual(FileTransferTests.read(dst), bytes);
            tc.verifyEqual(out.Hash, chk, "the file is read at its new place");
            tc.verifyTrue(out.SourceRemoved);
        end

        function aMoveWhoseRecordFailsIsPutBack(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            dst = tc.path("to/a.dat");
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, Mode="move", ...
                RecordFcn=@(info) FileTransferTests.refuse("no")), "CarasLabDBApp:notRecorded");
            tc.verifyEqual(FileTransferTests.read(src), uint8('abc'), "the file is back where it was");
            tc.verifyFalse(isfile(dst));
        end

        function aMoveOfAnotherFileIsPutBack(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            dst = tc.path("to/a.dat");
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, Mode="move", ...
                Expected=repmat('0', 1, 64)), "CarasLabDBApp:checksumMismatch");
            tc.verifyEqual(FileTransferTests.read(src), uint8('abc'));
            tc.verifyFalse(isfile(dst));
        end

        function aStoppedMoveIsPutBack(tc)
            src = tc.write("from/a.dat", FileTransferTests.bytes(5000));
            dst = tc.path("to/a.dat");
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, Mode="move", ...
                RecordFcn=@(info) "stored", ProgressFcn=@(d, ~) local_stopAt(d, 1)), "Test:stop");
            tc.verifyTrue(isfile(src));
            tc.verifyFalse(isfile(dst));
        end

        function aMoveByCopyRemovesTheOriginalOnlyAfterTheRecord(tc)
            % As a move to another volume does: copy, check, record, then
            % remove the original.
            bytes = FileTransferTests.bytes(4000);
            src = tc.write("from/a.dat", bytes);
            dst = tc.path("to/a.dat");
            out = CarasLabDBApp.transferFile(src, dst, Mode="move", Method="copy", ...
                RecordFcn=@(info) local_record(info));
            tc.verifyEqual(out.Method, "copy");
            tc.verifyTrue(out.SourceRemoved);
            tc.verifyFalse(isfile(src));
            tc.verifyEqual(FileTransferTests.read(dst), bytes);

            src = tc.write("from/b.dat", bytes);
            dst = tc.path("to/b.dat");
            tc.verifyError(@() CarasLabDBApp.transferFile(src, dst, Mode="move", Method="copy", ...
                RecordFcn=@(info) FileTransferTests.refuse("no")), "CarasLabDBApp:notRecorded");
            tc.verifyEqual(FileTransferTests.read(src), bytes, "the original stays when the record fails");
            tc.verifyFalse(isfile(dst));

            function r = local_record(info)
                tc.verifyTrue(isfile(src), "the original is still there while the move is recorded");
                tc.verifyTrue(isfile(info.Dst));
                r = "stored";
            end
        end

        function aMoveByCopyKeepsAnOriginalChangedMeanwhile(tc)
            src = tc.write("from/a.dat", uint8('abc'));
            dst = tc.path("to/a.dat");
            out = CarasLabDBApp.transferFile(src, dst, Mode="move", Method="copy", ...
                RecordFcn=@(info) local_touch());
            tc.verifyFalse(out.SourceRemoved);
            tc.verifyTrue(isfile(src), "an original that changed after it was copied is not removed");
            tc.verifySubstring(out.Warning, "was changed after it was copied");

            function r = local_touch()
                FileTransferTests.writeTo(src, uint8('abcd'));
                r = "stored";
            end
        end
    end

    methods (Access = private)
        function p = path(tc, rel)
            p = string(fullfile(tc.Root, strjoin(split(rel, "/"), filesep)));
        end

        function p = write(tc, rel, bytes)
            p = tc.path(rel);
            FileTransferTests.writeTo(p, bytes);
        end
    end

    methods (Static, Access = private)
        function r = refuse(why)
            %REFUSE A record function that fails as a database would (it has an output, as RecordFcn's must).
            r = [];
            error("Test:db", "%s", why);
        end

        function tf = matches(pattern, names)
            [re, why] = CarasLabDBApp.namePattern(pattern);
            assert(why == "", "pattern %s: %s", pattern, why);
            tf = ~cellfun(@isempty, regexp(cellstr(names), char(re), 'once'));
        end

        function b = bytes(n)
            b = uint8(mod((1:n) * 7 + 3, 251));
        end

        function writeTo(p, bytes)
            fid = fopen(p, "w");
            assert(fid >= 0, "cannot write " + p);
            fwrite(fid, bytes, "uint8");
            fclose(fid);
        end

        function b = read(p)
            fid = fopen(p, "r");
            assert(fid >= 0, "cannot read " + p);
            b = reshape(fread(fid, Inf, "*uint8"), 1, []);
            fclose(fid);
        end

        function names = listing(folder)
            d = dir(folder);
            names = string({d(~[d.isdir]).name});
        end
    end
end

function local_stopAt(done, at)
    if done >= at
        error("Test:stop", "stopped by the test");
    end
end

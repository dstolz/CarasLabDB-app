function out = transferFile(src, dst, opts)
%TRANSFERFILE Copy or move one file, verify it by its checksum, record it, and never overwrite.
%
%   out = CarasLabDBApp.transferFile(src, dst)                       % a verified copy
%   out = CarasLabDBApp.transferFile(src, dst, Mode="move", ...
%             Expected=chk, Algo="sha256", RecordFcn=@(info) ..., ProgressFcn=@(done, cost) ...)
%
%   The file work of Copy or move files (CARASLABDBAPP/SHOWFILETRANSFERDIALOG),
%   database-free: the database is reached only through RECORDFCN, which the
%   caller supplies. SRC is an existing file; DST the full path the file is
%   to have (its folder must exist, and nothing may be at DST: a file there
%   is never overwritten, CarasLabDBApp:destinationTaken).
%
%   How a file is transferred (out.Method):
%     "copy"    - the bytes are read from SRC in chunks and written to a
%                 hidden temporary file in DST's folder, computing SRC's
%                 checksum on the way; SRC must not change during the read
%                 (size and modification time, CarasLabDBApp:changedWhileRead)
%                 and must be read to its end (CarasLabDBApp:readIncomplete).
%                 The temporary file gets SRC's modification time, is read
%                 again (CarasLabDB.fileChecksum) and must have the same
%                 checksum (CarasLabDBApp:copyMismatch); only then is it
%                 renamed to DST. Used for Mode="copy", and for a move to
%                 another volume.
%     "rename"  - a move within one volume (file store): SRC is renamed to
%                 DST, which changes no byte. With Expected= or RecordFcn=,
%                 DST is then read once to compute its checksum.
%   With Expected= (the checksum CarasLabDB records), a file whose
%   checksum is another is not transferred: CarasLabDBApp:checksumMismatch,
%   and nothing has changed.
%
%   Recording: RECORDFCN(info) is called once the bytes are at DST and
%   verified, with info.Src, Dst, Method, Hash (the checksum of the bytes at
%   DST, lower-case hex), HashedAt (when that read began, zoned local),
%   TransferredAt (when the file was complete at DST, zoned local) and
%   Bytes. Its return value is out.Recorded. When it throws, the transfer is
%   undone (a rename is renamed back; a copy is removed, if it is still as
%   it was written) and CarasLabDBApp:notRecorded is raised with its
%   message: nothing has changed. If the undo itself fails,
%   CarasLabDBApp:transferStranded says where the file is.
%
%   A move by copy removes SRC only after the copy is verified and RECORDFCN
%   has returned, and only if SRC is still as it was read; otherwise SRC is
%   left where it is and out.Warning says so (out.SourceRemoved false).
%
%   The only files this function ever removes are its own: the temporary
%   file of a copy that did not finish, a copy it made whose recording
%   failed, and the original of a move once its verified copy is recorded.
%
%   ProgressFcn(done, cost) is called after each chunk read or written, with
%   the bytes processed so far for this file and its total (a copy costs
%   twice the size: the copy and the check of it; a rename with a check, the
%   size; a rename without one, 0). An error it throws stops the transfer:
%   the transfer is undone as above and the error reaches the caller
%   unchanged. That is how a caller stops.
%
%   Name=Value:
%       Mode        - "copy" (default) or "move"
%       Algo        - "sha256" (default) or "md5": the checksum computed
%       Expected    - the checksum the file must have ("" for none)
%       RecordFcn   - function called as described above ([] for none)
%       ProgressFcn - function called as described above ([] for none)
%       Method      - "auto" (default: rename within a volume, else copy)
%                     or "copy" (always copy, also for a move)
%       ChunkBytes  - bytes read at a time (default 8 MiB)
%
%   OUT has Method, Hash ("" when nothing was read), HashedAt,
%   TransferredAt, Bytes, Recorded, SourceRemoved and Warning ("" or a
%   sentence for a person).
%
%   See also CARASLABDBAPP/SHOWFILETRANSFERDIALOG, CARASLABDB.FILECHECKSUM.

    arguments
        src (1,1) string
        dst (1,1) string
        opts.Mode (1,1) string {mustBeMember(opts.Mode, ["copy", "move"])} = "copy"
        opts.Algo (1,1) string {mustBeMember(opts.Algo, ["sha256", "md5"])} = "sha256"
        opts.Expected (1,1) string = ""
        opts.RecordFcn = []
        opts.ProgressFcn = []
        opts.Method (1,1) string {mustBeMember(opts.Method, ["auto", "copy"])} = "auto"
        opts.ChunkBytes (1,1) double {mustBeInteger, mustBePositive} = 8 * 2^20
    end

    if ~usejava('jvm')
        error("CarasLabDBApp:noJava", "Copying and moving files needs the Java virtual machine.");
    end
    expected = lower(strtrim(opts.Expected));
    if ismissing(expected)
        expected = "";
    end
    record = opts.RecordFcn;
    hasRecord = isa(record, "function_handle");

    if ~isfile(src)
        error("CarasLabDBApp:sourceMissing", "There is no file at %s.", src);
    end
    [dstFolder, dstName, dstExt] = fileparts(dst);
    if strlength(dstFolder) == 0 || ~isfolder(dstFolder)
        error("CarasLabDBApp:folderMissing", "The folder %s does not exist.", dstFolder);
    end
    if local_exists(dst)
        error("CarasLabDBApp:destinationTaken", ...
            "Something is already at %s: it is never overwritten.", dst);
    end
    if local_samePath(src, dst)
        error("CarasLabDBApp:destinationTaken", "%s is the file itself.", dst);
    end

    stamp0 = local_stamp(src);
    out = struct("Method", "", "Hash", "", "HashedAt", NaT("TimeZone", "local"), ...
        "TransferredAt", NaT("TimeZone", "local"), "Bytes", stamp0.Bytes, ...
        "Recorded", [], "SourceRemoved", false, "Warning", "");

    method = "copy";
    if opts.Mode == "move" && opts.Method == "auto" && local_sameStore(src, dstFolder)
        method = "rename";
    end
    out.Method = method;

    if method == "rename"
        check = strlength(expected) > 0 || hasRecord;
        cost = 0;
        if check
            cost = stamp0.Bytes;
        end
        local_progress(opts.ProgressFcn, 0, cost);
        local_move(src, dst);
        out.TransferredAt = datetime("now", "TimeZone", "local");
        if check
            try
                out.HashedAt = datetime("now", "TimeZone", "local");
                out.Hash = CarasLabDB.fileChecksum(dst, Algo=opts.Algo, ...
                    ProgressFcn=@(b) local_progress(opts.ProgressFcn, b, cost));
                after = local_stamp(dst);
                if after.Bytes ~= stamp0.Bytes || after.Modified ~= stamp0.Modified
                    error("CarasLabDBApp:changedWhileRead", ...
                        "%s changed while it was being moved.", src);
                end
                if strlength(expected) > 0 && out.Hash ~= expected
                    error("CarasLabDBApp:checksumMismatch", ...
                        "The contents of %s are not the ones recorded (checksum %s, recorded %s).", ...
                        src, out.Hash, expected);
                end
            catch checkErr
                local_renameBack(dst, src, checkErr);
                rethrow(checkErr);
            end
        end
    else
        cost = 2 * stamp0.Bytes;
        local_progress(opts.ProgressFcn, 0, cost);
        tmp = local_tempName(dstFolder, dstName + dstExt);
        try
            srcHash = local_copyBytes(src, tmp, stamp0, opts.Algo, opts.ChunkBytes, ...
                @(b) local_progress(opts.ProgressFcn, b, cost));
            if strlength(expected) > 0 && srcHash ~= expected
                error("CarasLabDBApp:checksumMismatch", ...
                    "The contents of %s are not the ones recorded (checksum %s, recorded %s).", ...
                    src, srcHash, expected);
            end
            tmpFile = java.io.File(char(tmp));
            if ~tmpFile.setLastModified(stamp0.Modified)
                out.Warning = "The copy could not be given the original's modification time.";
            end
            out.HashedAt = datetime("now", "TimeZone", "local");
            tmpBefore = local_stamp(tmp);
            out.Hash = CarasLabDB.fileChecksum(tmp, Algo=opts.Algo, ...
                ProgressFcn=@(b) local_progress(opts.ProgressFcn, stamp0.Bytes + b, cost));
            copyStamp = local_stamp(tmp);
            if out.Hash ~= srcHash || copyStamp.Bytes ~= stamp0.Bytes ...
                    || copyStamp.Modified ~= tmpBefore.Modified
                error("CarasLabDBApp:copyMismatch", ...
                    "The copy of %s did not read back as the original (checksum %s, original %s).", ...
                    src, out.Hash, srcHash);
            end
            local_progress(opts.ProgressFcn, cost, cost);
            local_move(tmp, dst);
        catch copyErr
            local_removeQuietly(tmp);
            rethrow(copyErr);
        end
        out.TransferredAt = datetime("now", "TimeZone", "local");
    end

    % ---- record, or undo -----------------------------------------------------
    if hasRecord
        info = struct("Src", src, "Dst", dst, "Method", method, "Hash", out.Hash, ...
            "HashedAt", out.HashedAt, "TransferredAt", out.TransferredAt, "Bytes", stamp0.Bytes);
        try
            out.Recorded = record(info);
        catch recErr
            if method == "rename"
                local_renameBack(dst, src, recErr);
            else
                written = local_stamp(dst);
                if written.Bytes == copyStamp.Bytes && written.Modified == copyStamp.Modified ...
                        && local_removeQuietly(dst)
                    % the copy is gone again
                else
                    error("CarasLabDBApp:transferStranded", ...
                        "%s The copy at %s could not be removed again: it is not recorded. " + ...
                        "The original is unchanged at %s.", ...
                        local_reason(recErr), dst, src);
                end
            end
            ME = MException("CarasLabDBApp:notRecorded", "%s", ...
                "Not recorded: " + local_reason(recErr) + " The file transfer was undone; nothing changed.");
            ME = addCause(ME, recErr);
            throw(ME);
        end
    end

    % ---- a move by copy: the original goes, once its copy is safe --------------
    if opts.Mode == "move" && method == "copy"
        now0 = local_stamp(src);
        if now0.Bytes ~= stamp0.Bytes || now0.Modified ~= stamp0.Modified
            out.Warning = local_join(out.Warning, "The original was changed after it was copied, " + ...
                "so it was left at " + src + ".");
        else
            try
                java.nio.file.Files.delete(java.nio.file.Paths.get(char(src), javaArray("java.lang.String", 0)));
                out.SourceRemoved = true;
            catch delErr
                out.Warning = local_join(out.Warning, "The original could not be removed (" + ...
                    local_reason(delErr) + "): it is still at " + src + " as well.");
            end
        end
    elseif opts.Mode == "move"
        out.SourceRemoved = true;
    end
end

% =============================================================================
function h = local_copyBytes(src, tmp, stamp0, algo, chunk, tick)
    %LOCAL_COPYBYTES Copy SRC to the new file TMP in chunks; the checksum of what was read.
    if algo == "sha256"
        md = java.security.MessageDigest.getInstance('SHA-256');
    else
        md = java.security.MessageDigest.getInstance('MD5');
    end
    fin = fopen(char(src), 'r');
    if fin < 0
        error("CarasLabDBApp:sourceUnreadable", "%s could not be opened for reading.", src);
    end
    closeIn = onCleanup(@() fclose(fin)); %#ok<NASGU>
    fout = fopen(char(tmp), 'w');
    if fout < 0
        error("CarasLabDBApp:destinationUnwritable", ...
            "A file could not be created in %s (no permission, or the disk is read-only).", ...
            fileparts(tmp));
    end
    closeOut = onCleanup(@() local_fcloseQuietly(fout));
    done = 0;
    while true
        bytes = fread(fin, chunk, '*uint8');
        if isempty(bytes)
            break
        end
        md.update(typecast(bytes, 'int8'));
        n = fwrite(fout, bytes, 'uint8');
        if n ~= numel(bytes)
            error("CarasLabDBApp:writeFailed", ...
                "Writing to %s stopped after %d bytes (is the disk full?).", tmp, done + n);
        end
        done = done + numel(bytes);
        tick(done);
    end
    status = fclose(fout);
    clear closeOut          % (its own fclose of the closed file fails quietly)
    if status ~= 0
        error("CarasLabDBApp:writeFailed", "The copy %s could not be completed.", tmp);
    end
    if done ~= stamp0.Bytes
        error("CarasLabDBApp:readIncomplete", ...
            "%s was read to %d of its %d bytes (did the share drop?).", src, done, stamp0.Bytes);
    end
    after = local_stamp(src);
    if after.Bytes ~= stamp0.Bytes || after.Modified ~= stamp0.Modified
        error("CarasLabDBApp:changedWhileRead", "%s changed while it was being copied.", src);
    end
    d = typecast(md.digest(), 'uint8');
    h = lower(string(reshape(dec2hex(d, 2).', 1, [])));
end

function local_fcloseQuietly(fid)
    try
        fclose(fid);
    catch
    end
end

function s = local_stamp(file)
    %LOCAL_STAMP A file's size and modification time (ms since 1970), as Java reports them.
    jf = java.io.File(char(file));
    s = struct("Bytes", double(jf.length()), "Modified", double(jf.lastModified()));
    if ~jf.isFile()
        s = struct("Bytes", NaN, "Modified", NaN);
    end
end

function tf = local_exists(p)
    %LOCAL_EXISTS Whether anything (a file, a folder, a link) is at P.
    path = java.nio.file.Paths.get(char(p), javaArray("java.lang.String", 0));
    opt = javaArray("java.nio.file.LinkOption", 1);
    opt(1) = java.nio.file.LinkOption.NOFOLLOW_LINKS;
    tf = java.nio.file.Files.exists(path, opt) || isfile(p) || isfolder(p);
end

function tf = local_samePath(a, b)
    %LOCAL_SAMEPATH Whether A and B name the same file (on Windows, ignoring case).
    if ispc
        tf = strcmpi(a, b);
    else
        tf = a == b;
    end
end

function tf = local_sameStore(src, folder)
    %LOCAL_SAMESTORE Whether SRC and FOLDER are on one file store (volume), so a rename moves.
    tf = false;
    try
        none = javaArray("java.lang.String", 0);
        a = java.nio.file.Files.getFileStore(java.nio.file.Paths.get(char(src), none));
        b = java.nio.file.Files.getFileStore(java.nio.file.Paths.get(char(folder), none));
        tf = a.equals(b);
    catch
        tf = false;     % not known: copy, which is verified
    end
end

function local_move(from, to)
    %LOCAL_MOVE Rename FROM to TO without replacing anything at TO.
    none = javaArray("java.lang.String", 0);
    try
        java.nio.file.Files.move(java.nio.file.Paths.get(char(from), none), ...
            java.nio.file.Paths.get(char(to), none), javaArray("java.nio.file.CopyOption", 0));
    catch moveErr
        if contains(moveErr.message, "FileAlreadyExistsException")
            error("CarasLabDBApp:destinationTaken", ...
                "Something is already at %s: it is never overwritten.", to);
        end
        error("CarasLabDBApp:moveFailed", "%s could not be moved to %s: %s", ...
            from, to, local_reason(moveErr));
    end
end

function local_renameBack(dst, src, cause)
    %LOCAL_RENAMEBACK Undo a rename; CarasLabDBApp:transferStranded when that fails.
    try
        local_move(dst, src);
    catch
        error("CarasLabDBApp:transferStranded", ...
            "%s The file could not be put back: it is at %s, not at %s.", ...
            local_reason(cause), dst, src);
    end
end

function tmp = local_tempName(folder, name)
    %LOCAL_TEMPNAME A hidden name in FOLDER that nothing has.
    for k = 1:20
        tag = lower(string(dec2hex(randi([0, 2^31 - 1]), 8)));
        tmp = string(fullfile(folder, "." + name + ".caraslabdb-partial-" + tag));
        if ~local_exists(tmp)
            return
        end
    end
    error("CarasLabDBApp:destinationUnwritable", "No temporary name is free in %s.", folder);
end

function ok = local_removeQuietly(file)
    %LOCAL_REMOVEQUIETLY Remove one of this function's own files; true when it is gone.
    ok = true;
    if ~local_exists(file)
        return
    end
    try
        java.nio.file.Files.delete(java.nio.file.Paths.get(char(file), javaArray("java.lang.String", 0)));
    catch
        ok = false;
    end
end

function local_progress(fcn, done, cost)
    if isa(fcn, "function_handle")
        fcn(done, cost);
    end
end

function s = local_reason(err)
    %LOCAL_REASON An error's message, ending with a period.
    lines = strtrim(splitlines(string(err.message)));
    lines = lines(strlength(lines) > 0);
    % A Java exception's message starts "Java exception occurred:", then the
    % exception and a stack: keep the line that says what happened.
    if numel(lines) > 1 && startsWith(lines(1), "Java exception occurred")
        lines(1) = [];
    end
    if isempty(lines)
        s = string(err.identifier);
    else
        s = lines(1);
    end
    if ~endsWith(s, [".", "!", "?"])
        s = s + ".";
    end
end

function s = local_join(a, b)
    if strlength(a) == 0
        s = b;
    else
        s = a + " " + b;
    end
end

function h = checkHistory(status, firstAt, lastAt)
%CHECKHISTORY What a file's recorded checks say: the latest, when it was last found, since when it is gone.
%
%   h = CarasLabDBApp.checkHistory(status, firstAt, lastAt)
%
%   The checks of one file as CarasLabDB.getArtifactVerifications returns
%   them (lab.artifact_verification_history), newest first: one element per
%   RESULT, not per check. A check that finds again the result the file
%   already has is counted with that result, so a result has two times:
%       STATUS   its status ("ok", "missing", "mismatch", ...)
%       FIRSTAT  verified_at: when the result was first found
%       LASTAT   last_verified_at: the latest check that found it again
%                (FIRSTAT for a result found once; a NaT is read as FIRSTAT)
%
%   H has the fields
%       LatestStatus  the status of the latest result ("" with no check)
%       LatestAt      when the file was last checked: that result's LASTAT
%       LatestSince   since when the checks find that result: its FIRSTAT
%       LastSeen      when a check last found the file: LASTAT of the newest
%                     'ok' result. Never its FIRSTAT, which is only when the
%                     checks began to find it
%       GoneSince     when the checks stopped finding it: FIRSTAT of the
%                     oldest 'missing' result newer than that 'ok' one
%   and NaT (local) for what the checks do not say. Only 'missing' says the
%   file was not there: a 'mismatch' found a file, an error could not look.
%   Database-free; the windows read the checks and show what this says, so
%   that a time a result was first found is never called the latest check.
%
%   See also CARASLABDBAPP/SHOWFILEACCESSDIALOG, CARASLABDBAPP/SHOWFINDFILEDIALOG.

    arguments
        status string
        firstAt datetime
        lastAt datetime
    end

    none = NaT("TimeZone", "local");
    h = struct("LatestStatus", "", "LatestAt", none, "LatestSince", none, ...
        "LastSeen", none, "GoneSince", none);
    n = numel(status);
    if numel(firstAt) ~= n || numel(lastAt) ~= n
        error("CarasLabDBApp:invalidValue", ...
            "checkHistory needs one status, first time and last time per result.");
    end
    if n == 0
        return
    end
    status = reshape(status, [], 1);
    firstAt = reshape(firstAt, [], 1);
    lastAt = reshape(lastAt, [], 1);
    gap = isnat(lastAt);
    if any(gap)
        lastAt(gap) = firstAt(gap);
    end

    h.LatestStatus = status(1);
    h.LatestAt = lastAt(1);
    h.LatestSince = firstAt(1);
    k = 1;
    while k <= n && status(k) ~= "ok"
        k = k + 1;
    end
    for m = k - 1:-1:1
        if status(m) == "missing"
            h.GoneSince = firstAt(m);
            break
        end
    end
    if k <= n
        h.LastSeen = lastAt(k);
    end
end

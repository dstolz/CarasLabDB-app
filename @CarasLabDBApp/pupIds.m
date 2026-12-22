function [ids, problem] = pupIds(highest, n)
%PUPIDS The N subject ids that follow HIGHEST: SUBJ-ID- and four digits.
%
%   [ids, problem] = CarasLabDBApp.pupIds(highest, n) returns the next N ids
%   as a string column. HIGHEST is the highest number in use (0 when there
%   is none yet), so pupIds(501, 2) is ["SUBJ-ID-0502"; "SUBJ-ID-0503"].
%   Numbers left out below HIGHEST are never filled in.
%
%   Four digits end at 9999: when N ids do not fit, IDS is empty and PROBLEM
%   says so. No id is made longer, and none is used again.
%
%   See also CARASLABDBAPP/PPUPSSECTION.

    arguments
        highest (1,1) double {mustBeInteger, mustBeNonnegative}
        n (1,1) double {mustBeInteger, mustBeNonnegative}
    end

    problem = "";
    ids = strings(0, 1);
    if highest + n > 9999
        problem = "Only " + max(0, 9999 - highest) + " subject id(s) of the form SUBJ-ID-0123 " + ...
            "are left after the highest in use.";
        return
    end
    ids = strings(n, 1);
    for k = 1:n
        ids(k) = string(sprintf('SUBJ-ID-%04d', highest + k));
    end
end

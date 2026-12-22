function readFcn = pPupsSection(obj, parent)
%PPUPSSECTION The part of the litter form that registers pups; returns its reader.
%
%   readFcn = pPupsSection(obj, parent) builds the section in PARENT (a
%   container of pFormDialog, its ExtraFcn): how many pups to register,
%   their project and species, and a table with one row per pup, for its sex
%   and birth weight.
%
%   The subject ids are assigned, not typed: SUBJ-ID- and four digits,
%   counting on from the highest such id in the database
%   (CarasLabDBApp.pupIds). They are shown before anything is written and
%   looked up again when the form is saved: if others were registered
%   meanwhile the rows get the ids that are free now, and the user is asked
%   to look at them. An id is never given twice (the database refuses it).
%
%   [pups, problem] = readFcn() gives what was entered. PUPS is [] when no
%   pup is asked for, else a struct:
%       Table       - subject_id, sex ("F", "M", "U") and birth_weight_g
%                     (NaN: not measured), as CarasLabDB.addLitterPups takes it
%       ProjectId   - the pups' project
%       Args        - {"SpeciesCode", code}, or {} for the parents' species
%   PROBLEM is "" or says what to correct; nothing is guessed or dropped.
%
%   What the database decides is only described here, never worked out: the
%   date of birth, dam, sire and default species are the records'
%   (lab.fn_add_litter_pups).
%
%   See also CARASLABDBAPP/SHOWCOLONYEDITOR, CARASLABDBAPP/PFORMDIALOG,
%   CARASLABDBAPP/PUPIDS, CARASLABDB/ADDLITTER, CARASLABDB/ADDLITTERPUPS.

    arguments
        obj (1,1) CarasLabDBApp
        parent
    end

    MAX_PUPS = 50;                          % a typing error, not a litter, above this
    PARENTS = "the parents' species";

    projIds = strings(1, 0);
    projNames = strings(1, 0);
    try
        P = obj.Db.getProjects(IsActive=true);
        projIds = reshape(string(P.project_id), 1, []);
        projNames = reshape(string(P.name), 1, []);
    catch
        % an empty list: the reader then says that a project is needed
    end
    spCodes = strings(1, 0);
    spNames = strings(1, 0);
    try
        S = obj.Db.getSpecies();
        spCodes = reshape(string(S.code), 1, []);
        spNames = reshape(string(S.common_name), 1, []) + " (" + spCodes + ")";
    catch
    end

    g = uigridlayout(parent, [3 6]);
    g.RowHeight = {66, 28, '1x'};
    g.ColumnWidth = {65, 50, 50, '1x', 55, '1x'};
    g.Padding = [4 4 4 4];
    g.RowSpacing = 6;

    info = uilabel(g, "WordWrap", "on", "Text", ...
        "Pups to register now (optional). Each becomes a subject with its birth event: born " + ...
        "on the litter's date, of the pair's dam and sire. The litter's own pup count is not " + ...
        "changed. The subject ids are assigned in sequence. Leave the number empty to register " + ...
        "them later (Edit, Ctrl+D).");
    info.Layout.Column = [1 6];

    uilabel(g, "Text", "How many", "HorizontalAlignment", "right");
    countEd = uieditfield(g, "text", "Tag", "pups:count", "Placeholder", "none", ...
        "Tooltip", "How many pups to register now", "ValueChangedFcn", @(~,~) resize());
    uilabel(g, "Text", "Project", "HorizontalAlignment", "right");
    projectDd = uidropdown(g, "Tag", "pups:project", "Items", cellstr(["", projNames]), ...
        "ItemsData", 0:numel(projNames), "Tooltip", "The project of the pups");
    if isscalar(projIds)
        projectDd.Value = 1;                % only one choice to make
    end
    uilabel(g, "Text", "Species", "HorizontalAlignment", "right");
    speciesDd = uidropdown(g, "Tag", "pups:species", "Items", cellstr([PARENTS, spNames]), ...
        "ItemsData", 0:numel(spNames), ...
        "Tooltip", "Choose it when the parents' species is not recorded");

    tbl = uitable(g, "Tag", "pups:table", "Data", cell(0, 3), "RowName", {}, ...
        "ColumnName", {'Subject id', 'Sex', 'Birth weight (g)'}, ...
        "ColumnFormat", {'char', {'U', 'F', 'M'}, 'char'}, ...
        "ColumnEditable", [false true true], ...
        "Tooltip", "The subject ids are assigned. Sex: F, M or U (undetermined). " + ...
        "An empty weight is not measured.");
    tbl.Layout.Column = [1 6];

    readFcn = @read;

    % ---- nested functions -----------------------------------------------
    function n = wanted()
        %WANTED The number typed: 0 when blank, NaN when it is not one.
        txt = strtrim(string(countEd.Value));
        if strlength(txt) == 0
            n = 0;
        elseif isempty(regexp(char(txt), '^[1-9][0-9]?$', 'once')) || str2double(txt) > MAX_PUPS
            n = NaN;
        else
            n = str2double(txt);
        end
    end

    function resize()
        %RESIZE As many rows as pups, with their ids; the rows already there keep sex and weight.
        n = wanted();
        if isnan(n)
            return                          % the reader says so
        end
        rows = tbl.Data;
        rows = rows(1:min(n, size(rows, 1)), :);
        for k = size(rows, 1) + 1:n
            rows(k, :) = {'', 'U', ''};
        end
        tbl.Data = rows;
        if n > 0
            [ids, problem] = nextIds(n);
            if strlength(problem) == 0      % else the ids stay empty, and the reader says why
                tbl.Data(:, 1) = cellstr(ids);
            end
        end
    end

    function [ids, problem] = nextIds(n)
        %NEXTIDS The next N ids after the highest SUBJ-ID-0123 in the database now.
        try
            T = obj.Db.runQuery("SELECT coalesce(max(right(subject_id, 4)::int), 0) AS highest FROM " + ...
                obj.pQualify("subject") + " WHERE subject_id ~ '^SUBJ-ID-[0-9]{4}$'");
        catch err
            ids = strings(0, 1);
            problem = "The subject ids in use could not be read: " + string(err.message);
            return
        end
        [ids, problem] = CarasLabDBApp.pupIds(double(T.highest(1)), n);
    end

    function [pups, problem] = read()
        pups = [];
        problem = "";
        n = wanted();
        rows = tbl.Data;
        if isnan(n)
            problem = "How many pups to register is a whole number from 1 to " + MAX_PUPS + ".";
            return
        end
        if n == 0
            return
        end
        [ids, problem] = nextIds(n);
        if strlength(problem) > 0
            return
        end
        if ~isequal(string(rows(:, 1)), ids)
            resize();
            problem = "The subject ids are now " + ids(1) + " to " + ids(end) + ": other subjects " + ...
                "were registered since they were listed. Look at the pups, then save again.";
            return
        end

        sex = strings(n, 1);
        weight = NaN(n, 1);
        wrong = strings(1, 0);
        for k = 1:n
            sex(k) = string(rows{k, 2});
            [w, err] = CarasLabDBApp.parseNumber(string(rows{k, 3}));
            if strlength(err) > 0
                wrong(end+1) = "Birth weight of pup " + k + ": " + err; %#ok<AGROW>
            elseif w <= 0
                wrong(end+1) = "Birth weight of pup " + k + ": it must be more than 0 g."; %#ok<AGROW>
            end
            weight(k) = w;
        end
        if projectDd.Value == 0
            wrong(end+1) = "Choose the project of the pups.";
        end
        if ~isempty(wrong)
            problem = strjoin(wrong, newline);
            return
        end

        pups = struct("Table", table(ids, sex, weight, ...
            VariableNames=["subject_id", "sex", "birth_weight_g"]), ...
            "ProjectId", projIds(projectDd.Value), "Args", {{}});
        if speciesDd.Value > 0
            pups.Args = {"SpeciesCode", spCodes(speciesDd.Value)};
        end
    end
end

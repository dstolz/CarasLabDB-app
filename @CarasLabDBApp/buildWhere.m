function w = buildWhere(obj, tabDef, rows, quickText, quickRegex, tagText, refs)
%BUILDWHERE Assemble a safe SQL WHERE clause from the filter widgets.
%
%   w = buildWhere(obj, tabDef, rows, quickText, quickRegex, tagText) returns a string
%   beginning with " WHERE " (or "" when there is nothing to filter). Column
%   identifiers come only from tabDef (internal, trusted); every user VALUE is
%   escaped through CarasLabDB.sqlLiteral. Values are passed as quoted string
%   literals and Postgres casts them to the column type for =, >=, <= — so a
%   date/number typed as text still compares correctly.
%
%   Modes:
%       Exact    -> col = <lit>
%       Contains -> CAST(col AS text) ILIKE %val%   (case-insensitive substring;
%                   %, _ and \ in val are matched literally)
%       Regex    -> CAST(col AS text) ~* val        (case-insensitive POSIX regex)
%       Range    -> col >= <lo> [AND col <= <hi>]
%
%   Dates. On a date / timestamp column (tabDef.DateCols) a value written as a
%   bare date, yyyy-MM-dd (2026-7-2 is read the same), stands for that whole
%   day in the session time zone
%   (the workstation's): Exact becomes col >= <d> AND col < <d>::date + 1, and
%   the upper end of a Range becomes col < <hi>::date + 1, so "to 2026-07-02"
%   includes everything that happened on 2 July. A value with a time of day
%   is compared as written.
%
%   Names. A column that refers to another record (CarasLabDBApp.referenceColumn)
%   and that REFS has names for matches, in Exact, Contains and Regex, the
%   stored id or the record's name: the names travel as values of the query.
%
%   Tag filter (TAGTEXT), the same grammar as the web dashboard's: tokens
%   separated by spaces must all hold; "-tok" must not; "ns:*" is any current
%   tag of namespace ns; a bare token means tag:<token>. For example
%       stage:raw -qc:fail topic:*
%   becomes one clause
%       artifact_id IN (SELECT f.entity_id::uuid FROM lab.fn_find_by_tags(
%           'artifact', ARRAY['stage:raw', 'topic:*']::text[], NULL::text[],
%           ARRAY['qc:fail']::text[], false) f)
%   so the semantics are the database's own (lab.fn_find_by_tags gives the
%   rows lab.fn_tag_match accepts, found once as a set), as in the
%   CarasLabDB get* methods and the MCP server. Its last argument is always
%   false: the relation the tab reads decides which rows are active. The entity kind comes from a
%   fixed map of the tab key and the id column from tabDef.Columns(1); each
%   token is validated with CarasLabDB.normalizeTag (a malformed token raises
%   CarasLabDB:invalidTag) and passed through CarasLabDB.sqlLiteral.
%
%   See also CARASLABDBAPP/APPLYFILTERS, CARASLABDB/SQLLITERAL.

    arguments
        obj (1,1) CarasLabDBApp
        tabDef (1,1) struct
        rows struct
        quickText (1,1) string
        quickRegex (1,1) logical
        tagText (1,1) string = ""
        refs (1,1) struct = struct()
    end

    clauses = strings(1, 0);

    % Quick subject search: any of the tab's subject columns (subject_id; a
    % breeder pair's dam or sire). A tab without one ignores it.
    qt = strtrim(quickText);
    subjectCols = reshape(string(tabDef.SubjectCols), 1, []);
    if strlength(qt) > 0 && ~isempty(subjectCols)
        if quickRegex
            tests = "CAST(" + subjectCols + " AS text) ~* " + CarasLabDB.sqlLiteral(qt);
        else
            tests = "CAST(" + subjectCols + " AS text) ILIKE " + ...
                CarasLabDB.sqlLiteral(local_likePattern(qt));
        end
        clauses(end+1) = "(" + strjoin(tests, " OR ") + ")";
    end

    for i = 1:numel(rows)
        col = rows(i).Col;
        mode = rows(i).Mode;
        val = strtrim(rows(i).Val);
        val2 = strtrim(rows(i).Val2);
        % A bare date on a date / timestamp column means that whole day.
        isDateCol = ismember(col, reshape(string(tabDef.DateCols), 1, []));

        % A column that refers to another record: what is typed may be that
        % record's name, which is what the table shows, or its id.
        kind = CarasLabDBApp.referenceColumn(tabDef.Key, col);
        if strlength(kind) > 0 && isfield(refs, char(kind)) && strlength(val) > 0 ...
                && ismember(mode, ["Exact", "Contains", "Regex"])
            clauses(end+1) = local_nameClause(col, mode, val, refs.(char(kind))); %#ok<AGROW>
            continue
        end

        switch mode
            case "Exact"
                if strlength(val) == 0, continue; end
                if isDateCol && local_isBareDate(val)
                    lit = CarasLabDB.sqlLiteral(val);
                    clauses(end+1) = "(" + col + " >= " + lit + " AND " + ...
                        col + " < (" + lit + "::date + 1))"; %#ok<AGROW>
                else
                    clauses(end+1) = col + " = " + CarasLabDB.sqlLiteral(val); %#ok<AGROW>
                end

            case "Contains"
                if strlength(val) == 0, continue; end
                clauses(end+1) = "CAST(" + col + " AS text) ILIKE " + ...
                    CarasLabDB.sqlLiteral(local_likePattern(val)); %#ok<AGROW>

            case "Regex"
                if strlength(val) == 0, continue; end
                clauses(end+1) = "CAST(" + col + " AS text) ~* " + ...
                    CarasLabDB.sqlLiteral(val); %#ok<AGROW>

            case "Range"
                parts = strings(1, 0);
                if strlength(val) > 0
                    parts(end+1) = col + " >= " + CarasLabDB.sqlLiteral(val); %#ok<AGROW>
                end
                if strlength(val2) > 0
                    if isDateCol && local_isBareDate(val2)
                        % "to 2026-07-02" includes all of 2 July.
                        parts(end+1) = col + " < (" + ...
                            CarasLabDB.sqlLiteral(val2) + "::date + 1)"; %#ok<AGROW>
                    else
                        parts(end+1) = col + " <= " + CarasLabDB.sqlLiteral(val2); %#ok<AGROW>
                    end
                end
                if ~isempty(parts)
                    clauses(end+1) = "(" + strjoin(parts, " AND ") + ")"; %#ok<AGROW>
                end
        end
    end

    tagClause = local_tagClause(tabDef, tagText, obj.pQualify("fn_find_by_tags"));
    if strlength(tagClause) > 0
        clauses(end+1) = tagClause;
    end

    if isempty(clauses)
        w = "";
    else
        w = " WHERE " + strjoin(clauses, " AND ");
    end
end

% =============================================================================
function c = local_nameClause(col, mode, val, ref)
    %LOCAL_NAMECLAUSE Exact / Contains / Regex on COL by the stored id or by REF's names.
    %   COL is internal; VAL, the ids and the names are escaped as values.
    switch mode
        case "Exact"
            test = " = " + CarasLabDB.sqlLiteral(val);
        case "Contains"
            test = " ILIKE " + CarasLabDB.sqlLiteral(local_likePattern(val));
        otherwise
            test = " ~* " + CarasLabDB.sqlLiteral(val);
    end
    c = "CAST(" + col + " AS text)" + test;
    if isempty(ref.Id)
        return
    end
    pairs = strings(1, numel(ref.Id));
    for i = 1:numel(ref.Id)
        pairs(i) = "(" + CarasLabDB.sqlLiteral(ref.Id(i)) + ", " + ...
            CarasLabDB.sqlLiteral(ref.Name(i)) + ")";
    end
    c = "(" + c + " OR CAST(" + col + " AS text) IN (SELECT r.id FROM (VALUES " + ...
        strjoin(pairs, ", ") + ") AS r(id, name) WHERE r.name" + test + "))";
end

function p = local_likePattern(val)
    %LOCAL_LIKEPATTERN "%val%" with the LIKE wildcards in VAL made literal.
    %   Without this "G_04" also matches "GX04" and "%" matches every row.
    %   Backslash is Postgres's default LIKE escape character, so it is
    %   escaped first; sqlLiteral then quotes the whole pattern as a value.
    v = replace(val, "\", "\\");
    v = replace(v, "%", "\%");
    v = replace(v, "_", "\_");
    p = "%" + v + "%";
end

function tf = local_isBareDate(val)
    %LOCAL_ISBAREDATE True for a date with no time of day, written yyyy-MM-dd.
    %   One-digit months and days (2026-7-2) count too: Postgres reads them
    %   as the same date, and they must not fall back to "midnight only".
    tf = ~isempty(regexp(char(val), '^\d{4}-\d{1,2}-\d{1,2}$', 'once'));
end

function c = local_tagClause(tabDef, tagText, fnRef)
    %LOCAL_TAGCLAUSE The lab.fn_find_by_tags clause for the Tags field, or "".
    %   FNREF is the schema-qualified function name (internal).
    c = "";
    if ismissing(tagText)
        return
    end
    toks = string(regexp(char(tagText), '\S+', 'match'));
    allOf = strings(1, 0);
    noneOf = strings(1, 0);
    for i = 1:numel(toks)
        t = toks(i);
        if startsWith(t, "-")
            t = extractAfter(t, 1);
            if strlength(t) > 0
                noneOf(end+1) = t; %#ok<AGROW>
            end
        else
            allOf(end+1) = t; %#ok<AGROW>
        end
    end
    if isempty(allOf) && isempty(noneOf)
        return
    end

    % Fixed tab -> entity-kind map: the kind is never taken from user text.
    % The colony tabs hold rows that carry no tags: the Tags field, shared by
    % all tabs, is not applied there (applyFilters says so).
    switch tabDef.Key
        case "projects",  kind = "project";
        case "subjects",  kind = "subject";
        case "sessions",  kind = "session";
        case "events",    kind = "event";
        case "artifacts", kind = "artifact";
        otherwise
            return
    end
    pk = tabDef.Columns(1);              % PK is always the first column (internal)

    % The id is compared as it is stored (a uuid; a subject's is text), so the
    % query can use the index on it.
    idCast = "::uuid";
    if kind == "subject"
        idCast = "";
    end
    c = pk + " IN (SELECT f.entity_id" + idCast + " FROM " + fnRef + "(" + ...
        CarasLabDB.sqlLiteral(kind) + ", " + local_array(allOf) + ", NULL::text[], " + ...
        local_array(noneOf) + ", false) f)";
end

function a = local_array(tokens)
    %LOCAL_ARRAY Validated tag tokens as an ARRAY[...]::text[] literal (NULL if none).
    if isempty(tokens)
        a = "NULL::text[]";
        return
    end
    tokens = CarasLabDB.normalizeTag(tokens, AllowWildcard=true);
    lits = strings(1, numel(tokens));
    for i = 1:numel(tokens)
        lits(i) = CarasLabDB.sqlLiteral(tokens(i));
    end
    a = "ARRAY[" + strjoin(lits, ", ") + "]::text[]";
end

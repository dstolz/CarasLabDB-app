function [re, why] = namePattern(pattern, opts)
%NAMEPATTERN The regular expression for a file-name pattern, and why it is not valid.
%
%   [re, why] = CarasLabDBApp.namePattern("*.dat; SUBJ-ID-04##_*.mat")
%   [re, why] = CarasLabDBApp.namePattern("^raw\.dat$", Regex=true)
%
%   The name patterns of the file windows, database-free. A pattern is
%   matched against a file's name only (never its folder).
%
%   Simplified (the default): the pattern is the WHOLE name, and
%       *        any characters, or none
%       ?        exactly one character
%       #        exactly one digit (0-9)
%       [abc]    one of the characters listed; [a-z] a range; [!abc] or
%                [^abc] any one character except those
%       ;        separates alternatives: "*.dat; *.mat" is either
%   Every other character stands for itself (a dot is a dot, a
%   parenthesis a parenthesis), and white space around an alternative is
%   ignored. "*.dat" is every name that ends in .dat; "raw.dat" is that
%   name only. Letter case is the caller's choice (regexp 'ignorecase').
%
%   Regex=true: PATTERN is a MATLAB regular expression, used as written
%   (it matches anywhere in the name unless anchored with ^ and $).
%
%   RE is the regular expression to pass to regexp ("" for an empty
%   pattern, which every name matches). WHY is "" when the pattern is
%   valid, otherwise what is wrong with it, in words for a person; RE is
%   then "". Nothing is matched with a pattern that is not valid: a typo
%   must not quietly leave files out (or let others in). MATLAB's regexp
%   accepts some malformed expressions (an unclosed parenthesis) without an
%   error, so every group and character class is checked to be closed here
%   before regexp is asked.
%
%   See also CARASLABDBAPP/SHOWFILETRANSFERDIALOG, CARASLABDBAPP/SHOWFINDFILEDIALOG, REGEXP.

    arguments
        pattern (1,1) string
        opts.Regex (1,1) logical = false
    end

    re = "";
    why = "";
    if ismissing(pattern) || strlength(strtrim(pattern)) == 0
        return
    end

    if opts.Regex
        why = local_regexProblem(pattern);
        candidate = pattern;
    else
        [candidate, why] = local_translate(pattern);
    end
    if strlength(why) == 0
        try
            regexp('x', char(candidate), 'once');
        catch reErr
            why = string(reErr.message);
        end
    end
    if strlength(why) == 0
        re = candidate;
    end
end

% =============================================================================
function [re, why] = local_translate(pattern)
    %LOCAL_TRANSLATE A simplified pattern as an anchored regular expression.
    re = "";
    why = "";
    parts = strtrim(split(pattern, ";"));
    parts = parts(strlength(parts) > 0);
    if isempty(parts)
        why = "it holds only ; separators";
        return
    end
    alts = strings(numel(parts), 1);
    for p = 1:numel(parts)
        c = char(parts(p));
        out = "";
        k = 1;
        n = numel(c);
        while k <= n
            ch = c(k);
            switch ch
                case '*'
                    out = out + ".*";
                case '?'
                    out = out + ".";
                case '#'
                    out = out + "[0-9]";
                case '['
                    j = k + 1;
                    negate = j <= n && (c(j) == '!' || c(j) == '^');
                    if negate
                        j = j + 1;
                    end
                    first = j;
                    while j <= n && c(j) ~= ']'
                        j = j + 1;
                    end
                    if j > n
                        why = "a [ is not closed by a ] (in """ + parts(p) + """)";
                        return
                    end
                    body = c(first:j - 1);
                    if isempty(body)
                        why = "[] lists no characters (in """ + parts(p) + """)";
                        return
                    end
                    bad = local_badRange(body);
                    if strlength(bad) > 0
                        why = bad + " (in """ + parts(p) + """)";
                        return
                    end
                    % Inside a class only \ ] ^ - [ are special; the range
                    % dashes are kept, everything else is taken literally.
                    lit = regexprep(body, '([\\\]\[\^])', '\\$1');
                    if negate
                        out = out + "[^" + lit + "]";
                    else
                        out = out + "[" + lit + "]";
                    end
                    k = j;
                case ']'
                    why = "a ] closes no [ (in """ + parts(p) + """)";
                    return
                otherwise
                    out = out + string(regexptranslate("escape", ch));
            end
            k = k + 1;
        end
        alts(p) = out;
    end
    if isscalar(alts)
        re = "^" + alts + "$";
    else
        re = "^(?:" + strjoin(alts, "|") + ")$";
    end
end

function why = local_badRange(body)
    %LOCAL_BADRANGE Why a range in a [...] class is backwards ("" when every range is in order).
    why = "";
    for k = 2:numel(body) - 1
        if body(k) == '-' && body(k - 1) > body(k + 1)
            why = "the range " + string(body(k - 1:k + 1)) + " runs backwards";
            return
        end
    end
end

function why = local_regexProblem(pattern)
    %LOCAL_REGEXPROBLEM Why PATTERN is not a well-formed regular expression ("" when it is).
    %   An escaped character (\x) is skipped; a ] right after [ or [^ is
    %   part of the class. A valid but unusual pattern refused here can be
    %   written with escapes.
    why = "";
    c = char(pattern);
    n = numel(c);
    depth = 0;
    k = 1;
    while k <= n
        ch = c(k);
        if ch == '\'
            if k == n
                why = "it ends with a lone \";
                return
            end
            k = k + 2;
            continue
        elseif ch == '['
            j = k + 1;
            if j <= n && c(j) == '^'
                j = j + 1;
            end
            if j <= n && c(j) == ']'
                j = j + 1;
            end
            closed = false;
            while j <= n
                if c(j) == '\'
                    j = j + 2;
                    continue
                end
                if c(j) == ']'
                    closed = true;
                    break
                end
                j = j + 1;
            end
            if ~closed
                why = "a [ is not closed by a ] (write \[ for a bracket in the name)";
                return
            end
            k = j + 1;
            continue
        elseif ch == '('
            depth = depth + 1;
        elseif ch == ')'
            depth = depth - 1;
            if depth < 0
                why = "a ) closes no ( (write \) for a parenthesis in the name)";
                return
            end
        end
        k = k + 1;
    end
    if depth > 0
        why = "a ( is not closed by a ) (write \( for a parenthesis in the name)";
    end
end

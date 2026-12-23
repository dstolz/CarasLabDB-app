function s = refusalText(message)
%REFUSALTEXT The database's own sentence, and its hint, out of an error's message.
%
%   s = CarasLabDBApp.refusalText(message) takes the message of an error
%   raised by CarasLabDB for a refusal of the database, for example
%
%       Driver Error: ERROR:  colony records are entered in ...: subject
%       SUBJ-ID-0123 was not added
%       HINT:  Enter it in the master log; ...
%
%   and returns what the database says to a person: the sentence after
%   "ERROR:" and, below it, the hint. The words are the database's; only the
%   driver's words in front of them and other lines (a context, the
%   statement) are left out.
%
%   See also CARASLABDBAPP/PTELLREFUSAL, CARASLABDBAPP/COLONYOFFERS.

    arguments
        message (1,1) string
    end

    text = strtrim(regexprep(char(message), '^.*?ERROR:\s*', '', 'once'));
    lines = strtrim(splitlines(string(text)));
    s = lines(1);
    hint = regexp(text, 'HINT:\s*([^\r\n]+)', 'tokens', 'once', 'ignorecase');
    if ~isempty(hint)
        s = s + newline + newline + strtrim(string(hint{1}));
    end
end

function sizes = entryBytes(d)
%ENTRYBYTES The size of each entry of a folder listing, NaN for an entry that has none.
%
%   sizes = CarasLabDBApp.entryBytes(d)
%
%   D is what DIR returned, or a part of it. SIZES is a row with one number
%   per element of D, in D's order. DIR gives an entry it cannot size (a
%   link that leads nowhere) an empty BYTES, and [d.bytes] then has fewer
%   numbers than D has entries, so every size after that entry would be
%   paired with another entry's name. Here such an entry is NaN: it is no
%   size, equals no recorded size, and the windows that list files do not
%   read or take the entry.
%
%   See also CARASLABDBAPP/SHOWFINDFILEDIALOG, CARASLABDBAPP/SHOWFILETRANSFERDIALOG.

    arguments
        d struct
    end

    sizes = NaN(1, numel(d));
    for k = 1:numel(d)
        b = d(k).bytes;
        if isnumeric(b) && isscalar(b)
            sizes(k) = double(b);
        end
    end
end

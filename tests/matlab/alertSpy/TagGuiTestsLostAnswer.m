classdef TagGuiTestsLostAnswer < handle
    %TAGGUITESTSLOSTANSWER A connection on which a test can act in the middle of a save.
    %
    %   conn = TagGuiTestsLostAnswer(db.Connection) stands in for the
    %   database connection of a CarasLabDB (CarasLabDB(Connection=conn, ...)),
    %   passing everything on to the real one. While LoseNext is true, the
    %   next commit is made for real and then raises, as when the connection
    %   drops before the server's answer arrives: what was written is stored
    %   and the app is told of an error. LoseNext is then false again.
    %
    %   While BeforeWrite is a function, it is called once, just before the
    %   next statement sent with fetch that is no SELECT and holds WriteTo (a
    %   table's name): what somebody else does between the app's last look at
    %   a row and its write.
    %
    %   Closing this connection leaves the real one open: it is the test
    %   fixture's.
    %
    %   See also TAGGUITESTS.

    properties
        LoseNext (1,1) logical = false
        BeforeWrite = []                % a function handle, or []
        WriteTo (1,1) string = ""
    end

    properties (Dependent)
        AutoCommit
        Message
    end

    properties (Access = private)
        Real
    end

    methods
        function obj = TagGuiTestsLostAnswer(real)
            obj.Real = real;
        end

        function v = get.AutoCommit(obj)
            v = obj.Real.AutoCommit;
        end

        function set.AutoCommit(obj, v)
            obj.Real.AutoCommit = v;
        end

        function v = get.Message(obj)
            v = obj.Real.Message;
        end

        function tf = isopen(obj)
            tf = isopen(obj.Real);
        end

        function T = fetch(obj, sql)
            if ~isempty(obj.BeforeWrite) && contains(sql, obj.WriteTo) ...
                    && ~startsWith(strtrim(string(sql)), "SELECT")
                act = obj.BeforeWrite;
                obj.BeforeWrite = [];
                act();
            end
            T = fetch(obj.Real, sql);
        end

        function execute(obj, sql)
            execute(obj.Real, sql);
        end

        function commit(obj)
            commit(obj.Real);
            if obj.LoseNext
                obj.LoseNext = false;
                error("TagGuiTests:lostAnswer", "the connection was lost before the answer arrived");
            end
        end

        function rollback(obj)
            rollback(obj.Real);
        end

        function close(~)
        end
    end
end

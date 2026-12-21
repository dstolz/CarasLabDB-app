function why = destinationRootProblem(mount, rootName)
%DESTINATIONROOTPROBLEM Why files cannot be put under a storage root at MOUNT ("" when they can).
%
%   why = CarasLabDBApp.destinationRootProblem(mount, rootName)
%
%   The judgment of the destination of Copy or move files
%   (SHOWFILETRANSFERDIALOG), made before anything is copied: MOUNT is the
%   folder storage root ROOTNAME is said to be at on this computer. A file
%   put below MOUNT is recorded as a file of ROOTNAME, so MOUNT must be that
%   root and must be there. It is the rule the folder searched is held to
%   (CARASLABDBAPP.FILEACCESS with no file), in the words of a destination:
%       * MOUNT is "", is not a folder here, or cannot be listed: the NAS is
%         not connected or not mounted;
%       * MOUNT is a folder with nothing in it, which is what a share that
%         is not mounted looks like (a new storage root has its marker file,
%         .caraslabdb-root.json, in it);
%       * MOUNT holds the marker of another storage root, or a marker that
%         cannot be read.
%   WHY is one or two sentences for a person, ending with a full stop.
%   Nothing is written and nothing is read but the folder's listing and its
%   marker; the database is not asked. A folder below MOUNT that does not
%   exist yet is not this function's concern: it may be made.
%
%   See also CARASLABDBAPP.FILEACCESS, CARASLABDBAPP/SHOWFILETRANSFERDIALOG.

    arguments
        mount (1,1) string
        rootName (1,1) string = ""
    end

    where = "the storage location";
    if strlength(rootName) > 0
        where = "storage location " + rootName;
    end
    a = CarasLabDBApp.fileAccess(mount, "", RootName=rootName);
    switch a.State
        case "root_ok"
            why = "";
        case "not_mapped"
            why = "This computer does not know where " + where + " is: say the folder it " + ...
                "is at on this computer.";
        case "unavailable"
            why = strtrim(mount) + " cannot be reached or listed from this computer: the NAS " + ...
                "may be switched off, disconnected or not mounted, or this account may not " + ...
                "read it. A file put there could not be recorded in " + where + ...
                ". Reconnect the network drive, then try again.";
        case "root_empty"
            why = strtrim(mount) + " has nothing in it, which is what a share that is not " + ...
                "mounted looks like: a file put there would not be in " + where + ...
                ". Mount the network drive, then try again.";
        case "wrong_root"
            why = a.Message;
        otherwise
            why = a.Title + " " + a.Message;
    end
end

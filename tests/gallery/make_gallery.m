function make_gallery()
%MAKE_GALLERY Take the pictures of APPGALLERY; never an error.
%
%       addpath("tests", "tests/gallery"); make_gallery
%
%   CI runs it after the tests on Linux (R2025a), with the environment
%   variables of the GUI tests and APPGALLERY_DIR, the folder the pictures
%   go to; tests/screen_to_log.py --gallery prints them into the job's log.
%   A picture that could not be taken is said and the others are taken: this
%   shows the app, it checks nothing.
%
%   See also APPGALLERY.

    try
        setup_test_paths();
        results = runtests(fullfile(fileparts(mfilename("fullpath")), "AppGallery.m"));
        fprintf("Gallery: %d of %d windows shown without an error.\n", ...
            nnz([results.Passed]), numel(results));
    catch ME
        fprintf("(The gallery could not be made: %s)\n", ME.message);
    end
end

function lines = sameDayWeightLines(readings, subjects)
%SAMEDAYWEIGHTLINES Weights already recorded on the day of a husbandry batch.
%
%   lines = CarasLabDBApp.sameDayWeightLines(readings, subjects) gives one
%   line for each husbandry weight that one of SUBJECTS already has that day,
%   for the confirmation of the daily husbandry grid (information, never a
%   refusal). READINGS is a table of that day's husbandry events with the
%   string columns subject_id, at_time ("HH:mm"), measure and weight_text
%   (the weight as stored; missing when none) and the logical column
%   same_time (at the batch's exact time). A 1x0 string when there is none.
%
%   See also CARASLABDBAPP/SHOWHUSBANDRYENTRY.

    arguments
        readings table
        subjects string
    end

    lines = strings(1, 0);
    for i = 1:height(readings)
        w = readings.weight_text(i);
        if ismissing(w) || strlength(w) == 0 || ~ismember(readings.subject_id(i), subjects)
            continue
        end
        if readings.same_time(i)
            when = "at this same time";
        else
            when = "that day";
        end
        lines(end+1) = readings.subject_id(i) + ":  " + w + " g already recorded " + when + ...
            " (" + readings.at_time(i) + ", measure " + readings.measure(i) + ")"; %#ok<AGROW>
    end
end

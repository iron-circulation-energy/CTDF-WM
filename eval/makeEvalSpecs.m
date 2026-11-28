function specs = makeEvalSpecs(p, years, seeds, scenarios, c, extra)
%MAKEEVALSPECS Generate evaluation-episode specifications (years × seeds × scenarios) for evalEpisodes.
%   Each episode has len = p.exp.warmup + p.exp.evalDays days; exclude the first warmup days from metrics;
%   Evaluation always starts on day 1 of the declared year. buildEvalSegment prepends
%   historical warm-up, so 365 scored days never include the following year.
%   copy fields from extra (optional struct) unchanged into each episode specification (e.g., carbon, h2, keepTrace).
%   Output specs: struct array with fields year, seed, scenario, d0, len, warmup, c, initSOC, keepTrace, and extra fields.

if nargin < 6
    extra = struct();
end
if ischar(scenarios) || isstring(scenarios)
    scenarios = cellstr(scenarios);
end
len = p.exp.warmup + p.exp.evalDays;
if p.exp.evalDays > p.weather.daysPerYear
    error('makeEvalSpecs:year', 'Evaluation cannot exceed one declared weather year.');
end
cells = {};
fn = fieldnames(extra);
for y = years(:)'
    for s = seeds(:)'
        for m = 1:numel(scenarios)
            sp = struct();
            sp.year = y;
            sp.seed = s;
            sp.scenario = scenarios{m};
            sp.d0 = 1;
            sp.calendarEvaluation = true;
            sp.len = len;
            sp.warmup = p.exp.warmup;
            sp.c = c;
            sp.initSOC = p.exp.initSOC;
            sp.keepTrace = false;
            for f = 1:numel(fn)
                sp.(fn{f}) = extra.(fn{f});
            end
            cells{end + 1} = sp; %#ok<AGROW>
        end
    end
end
specs = [cells{:}];
end

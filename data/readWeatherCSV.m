function W = readWeatherCSV(file, p)
%READWEATHERCSV Read observed daily wind, solar, and load data to replace synthetic weather years.
%   CSV columns: year, day, EW, ES, EL (MWh/day), optional regime (1 normal, 2 low wind/solar, 3 surplus).
%   If regime is absent, classifyRegime classifies by daily wind/solar energy relative to its seasonal baseline (< regLow: low wind/solar; > regHigh: surplus).
%   When p.weather.csvLastIsTail is true, the CSV's last year is used only as the preceding year's tail (not a model year; used by prepareRealData).
%   Recover latent AR residuals by inverting the observation equation: e = E /(cap·24·cf(doy)·m(reg)) − 1, enabling conditional forecasts.
%   Years must be consecutive; each must contain exactly day=1:365 with no missing or duplicate days. For leap years, remove February 29 first, then renumber days 1:365,
%   consistent with era5ToHourly; do not simply truncate day 366 of a leap year. Use the first tailDays days of the next year as the tail;
%   when csvLastIsTail is false, wrap to the start of the first year to complete the final model year's
%   tail (used only for look-ahead forecasts, scenario windows, and segment extraction; statistics use only the first 365 days), giving every year length 365 + tailDays. Column names are case-insensitive.
%   Note: weather-process parameters (seasonality, transition matrix P, regime multipliers, AR(1)) come from p.weather; reestimate them on training years before using observed data
%   (prepareRealData → fitWeatherModel does this automatically).

if isempty(file) || ~isfile(file)
    error('readWeatherCSV:file', 'Weather CSV file not found: %s.', file);
end
T = readtable(file);
need = {'year', 'day', 'EW', 'ES', 'EL', 'regime'};
vn = T.Properties.VariableNames;
for m = 1:numel(need)
    k = find(strcmpi(vn, need{m}), 1);
    if isempty(k)
        if m <= 5
            error('readWeatherCSV:col', 'CSV column %s is missing.', need{m});
        end
    else
        vn{k} = need{m};
    end
end
T.Properties.VariableNames = vn;
T = sortrows(T, {'year', 'day'});
yrs = unique(T.year)';
if isempty(yrs) || ~isnumeric(T.year) || any(~isfinite(T.year)) || any(T.year ~= fix(T.year))
    error('readWeatherCSV:calendar','CSV year values must be finite integers, with at least 365 complete days per year.');
end
if any(diff(yrs) ~= 1)
    error('readWeatherCSV:calendar','CSV years must be consecutive; records separated by missing years cannot be treated as adjacent weather days.');
end
for y = yrs
    days = T.day(T.year == y);
    if ~isnumeric(days) || ~isequal(days(:), (1:365)')
        error('readWeatherCSV:calendar', ['CSV year %d must contain each day=1:365 exactly once (no missing or duplicate days). ' ...
            'For leap years, remove February 29 and renumber the days first; unconverted 366-day calendars are not accepted.'], y);
    end
end
w = p.weather;
nY = numel(yrs);
if isfield(w, 'csvLastIsTail') && w.csvLastIsTail
    nY = nY - 1;                                      % Use the final year only as a tail.
    if nY < 1
        error('readWeatherCSV:tail', 'The CSV must contain at least 2 years when csvLastIsTail is true.');
    end
end
W = repmat(struct('reg', [], 'eW', [], 'eS', [], 'eL', [], 'doy', [], 'EW', [], 'ES', [], 'EL', [], ...
    'carbon', [], 'h2', [], 'year', [], 'N', [], 'calendarYear', [], 'sourceYearIndex', []), 1, nY);
rs = RandStream('twister', 'Seed', p.seed + 5);
for m = 1:nY
    rows = T.year == yrs(m);
    if m < numel(yrs)
        nxt = find(T.year == yrs(m + 1));
    else
        nxt = find(T.year == yrs(1));                 % Final year: wrap to the start of the first year to complete the tail.
    end
    rows = find(rows);
    rows = [rows; nxt(1:min(numel(nxt), w.tailDays))]; %#ok<AGROW>
    EW = T.EW(rows)';
    ES = T.ES(rows)';
    EL = T.EL(rows)';
    N = numel(rows);
    doy = mod((1:N) - 1, 365) + 1;
    cfW = w.cfW0 + w.cfWamp * cos(2 * pi * (doy - w.cfWpeak) / 365);
    cfS = w.cfS0 + w.cfSamp * cos(2 * pi * (doy - w.cfSpeak) / 365);
    lf = 1 + w.lAmp1 * cos(2 * pi * (doy - w.lPeak1) / 365) + w.lAmp2 * cos(4 * pi * (doy - w.lPeak2) / 365);
    if any(strcmp(T.Properties.VariableNames, 'regime'))
        reg = T.regime(rows)';
    else
        reg = classifyRegime(EW, ES, doy, p);
    end
    W(m).reg = reg;
    W(m).eW = EW ./ (p.re.capW * 24 * cfW .* w.mW(reg)) - 1;
    W(m).eS = ES ./ (p.re.capS * 24 * cfS .* w.mS(reg)) - 1;
    W(m).eL = EL ./ (p.load.mean * 24 * lf) - 1;
    W(m).doy = doy;
    W(m).EW = EW;
    W(m).ES = ES;
    W(m).EL = EL;
    W(m).carbon = w.carbonRange(1) + diff(w.carbonRange) * rand(rs);
    W(m).h2 = w.h2Range(1) + diff(w.h2Range) * rand(rs);
    W(m).year = m;
    W(m).N = N;
    W(m).calendarYear = yrs(m);
    [~, W(m).sourceYearIndex] = ismember(T.year(rows)', yrs);
end
end

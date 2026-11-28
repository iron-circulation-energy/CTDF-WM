function rep = downloadWeather(p, n, opts)
%DOWNLOADWEATHER Download hourly ERA5 data for the regional case and national assessment (via the Open-Meteo historical weather API).
%   rep = downloadWeather(p, n), p = params_paper(), n = params_national(); if n is empty, download regional data only.
%   One request per site-year; cache raw data as <rawDir>/<site>_<year>.mat; skip downloaded site-years with matching metadata,
%   so rerunning resumes after interruption or reaching the free API's daily limit.
%   All regional data (reduction-side renewable sites and load sites, including the tail year) must be downloaded, otherwise raise an error;
%   download national data with the calibration year first, then year by year; stop at the API limit and record the missing count in rep.
%   Run the national assessment on complete years; subsequent runs fill remaining gaps.
%   Skip national data if opts.national is false.
%   Output rep: regionalFiles, nationalFiles, nationalMissing, nationalComplete.

if nargin < 2
    n = [];
end
if nargin < 3
    opts = struct();
end
rep = struct('regionalFiles', 0, 'nationalFiles', 0, 'nationalMissing', 0, 'nationalComplete', true);

% ---------- Regional case ----------
e = p.weather.era5;
allY = [e.years(:)', e.tailYear];
fo = struct('vars', {e.vars}, 'rawDir', fullfile(e.dataDir, 'raw'), 'pause', e.pause, 'model', e.model, ...
    'timezone', e.timezone, 'url', e.url);
fprintf('Regional ERA5: %d reduction sites, %d load sites, years %d–%d.\n', numel(e.reSites), numel(e.loadSites), ...
    allY(1), allY(end));
for k = 1:numel(e.reSites)
    fetchERA5OpenMeteo(e.reSites(k), allY, fo);
    rep.regionalFiles = rep.regionalFiles + numel(allY);
end
if isempty(e.loadFile)
    foT = fo;
    foT.vars = {'temperature_2m'};
    for k = 1:numel(e.loadSites)
        fetchERA5OpenMeteo(e.loadSites(k), allY, foT);
        rep.regionalFiles = rep.regionalFiles + numel(allY);
    end
end
fprintf('Regional ERA5 coverage is complete (%d site-years).\n', rep.regionalFiles);

% ---------- National assessment ----------
if isempty(n) || ~getf(opts, 'national', true)
    return;
end
N = natLoadInputs(n);
en = n.era5;
[keys, ia] = unique(N.pts.key, 'stable');
yrs = [en.windCalYear, setdiff(en.years(:)', en.windCalYear, 'stable')];
fon = struct('vars', {en.vars}, 'rawDir', en.rawDir, 'pause', en.pause, 'model', en.model, 'timezone', en.timezone, ...
    'url', en.url, 'waits', en.waits, 'maxRetry', en.maxRetry, 'apikey', en.apikey);
if ~exist(en.rawDir, 'dir')
    mkdir(en.rawDir);
end
have = false(numel(keys), numel(yrs));
for m = 1:numel(yrs)
    for k = 1:numel(keys)
        have(k, m) = isfile(fullfile(en.rawDir, sprintf('%s_%d.mat', keys(k), yrs(m))));
    end
end
fprintf('National ERA5: %d representative sites × %d years; %d site-years available, %d to download.\n', numel(keys), numel(yrs), nnz(have), ...
    nnz(~have));
nFail = 0;
for m = 1:numel(yrs)
    for k = 1:numel(keys)
        if have(k, m)
            continue;
        end
        site = struct('name', keys(k), 'lat', N.pts.lat(ia(k)), 'lon', N.pts.lon(ia(k)));
        try
            fetchERA5OpenMeteo(site, yrs(m), fon);
            have(k, m) = true;
            nFail = 0;
        catch err
            nFail = nFail + 1;
            fprintf('  Skipping %s, year %d (%s); continuing with the remaining representative sites.\n', site.name, yrs(m), err.message);
            if nFail >= getf(en, 'maxConsecutiveFail', 4)
                fprintf(['National ERA5 downloads paused after %d consecutive site-year failures; the network or API is temporarily unavailable. ', ...
                    '%d site-years downloaded, %d missing. Rerun main later to resume.\n'], nFail, nnz(have), nnz(~have));
                rep.nationalFiles = nnz(have);
                rep.nationalMissing = nnz(~have);
                rep.nationalComplete = false;
                return;
            end
        end
    end
end
rep.nationalFiles = nnz(have);
rep.nationalMissing = nnz(~have);
rep.nationalComplete = all(have(:));
if rep.nationalComplete
    fprintf('National ERA5 coverage is complete (%d site-years).\n', rep.nationalFiles);
else
    fprintf('National ERA5 download pass finished: %d site-years available, %d missing (individual failures skipped). Rerun main to complete coverage.\n', ...
        rep.nationalFiles, rep.nationalMissing);
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

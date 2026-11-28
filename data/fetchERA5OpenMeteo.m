function H = fetchERA5OpenMeteo(site, years, opt)
%FETCHERA5OPENMETEO Download hourly ERA5 reanalysis from the Open-Meteo Historical Weather API (run on the user's computer; internet required).
%   H = fetchERA5OpenMeteo(site, years, opt)
%   site  Struct: name (short English name used as the filename), lat, lon (degrees).
%   years Vector of calendar years.
%   opt   Struct (defaults below):
%     url       API endpoint, default 'https://archive-api.open-meteo.com/v1/archive'
%     vars      Cell array of hourly variable names, default {'wind_speed_100m','temperature_2m','surface_pressure',
%               'shortwave_radiation','direct_radiation','diffuse_radiation'}
%     model     Reanalysis model, default 'era5' (fixed to ERA5 to avoid inconsistent series from best_match mixing other models in recent years)
%     timezone  Default 'Asia/Shanghai' (returns Beijing time; daily aggregation uses local day boundaries)
%     rawDir    Raw-data cache directory (one .mat per site and year)
%     pause     Interval between requests (s), default 2
%     maxRetry  Maximum retries per request, default 6 (wait at least 60 s after HTTP 429 rate limiting)
%     waits     Optional vector of wait times (s) after failure a (use its last entry beyond its length); if empty, use exponential backoff pause·2^a
%     apikey    Optional Open-Meteo commercial API key; if nonempty, switch to customer-archive-api and append the apikey parameter (not subject to free-tier limits)
%   Output H: 1×numel(years) cell array, each element a table with time (datetime, Beijing time) and each variable (double, missing values linearly interpolated).
%
%   One request per site and year; write results to a temporary file, then rename to rawDir/<name>_<year>.mat. Validate cached coordinates, year, model,
%   time zone, endpoint, and units. Redownload older caches lacking these metadata to ensure consistency with the current request.
%   Units: wind_speed_100m in m/s (request specifies wind_speed_unit=ms; API default is km/h), temperature_2m in °C,
%   surface_pressure in hPa, radiation in W/m² (previous-hour mean; see temporal alignment in era5ToDaily).
%   Data source and license: ERA5 (Hersbach et al., 2020, Q. J. R. Meteorol. Soc. 146:1999–2049, 0.25°, 1940–present),
%   provided through the Open-Meteo Historical Weather API (https://open-meteo.com/en/docs/historical-weather-api, CC BY 4.0,
%   free for noncommercial use, no key required); cite both in the paper's data section.

if nargin < 3
    opt = struct();
end
opt = setDefault(opt, 'url', 'https://archive-api.open-meteo.com/v1/archive');
opt = setDefault(opt, 'vars', {'wind_speed_100m', 'temperature_2m', 'surface_pressure', 'shortwave_radiation', ...
    'direct_radiation', 'diffuse_radiation'});
opt = setDefault(opt, 'model', 'era5');
opt = setDefault(opt, 'timezone', 'Asia/Shanghai');
opt = setDefault(opt, 'rawDir', fullfile(pwd, 'era5_raw'));
opt = setDefault(opt, 'pause', 2);
opt = setDefault(opt, 'maxRetry', 6);
opt = setDefault(opt, 'waits', []);
opt = setDefault(opt, 'apikey', '');
if ~exist(opt.rawDir, 'dir')
    mkdir(opt.rawDir);
end
H = cell(1, numel(years));
wopt = weboptions('ContentType', 'text', 'Timeout', 180);
for k = 1:numel(years)
    y = years(k);
    f = fullfile(opt.rawDir, sprintf('%s_%d.mat', site.name, y));
    cacheMeta = struct('schema',1,'lat',site.lat,'lon',site.lon,'year',y, ...
        'model',char(opt.model),'timezone',char(opt.timezone),'url',char(opt.url),'windSpeedUnit','ms');
    if isfile(f)
        try
            L = load(f);
            if isfield(L,'cacheMeta') && isequaln(L.cacheMeta,cacheMeta) && ...
                    all(ismember(opt.vars, L.T.Properties.VariableNames))
                H{k} = L.T;
                continue;
            end
        catch
            % Corrupt file, mismatched metadata, or missing variables: redownload
        end
    end
    url = sprintf(['%s?latitude=%.4f&longitude=%.4f&start_date=%d-01-01&end_date=%d-12-31&hourly=%s', ...
        '&models=%s&timezone=%s&wind_speed_unit=ms'], opt.url, site.lat, site.lon, y, y, ...
        strjoin(opt.vars, ','), opt.model, strrep(opt.timezone, '/', '%2F'));
    if ~isempty(opt.apikey)
        url = [strrep(url, '://archive-api.', '://customer-archive-api.'), '&apikey=', char(opt.apikey)];
    end
    txt = '';
    for a = 1:opt.maxRetry
        try
            txt = webread(url, wopt);
            break;
        catch err
            if a == opt.maxRetry
                error('fetchERA5OpenMeteo:http', 'Download failed (site %s, year %d, %d attempts): %s', site.name, y, a, ...
                    err.message);
            end
            wt = opt.pause * 2 ^ a;
            if contains(err.message, '429')
                wt = max(wt, 60);
            end
            if ~isempty(opt.waits)
                wt = opt.waits(min(a, numel(opt.waits)));
            end
            fprintf('  Download failed for %s, year %d (%s); retrying in %.0f s (%d/%d).\n', site.name, y, err.message, wt, a, ...
                opt.maxRetry);
            pause(wt);
        end
    end
    J = jsondecode(txt);
    if ~isfield(J, 'hourly')
        error('fetchERA5OpenMeteo:format', 'The API response is missing the hourly field (site %s, year %d).', site.name, y);
    end
    T = parseHourly(J.hourly, opt.vars, site.name, y);
    tmp = fullfile(opt.rawDir, sprintf('%s_%d.tmp.mat', site.name, y));
    save(tmp, 'T', 'cacheMeta');
    movefile(tmp, f, 'f');
    H{k} = T;
    fprintf('  Downloaded %s, year %d (%d hours).\n', site.name, y, height(T));
    pause(opt.pause);
end
end

function T = parseHourly(h, vars, name, y)
% Convert hourly fields to a table; convert JSON null to NaN. Error if over 1% are missing; otherwise fill by linear interpolation.
t = datetime(h.time, 'InputFormat', 'yyyy-MM-dd''T''HH:mm');
T = table(t(:), 'VariableNames', {'time'});
for m = 1:numel(vars)
    fn = vars{m};
    if ~isfield(h, fn) && isfield(h, [fn, '_era5'])
        fn = [fn, '_era5'];                          % Some API versions append a model suffix to variable names when a model is specified.
    end
    if ~isfield(h, fn)
        error('fetchERA5OpenMeteo:var', 'The API response is missing variable %s (site %s, year %d).', vars{m}, name, y);
    end
    v = h.(fn);
    if iscell(v)
        e = cellfun(@isempty, v);
        v(e) = {NaN};
        v = cell2mat(v);
    end
    v = double(v(:));
    miss = isnan(v);
    if mean(miss) > 0.01
        error('fetchERA5OpenMeteo:missing', 'Variable %s has %.1f%% missing values, exceeding 1%% (site %s, year %d).', vars{m}, ...
            100 * mean(miss), name, y);
    end
    if any(miss)
        v = fillmissing(v, 'linear', 'EndValues', 'nearest');
    end
    T.(vars{m}) = v;
end
end

function s = setDefault(s, f, v)
if ~isfield(s, f) || isempty(s.(f))
    s.(f) = v;
end
end

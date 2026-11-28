function [p, rep] = prepareRealData(p)
%PREPAREREALDATA Prepare measured weather data (Haoji case): ERA5 hourly reanalysis → wind/solar capacity factors and load index → bias correction
%   → daily CSV (readWeatherCSV format) → estimate weather-process parameters from training years and write to p.weather.
%   [p, rep] = prepareRealData(p); see p.weather.era5 for configuration (Haoji case in params_default).
%
%   Procedure:
%   1 Download: fetchERA5OpenMeteo downloads by site and year (network required on first run; about (reduction-side sites + load sites) × years requests;
%     raw data cached in era5.dataDir/raw/; reruns or restarts after interruption download only missing years). Years include era5.years and tail year
%     era5.tailYear (used only as the final model year's look-ahead tail, excluded from training, validation, and testing).
%   2 Wind: equivalent wind speed U (density-corrected, era5ToHourly) → generic power curve windCF; bias factor α_k makes site k's annual mean capacity factor in calibration year
%     era5.windCalYear equal its province's official wind utilization hours/8760 (era5.windTarget),
%     with the same α applied to all years (uses one annual statistic, no test-year data); α = 1 when windBiasCorrect = false.
%   3 PV: fixed-tilt model in era5ToHourly; if era5.pvTarget is finite, apply proportional correction in the calibration year, otherwise leave uncorrected.
%   4 Weight sites by windWeight and pvWeight to obtain system capacity factors; daily energy E = cap·24·daily mean capacity factor.
%   5 Load: weight load-site daily mean temperatures by loadWeight; index l = 1 + aC·max(T − TC, 0) + aH·max(TH − T, 0),
%     then divide by the training-year mean (annual mean load = p.load.mean); if era5.loadFile is nonempty, use that file instead (columns year, day, load).
%   6 Scaling: if rescaleCap is true, scale wind/solar capacity to match the synthetic case's training-year mean wind/solar energy (preserving the energy balance calibrated at the original scale),
%     and write the scaling factors to rep.
%   7 Write CSV and reports (dataDir/haoji_daily.csv, era5_report.csv, fit_report.mat; the latter contains training-year mean capacity factors by month × hour,
%     monthHourW and monthHourS, for Figure F02), then call fitWeatherModel.
%   All calculations are deterministic from cached raw data, so repeated calls with identical parameters agree (allowing parameter checks when resuming).

e = p.weather.era5;
w0 = p.weather;
rawDir = fullfile(e.dataDir, 'raw');
if ~exist(e.dataDir, 'dir')
    mkdir(e.dataDir);
end
yrs = e.years(:)';
allY = [yrs, e.tailYear];
nA = numel(allY);
Y = numel(yrs);
tr = w0.train;
cal = find(allY == e.windCalYear, 1);
fo = struct('vars', {e.vars}, 'rawDir', rawDir, 'pause', e.pause, 'model', e.model, 'timezone', e.timezone, ...
    'url', e.url);
fprintf('Preparing ERA5 data: %d reduction sites, %d load sites, years %d–%d (downloads required on the first run).\n', numel(e.reSites), ...
    numel(e.loadSites), allY(1), allY(end));

% Wind and solar
nS = numel(e.reSites);
cfWh = zeros(24, 365, nA);
cfSh = zeros(24, 365, nA);
alpha = ones(1, nS);
pvScale = ones(1, nS);
siteHours = zeros(nS, 2);
for k = 1:nS
    s = e.reSites(k);
    H = fetchERA5OpenMeteo(s, allY, fo);
    U = zeros(24, 365, nA);
    S = zeros(24, 365, nA);
    for m = 1:nA
        o1 = era5ToHourly(H{m}, s, 'wind', e);
        o2 = era5ToHourly(H{m}, s, 'pv', e);
        U(:, :, m) = o1.U;
        S(:, :, m) = o2.CF;
    end
    if e.windBiasCorrect
        if isempty(cal)
            error('prepareRealData:cal', 'Calibration year %d is outside the downloaded years.', e.windCalYear);
        end
        alpha(k) = calibrateAlpha(U(:, :, cal), s.windTarget / 8760, e);
    end
    tgtS = s.pvTarget;
    if isfinite(tgtS)
        pvScale(k) = tgtS / 8760 / max(mean(reshape(S(:, :, cal), [], 1)), eps);
    end
    Wk = windCF(alpha(k) * U, e);
    Sk = min(1, pvScale(k) * S);
    siteHours(k, :) = [mean(Wk(:)), mean(Sk(:))] * 8760;
    cfWh = cfWh + s.windWeight * Wk;
    cfSh = cfSh + s.pvWeight * Sk;
end
sw = sum([e.reSites.windWeight]);
ss = sum([e.reSites.pvWeight]);
cfWh = cfWh / sw;
cfSh = cfSh / ss;
cfWd = squeeze(mean(cfWh, 1))';          % nA×365
cfSd = squeeze(mean(cfSh, 1))';

% Load
if ~isempty(e.loadFile)
    L = readtable(e.loadFile);
    lraw = zeros(nA, 365);
    for m = 1:nA
        v = L.load(L.year == allY(m));
        if numel(v) < 365
            error('prepareRealData:load', 'The load file contains fewer than 365 days for year %d.', allY(m));
        end
        lraw(m, :) = v(1:365);
    end
else
    Tm = zeros(nA, 365);
    wl = [e.loadSites.weight];
    foT = fo;
    foT.vars = {'temperature_2m'};               % Load sites need only temperature
    for k = 1:numel(e.loadSites)
        s = e.loadSites(k);
        H = fetchERA5OpenMeteo(s, allY, foT);
        for m = 1:nA
            o = era5ToHourly(H{m}, s, 'temp', e);
            Tm(m, :) = Tm(m, :) + wl(k) / sum(wl) * o.Tday;
        end
    end
    lraw = 1 + e.loadCoolCoef * max(Tm - e.loadCoolBase, 0) + e.loadHeatCoef * max(e.loadHeatBase - Tm, 0);
end
lidx = lraw / mean(reshape(lraw(tr, :), [], 1));

% Capacity scaling (match training-year mean wind/solar energy to the synthetic case)
kW = 1;
kS = 1;
if e.rescaleCap
    mW0 = synthMeanCF(w0, 'W');
    mS0 = synthMeanCF(w0, 'S');
    kW = mW0 / mean(reshape(cfWd(tr, :), [], 1));
    kS = mS0 / mean(reshape(cfSd(tr, :), [], 1));
    p.re.capW = round(p.re.capW * kW / 10) * 10;
    p.re.capS = round(p.re.capS * kS / 10) * 10;
end

% Daily energy and CSV
EWa = p.re.capW * 24 * cfWd;
ESa = p.re.capS * 24 * cfSd;
ELa = p.load.mean * 24 * lidx;
csvFile = fullfile(e.dataDir, 'haoji_daily.csv');
yy = repmat(allY(:), 1, 365)';
dd = repmat((1:365)', 1, nA);
T = table(yy(:), dd(:), reshape(EWa', [], 1), reshape(ESa', [], 1), reshape(ELa', [], 1), ...
    'VariableNames', {'year', 'day', 'EW', 'ES', 'EL'});
writetable(T, csvFile, 'Encoding', 'UTF-8');

% Hourly statistics (intraday shapes)
hs.windProfile = mean(reshape(cfWh(:, :, tr), 24, []), 2);
[hs.dayLen, hs.noon] = pvSpread(cfSh(:, :, 1:Y));

% Write back parameters and estimate the weather process
p.weather.source = 'csv';
p.weather.csvFile = csvFile;
p.weather.csvLastIsTail = true;
p.weather.Y = Y;
[p, fit] = fitWeatherModel(p, EWa(1:Y, :), ESa(1:Y, :), ELa(1:Y, :), tr, hs);

% Report
rep = struct('alpha', alpha, 'pvScale', pvScale, 'siteHours', siteHours, 'capScale', [kW, kS], ...
    'capW', p.re.capW, 'capS', p.re.capS, 'fit', fit, 'years', allY, 'csvFile', csvFile);
% Training-year mean capacity factors by month × hour (Figure F02)
mo = month(datetime(2001, 1, 1) + caldays(0:364));
rep.monthHourW = zeros(12, 24);
rep.monthHourS = zeros(12, 24);
for q = 1:12
    rep.monthHourW(q, :) = mean(reshape(cfWh(:, mo == q, tr), 24, []), 2)';
    rep.monthHourS(q, :) = mean(reshape(cfSh(:, mo == q, tr), 24, []), 2)';
end
R = table(allY(:), 8760 * mean(cfWd, 2), 8760 * mean(cfSd, 2), mean(lidx, 2), ...
    'VariableNames', {'year', 'windHours', 'pvHours', 'loadIndex'});
writetable(R, fullfile(e.dataDir, 'era5_report.csv'), 'Encoding', 'UTF-8');
save(fullfile(e.dataDir, 'fit_report.mat'), 'rep');
[~, p.weather.provenanceFile] = writeWeatherProvenance(p, rep);
fprintf(['ERA5 data prepared: wind bias-correction factor alpha = %s; mean training-year full-load hours: wind %.0f h, PV %.0f h; ', ...
    'wind/PV capacity scaled to %d / %d MW; low-renewable regime frequency %.3f, mean duration %.1f d, longest training-year spell %d d.\n'], ...
    mat2str(alpha, 3), 8760 * fit.meanCfW, 8760 * fit.meanCfS, p.re.capW, p.re.capS, fit.freq(2), ...
    fit.meanLowDays, fit.maxLowRunTrain);
end

function a = calibrateAlpha(U, target, e)
% Cut-out wind speed causes nonmonotonicity; search for attainable roots in intervals separated by cut-out breakpoints.
[a,matched] = calibrateWindAlpha(U,target,e);
if ~matched
    error('prepareRealData:alpha', 'Bias correction has no solution: target capacity factor %.3f is unreachable for alpha in [0.3, 3]; check the site or target.', ...
        target);
end
end

function m = synthMeanCF(w, kind)
% Mean capacity factors of the synthetic weather process (stationary-distribution-weighted regime multipliers × seasonal means, ignoring second-order clipping and AR effects)
[V, Dg] = eig(w.P');
[~, k] = min(abs(diag(Dg) - 1));
pis = real(V(:, k));
pis = pis / sum(pis);
if kind == 'W'
    m = w.cfW0 * (w.mW(:)' * pis);
else
    m = w.cfS0 * (w.mS(:)' * pis);
end
end

function [dl, noon] = pvSpread(C)
% Daily effective PV daylight duration and output centroid: time mean μ and variance v weighted by hourly capacity factors;
% for the sinusoidal shape (hourlyProfiles), v = dl²·(1/4 − 2/π²), hence dl = sqrt(v/(1/4 − 2/π²)); record NaN when daily energy is too small (< 0.01·24)
t = (1:24)' - 0.5;
Y = size(C, 3);
dl = NaN(Y, 365);
noon = NaN(Y, 365);
for m = 1:Y
    X = C(:, :, m);
    s = sum(X, 1);
    ok = s > 0.24;
    mu = (t' * X(:, ok)) ./ s(ok);
    v = sum(((t - mu) .^ 2) .* X(:, ok), 1) ./ s(ok);
    dl(m, ok) = sqrt(v / (1 / 4 - 2 / pi ^ 2));
    noon(m, ok) = mu;
end
end

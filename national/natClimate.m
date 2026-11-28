function Cl = natClimate(N, n)
%NATCLIMATE Provincial daily wind/solar capacity factors and load indices (hourly ERA5 reanalysis downloaded through Open-Meteo; run on the user's computer).
%   Cl = natClimate(N, n), where N is the output of natLoadInputs and n is params_national().
%   Download: one request per year per wind/solar representative point (download identical coordinates only once); cache raw data in n.era5.rawDir (filenames are coordinates).
%   After interruption or API limits, reruns download only missing data. Download in year-first order: all points for the calibration year (2019), then successive years,
%   so completed years can be assessed even when only some years are available (at least n.era5.minYears years).
%   Conversion (same era5ToHourly and windCF as the Haoji case):
%     Wind  Weight hourly capacity factors across provincial representative wind points; a province-wide bias-correction factor α_i makes the calibration-year mean capacity factor equal to
%           the province's 2019 wind utilization hours /(1 − wind-curtailment rate)/8760 (omit division by 1 − wind-curtailment rate when curtailAdjust = false);
%     PV  Fixed-tilt model, without bias correction (complete official provincial PV utilization-hour statistics are unavailable);
%     Load  Temperature-response index (n.load) from daily mean temperature at the PV representative point, normalized to mean 1 over all evaluation years; constant 1 when mode = 'flat'.
%   Output Cl: years (ascending), cfW, cfS, load, Tday (nP×Y×365), alpha, target, hoursRaw (uncorrected calibration-year wind hours),
%            windHours, pvHours (evaluation-year averages), complete (whether all configured years are complete), clipped (whether correction missed its target).
%   If the target is unreachable within alpha∈[0.3,3] (ERA5 100 m wind speeds are low in mountainous provinces), do not use a boundary coefficient; instead, scale capacity factors from uncorrected wind speeds (alpha = 1)
%   by s = target/raw mean and cap at 1; set Cl.clipped(i) = true and Cl.cfScale(i) = s, and issue a warning;
%   Cl.cfScale = 1 for other provinces.

e = n.era5;
if ~exist(e.rawDir, 'dir')
    mkdir(e.rawDir);
end
pts = N.pts;
[keys, ia] = unique(pts.key, 'stable');
nK = numel(keys);
yrs = [e.windCalYear, setdiff(e.years(:)', e.windCalYear, 'stable')];
fo = struct('vars', {e.vars}, 'rawDir', e.rawDir, 'pause', e.pause, 'model', e.model, 'timezone', e.timezone, ...
    'url', e.url, 'waits', e.waits, 'maxRetry', e.maxRetry, 'apikey', e.apikey);
have = false(nK, numel(yrs));
for m = 1:numel(yrs)
    for k = 1:nK
        have(k, m) = isfile(fullfile(e.rawDir, sprintf('%s_%d.mat', keys(k), yrs(m))));
    end
end
nMiss = nnz(~have);
if nMiss > 0
    fprintf(['ERA5 downloads: %d representative sites × %d years, %d site-years missing. The free API can download about 250–380 site-years per day; ', ...
        'estimated %.1f–%.1f days (rerun to resume; downloaded data are cached in %s).\n'], nK, numel(yrs), nMiss, nMiss / 380, ...
        nMiss / 250, e.rawDir);
end
stopped = false;
nFail = 0;
maxFail = 4;
if isfield(e, 'maxConsecutiveFail') && ~isempty(e.maxConsecutiveFail)
    maxFail = e.maxConsecutiveFail;
end
for m = 1:numel(yrs)
    for k = 1:nK
        if have(k, m)
            continue;
        end
        site = struct('name', keys(k), 'lat', pts.lat(ia(k)), 'lon', pts.lon(ia(k)));
        try
            fetchERA5OpenMeteo(site, yrs(m), fo);
            have(k, m) = true;
            nFail = 0;
        catch err
            nFail = nFail + 1;
            fprintf('  Skipping %s, year %d (%s).\n', site.name, yrs(m), err.message);
            if nFail >= maxFail
                warning('natClimate:download', ['Downloads paused after %d consecutive site-year failures. Downloaded data are retained; rerun main later ', ...
                    'to resume. This assessment uses the currently complete years.'], nFail);
                stopped = true;
                break;
            end
        end
    end
    if stopped
        break;
    end
end
okY = all(have, 1);
if ~okY(1)
    error('natClimate:calYear', 'Calibration year %d is incomplete, so bias correction cannot run; rerun later to resume downloads.', yrs(1));
end
yOK = sort(yrs(okY));
if numel(yOK) < e.minYears
    error('natClimate:years', 'Only %d years are complete (at least %d required); rerun later to resume downloads.', numel(yOK), e.minYears);
end
Y = numel(yOK);
cal = find(yOK == e.windCalYear, 1);

% Convert point by point (each point only once).
U = cell(nK, 1);
PV = cell(nK, 1);
TT = cell(nK, 1);
for k = 1:nK
    site = struct('name', keys(k), 'lat', pts.lat(ia(k)), 'lon', pts.lon(ia(k)));
    H = fetchERA5OpenMeteo(site, yOK, fo);           % All cached; read only.
    U{k} = zeros(24, 365, Y);
    PV{k} = zeros(24, 365, Y);
    TT{k} = zeros(Y, 365);
    for m = 1:Y
        o = era5ToHourly(H{m}, site, 'wind', e);
        U{k}(:, :, m) = o.U;
        o = era5ToHourly(H{m}, site, 'pv', e);
        PV{k}(:, :, m) = o.CF;
        o = era5ToHourly(H{m}, site, 'temp', e);
        TT{k}(m, :) = o.Tday;
    end
end
[~, kOf] = ismember(pts.key, keys);

nP = height(N.prov);
Cl.years = yOK;
Cl.cfW = zeros(nP, Y, 365);
Cl.cfS = zeros(nP, Y, 365);
Cl.Tday = zeros(nP, Y, 365);
Cl.load = ones(nP, Y, 365);
Cl.alpha = ones(nP, 1);
Cl.target = zeros(nP, 1);
Cl.hoursRaw = zeros(nP, 1);
Cl.clipped = false(nP, 1);
Cl.cfScale = ones(nP, 1);
for i = 1:nP
    kw = find(pts.provIdx == i & pts.kind == "wind");
    ks = find(pts.provIdx == i & pts.kind == "pv");
    ww = pts.weight(kw) / sum(pts.weight(kw));
    ws = pts.weight(ks) / sum(pts.weight(ks));
    % Wind bias correction
    tgt = N.prov.windHours(i);
    if e.curtailAdjust
        tgt = tgt / (1 - N.prov.windCurt(i) / 100);
    end
    Cl.target(i) = tgt;
    f = @(a) windMix(U, kOf(kw), ww, a, cal, e);
    Cl.hoursRaw(i) = 8760 * mean(reshape(f(1), [], 1));
    uw = cell(numel(kw),1); wwHourly = uw;
    for j = 1:numel(kw)
        uk = U{kOf(kw(j))}(:,:,cal);
        uw{j} = uk(:); wwHourly{j} = repmat(ww(j)/numel(uk),numel(uk),1);
    end
    [Cl.alpha(i),matched] = calibrateWindAlpha(vertcat(uw{:}),tgt/8760,e,vertcat(wwHourly{:}));
    if ~matched && isfield(e, 'windDonor')
        % Use representative wind points from neighboring provinces.
        jd = find(strcmp(string(e.windDonor.prov), string(N.prov.name(i))), 1);
        if ~isempty(jd)
            iDon = find(strcmp(string(N.prov.name), string(e.windDonor.donor{jd})), 1);
            kd = find(pts.provIdx == iDon & pts.kind == "wind");
            if ~isempty(kd)
                kw = kd;
                ww = pts.weight(kw) / sum(pts.weight(kw));
                uw = cell(numel(kw),1); wwHourly = uw;
                for j = 1:numel(kw)
                    uk = U{kOf(kw(j))}(:,:,cal);
                    uw{j} = uk(:); wwHourly{j} = repmat(ww(j)/numel(uk),numel(uk),1);
                end
                [Cl.alpha(i),matched] = calibrateWindAlpha(vertcat(uw{:}),tgt/8760,e,vertcat(wwHourly{:}));
                fprintf('%s: wind correction is unreachable at the local representative site; using the wind site from %s, correction factor %.2f (%s).\n', char(string(N.prov.name(i))), ...
                    e.windDonor.donor{jd}, Cl.alpha(i), string(matched));
            end
        end
    end
    Cl.clipped(i) = ~matched;
    if ~matched
        Cl.alpha(i) = 1;
        raw = Cl.hoursRaw(i) / 8760;
        Cl.cfScale(i) = tgt / 8760 / max(raw, eps);
        warning('natClimate:alpha', ['%s: target wind full-load hours %.0f h are unreachable for alpha in [0.3,3] (uncorrected %.0f h); ', ...
            'scaling the uncorrected capacity factor by %.2f and clipping at 1 instead.'], N.prov.name(i), tgt, Cl.hoursRaw(i), Cl.cfScale(i));
    end
    cw = zeros(24, 365, Y);
    for j = 1:numel(kw)
        cw = cw + ww(j) * windCF(Cl.alpha(i) * U{kOf(kw(j))}, e);
    end
    if Cl.cfScale(i) ~= 1
        cw = min(1, Cl.cfScale(i) * cw);
    end
    cs = zeros(24, 365, Y);
    td = zeros(Y, 365);
    for j = 1:numel(ks)
        cs = cs + ws(j) * PV{kOf(ks(j))};
        td = td + ws(j) * TT{kOf(ks(j))};
    end
    Cl.cfW(i, :, :) = reshape(squeeze(mean(cw, 1))', 1, Y, 365);
    Cl.cfS(i, :, :) = reshape(squeeze(mean(cs, 1))', 1, Y, 365);
    Cl.Tday(i, :, :) = reshape(td, 1, Y, 365);
    if strcmpi(n.load.mode, 'temp')
        l = 1 + n.load.coolCoef * max(td - n.load.coolBase, 0) + n.load.heatCoef * max(n.load.heatBase - td, 0);
        Cl.load(i, :, :) = reshape(l / mean(l(:)), 1, Y, 365);
    end
end
Cl.windHours = 8760 * mean(reshape(Cl.cfW, nP, []), 2);
Cl.pvHours = 8760 * mean(reshape(Cl.cfS, nP, []), 2);
Cl.complete = all(okY) && Y == numel(e.years);
if ~exist(n.outDir, 'dir')
    mkdir(n.outDir);
end
save(fullfile(n.outDir, 'climate.mat'), 'Cl');
fprintf('ERA5 provincial capacity factors: %d–%d (%d years%s); wind alpha: median %.2f, range %.2f–%.2f.\n', yOK(1), yOK(end), Y, ...
    ternary(Cl.complete, ', all complete', ', downloads incomplete; results are preliminary'), median(Cl.alpha), min(Cl.alpha), max(Cl.alpha));
end

function c = windMix(U, kIdx, w, a, m, e)
% Weighted hourly capacity factors across representative wind points in the province (year m, 24×365)
c = zeros(24, 365);
for j = 1:numel(kIdx)
    c = c + w(j) * windCF(a * U{kIdx(j)}(:, :, m), e);
end
end

function s = ternary(c, a, b)
if c
    s = a;
else
    s = b;
end
end

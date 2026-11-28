function [p, rep] = fitWeatherModel(p, EW, ES, EL, train, hs)
%FITWEATHERMODEL Estimate weather-process parameters from measured daily energy and write them to p.weather.
%   [p, rep] = fitWeatherModel(p, EW, ES, EL, train, hs)
%   EW, ES, EL  Y×365 daily energy (MWh), identical to values written to CSV; train contains training-year indices.
%   hs          Optional hourly statistics (from prepareRealData): windProfile (24×1 mean hourly wind capacity factors over training years),
%               dayLen (Y×365 effective PV daylight duration, h; NaN on zero-output days), noon (Y×365 PV output centroid time, h).
%   Estimates (model exactly matches genWeatherYears/weatherEnergies/forecaster):
%     Seasonal term   cf(doy) = a0 + A·cos(2π(doy − peak)/365) (one harmonic each for wind and solar, least squares);
%              load lf(doy) = 1 + A1·cos(2π(doy − p1)/365) + A2·cos(4π(doy − p2)/365);
%     Weather regime  classifyRegime (thresholds regLow, regHigh); estimate transition matrix P from within-training-year adjacent-day frequencies;
%     Regime multiplier mW(r) = Σ_{reg=r} cfW / Σ_{reg=r} cfW(doy) (ratio-of-sums estimate), likewise for mS;
%     AR(1)    e = cf/(cf(doy)·m(reg)) − 1, φ = Σ e_t·e_{t−1}/Σ e_{t−1}² (within years), σ = residual standard deviation; likewise for load eL = lx/lf − 1;
%     Ceiling     cfWmax = cfSmax = 1 (physical limit; measured data are not clipped on input, ensuring readWeatherCSV and weatherEnergies are inverses);
%     Intraday shape  Wind 1 + a·cos(2π(t − t0)/24) estimated from the first harmonic of the mean hourly profile; effective PV daylight duration
%              dl(doy) = d0 + dA·cos(2π(doy − 172)/365) and output centroid solarNoon estimated from second moments of daily profiles.
%   Output rep: estimates and diagnostics (regime frequencies, mean low-wind/solar duration, longest consecutive low-wind/solar spell in training years, etc.).

w = p.weather;
tr = train(:)';
doy = 1:365;
cfW = EW(tr, :) / (p.re.capW * 24);
cfS = ES(tr, :) / (p.re.capS * 24);
lx = EL(tr, :) / (p.load.mean * 24);
% 1 Seasonal harmonics
[w.cfW0, w.cfWamp, w.cfWpeak] = harmonic1(cfW, doy);
[w.cfS0, w.cfSamp, w.cfSpeak] = harmonic1(cfS, doy);
[l0, w.lAmp1, w.lPeak1, w.lAmp2, w.lPeak2] = harmonic2(lx, doy);
w.cfWmax = 1;
w.cfSmax = 1;
p.weather = w;
% 2 Weather regimes and transition matrix
reg = classifyRegime(EW(tr, :), ES(tr, :), repmat(doy, numel(tr), 1), p);
cnt = zeros(3);
for k = 1:numel(tr)
    r = reg(k, :);
    cnt = cnt + accumarray([r(1:end - 1)', r(2:end)'], 1, [3, 3]);
end
P = cnt ./ max(sum(cnt, 2), 1);
for r = 1:3
    if sum(cnt(r, :)) == 0
        P(r, :) = [1, 0, 0];
        warning('fitWeatherModel:emptyRegime', 'No days in regime %d occur in the training years; this transition row returns to the normal regime.', r);
    end
end
w.P = P;
w.pLow = P(1, 2);
w.pSur = P(1, 3);
w.qLow = P(2, 2);
w.qSur = P(3, 3);
% 3 Regime multipliers
cfWs = w.cfW0 + w.cfWamp * cos(2 * pi * (doy - w.cfWpeak) / 365);
cfSs = w.cfS0 + w.cfSamp * cos(2 * pi * (doy - w.cfSpeak) / 365);
CWs = repmat(cfWs, numel(tr), 1);
CSs = repmat(cfSs, numel(tr), 1);
mW = ones(1, 3);
mS = ones(1, 3);
for r = 1:3
    s = reg == r;
    if any(s(:))
        mW(r) = sum(cfW(s)) / sum(CWs(s));
        mS(r) = sum(cfS(s)) / sum(CSs(s));
    end
end
w.mW = mW;
w.mS = mS;
% 4 AR(1) residuals
eW = cfW ./ (CWs .* mW(reg)) - 1;
eS = cfS ./ (CSs .* mS(reg)) - 1;
lf = 1 + w.lAmp1 * cos(2 * pi * (doy - w.lPeak1) / 365) + w.lAmp2 * cos(4 * pi * (doy - w.lPeak2) / 365);
eL = lx ./ repmat(lf, numel(tr), 1) - 1;
[w.phiW, w.sigW] = ar1(eW);
[w.phiS, w.sigS] = ar1(eS);
[w.phiL, w.sigL] = ar1(eL);
% 5 Intraday shapes
if nargin >= 6 && ~isempty(hs)
    if isfield(hs, 'windProfile') && ~isempty(hs.windProfile)
        t = (1:24)' - 0.5;
        y = hs.windProfile(:) / mean(hs.windProfile) - 1;
        X = [cos(2 * pi * t / 24), sin(2 * pi * t / 24)];
        b = X \ y;
        w.shapeWAmp = hypot(b(1), b(2));
        w.shapeWPeak = mod(atan2(b(2), b(1)) * 24 / (2 * pi), 24);
    end
    if isfield(hs, 'dayLen') && ~isempty(hs.dayLen)
        dl = hs.dayLen(tr, :);
        nn = hs.noon(tr, :);
        D = repmat(doy, numel(tr), 1);
        ok = isfinite(dl) & isfinite(nn);
        fitDays = D(ok); fitLength = dl(ok);
        X = [ones(nnz(ok), 1), cos(2 * pi * (fitDays(:) - 172) / 365)];
        b = X \ fitLength(:);
        w.dayLen0 = b(1);
        w.dayLenAmp = b(2);
        w.solarNoon = mean(nn(ok));
    end
end
p.weather = w;
% Diagnostics
lowRun = 0;
for k = 1:numel(tr)
    lowRun = max(lowRun, maxRun(reg(k, :) == 2));
end
freq = arrayfun(@(r) mean(reg(:) == r), 1:3);
rep = struct('P', P, 'counts', cnt, 'freq', freq, 'mW', mW, 'mS', mS, ...
    'phi', [w.phiW, w.phiS, w.phiL], 'sig', [w.sigW, w.sigS, w.sigL], ...
    'cfW', [w.cfW0, w.cfWamp, w.cfWpeak], 'cfS', [w.cfS0, w.cfSamp, w.cfSpeak], ...
    'load', [l0, w.lAmp1, w.lPeak1, w.lAmp2, w.lPeak2], 'meanLowDays', 1 / max(1 - P(2, 2), eps), ...
    'maxLowRunTrain', lowRun, 'meanCfW', mean(cfW(:)), 'meanCfS', mean(cfS(:)), 'train', tr);
end

function [a0, A, pk] = harmonic1(Y, doy)
% Fit the first harmonic by least squares after averaging each calendar day over training years (365 equally weighted days per year, equivalent to least squares on stacked daily data)
y = mean(Y, 1)';
th = 2 * pi * doy(:) / 365;
b = [ones(365, 1), cos(th), sin(th)] \ y;
a0 = b(1);
A = hypot(b(2), b(3));
pk = mod(atan2(b(3), b(2)) * 365 / (2 * pi), 365);
end

function [a0, A1, p1, A2, p2] = harmonic2(Y, doy)
y = mean(Y, 1)';
th = 2 * pi * doy(:) / 365;
b = [ones(365, 1), cos(th), sin(th), cos(2 * th), sin(2 * th)] \ y;
a0 = b(1);
A1 = hypot(b(2), b(3)) / a0;
p1 = mod(atan2(b(3), b(2)) * 365 / (2 * pi), 365);
A2 = hypot(b(4), b(5)) / a0;
p2 = mod(atan2(b(5), b(4)), 2 * pi) * 365 / (4 * pi);
end

function [phi, sig] = ar1(E)
% Within-year AR(1): φ = Σ e_t·e_{t−1}/Σ e_{t−1}², clipped to [0, 0.99]; σ is residual standard deviation
x0 = E(:, 1:end - 1);
x1 = E(:, 2:end);
phi = min(0.99, max(0, sum(x0(:) .* x1(:)) / max(sum(x0(:) .^ 2), eps)));
res = x1 - phi * x0;
sig = std(res(:), 1);
end

function m = maxRun(b)
m = 0;
c = 0;
for k = 1:numel(b)
    if b(k)
        c = c + 1;
        m = max(m, c);
    else
        c = 0;
    end
end
end

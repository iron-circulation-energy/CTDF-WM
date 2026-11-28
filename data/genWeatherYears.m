function W = genWeatherYears(p, seed)
%GENWEATHERYEARS Generate Y synthetic weather years.
%   Daily process: seasonal mean + AR(1) + three-state Markov switching (1 normal, 2 low wind/solar, 3 surplus):
%       reg_d ~ P(reg_{d−1}, :), eW_d = φW·eW_{d−1} + σW·ε, similarly for eS and eL;
%       weatherEnergies gives daily energy; hourlyProfiles gives hourly curves (typical daily shape × daily energy).
%   Low-wind/solar duration is geometric: P(D = d) = (1 − q)·q^(d−1), P(D > d) = q^d, d ≥ 1, q = p.weather.qLow.
%   Each year has 365 + tailDays days; tail days are used only for forecasts, scenario windows, and segment extraction; statistics use only the first 365 days.
%   Years use independent random streams (seed seed·1000 + y), with initial states drawn from the stationary distribution.
%   If p.weather.source = 'csv', call readWeatherCSV instead.
%
%   Output: W is a 1×Y struct array with fields reg, eW, eS, eL, doy, EW, ES, EL (1×N), carbon, h2, year, N.

w = p.weather;
if strcmpi(w.source, 'csv')
    W = readWeatherCSV(w.csvFile, p);
    return;
end
if nargin < 2 || isempty(seed)
    seed = p.seed;
end
N = w.daysPerYear + w.tailDays;
% Markov-chain stationary distribution
[V, Dg] = eig(w.P');
[~, k] = min(abs(diag(Dg) - 1));
piStat = real(V(:, k));
piStat = piStat / sum(piStat);
cp = cumsum(w.P, 2);
cp(:, end) = 1;

W = repmat(struct('reg', [], 'eW', [], 'eS', [], 'eL', [], 'doy', [], 'EW', [], 'ES', [], 'EL', [], ...
    'carbon', [], 'h2', [], 'year', [], 'N', []), 1, w.Y);
for y = 1:w.Y
    rs = RandStream('twister', 'Seed', seed * 1000 + y);
    reg = zeros(1, N);
    eW = zeros(1, N);
    eS = zeros(1, N);
    eL = zeros(1, N);
    r0 = find(rand(rs) <= cumsum(piStat), 1, 'first');
    w0 = w.sigW / sqrt(1 - w.phiW ^ 2) * randn(rs);
    s0 = w.sigS / sqrt(1 - w.phiS ^ 2) * randn(rs);
    l0 = w.sigL / sqrt(1 - w.phiL ^ 2) * randn(rs);
    for d = 1:N
        r0 = 1 + sum(rand(rs) > cp(r0, :));
        w0 = w.phiW * w0 + w.sigW * randn(rs);
        s0 = w.phiS * s0 + w.sigS * randn(rs);
        l0 = w.phiL * l0 + w.sigL * randn(rs);
        reg(d) = r0;
        eW(d) = w0;
        eS(d) = s0;
        eL(d) = l0;
    end
    doy = mod((1:N) - 1, 365) + 1;
    [EW, ES, EL] = weatherEnergies(reg, eW, eS, eL, doy, p);
    W(y).reg = reg;
    W(y).eW = eW;
    W(y).eS = eS;
    W(y).eL = eL;
    W(y).doy = doy;
    W(y).EW = EW;
    W(y).ES = ES;
    W(y).EL = EL;
    W(y).carbon = w.carbonRange(1) + diff(w.carbonRange) * rand(rs);
    W(y).h2 = w.h2Range(1) + diff(w.h2Range) * rand(rs);
    W(y).year = y;
    W(y).N = N;
end
end

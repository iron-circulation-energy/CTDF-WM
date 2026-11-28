function F = forecaster(seg, p)
%FORECASTER Shared forecaster: daily-energy forecasts and derived quantities for each day k in a segment at lead times d = 0..Hmax.
%   All methods (M0—M4) use the same forecasts for equal information access. Column 0 is the actual current-day value (day-ahead forecast assumed accurate).
%   Forecast mode p.forecast.mode:
%     'conditional'  Markov conditional point forecast: regime distribution e_reg·P^d, AR residual φ^d·e, and seasonal terms evaluated for the target day.
%                    Forecasts depend only on the current latent state, ensuring a Markov state vector consistent with ground-truth successor measures (default).
%     'noisyTruth'   Multiplicative error: truth × (1 + σ_d·u_{k,d}), σ_d = σ0 + growth·(d − 1),
%                    with u_{k,d} following AR(1) across issue days k (coefficient rho); fall back to conditional forecasts beyond the segment end.
%     'oracle'       Perfect foresight (diagnostics only).
%
%   Input seg: reg, eW, eS, eL, doy, EW, ES, EL (1×N), carbon, h2; optional year, d0.
%   Output F: EW, ES, EL, must, may, absorb, peakMust, peakMay, all N×(Hmax+1).

w = p.weather;
Hm = p.forecast.Hmax;
N = numel(seg.EW);
EWf = zeros(N, Hm + 1);
ESf = zeros(N, Hm + 1);
ELf = zeros(N, Hm + 1);
EWf(:, 1) = seg.EW(:);
ESf(:, 1) = seg.ES(:);
ELf(:, 1) = seg.EL(:);
reg = seg.reg(:);
eW = seg.eW(:);
eS = seg.eS(:);
eL = seg.eL(:);
doy = seg.doy(:);

% Conditional point forecast
Pd = eye(3);
for d = 1:Hm
    Pd = Pd * w.P;
    mWbar = Pd * w.mW(:);
    mSbar = Pd * w.mS(:);
    doyT = mod(doy - 1 + d, 365) + 1;
    cfW = w.cfW0 + w.cfWamp * cos(2 * pi * (doyT - w.cfWpeak) / 365);
    cfS = w.cfS0 + w.cfSamp * cos(2 * pi * (doyT - w.cfSpeak) / 365);
    lf = 1 + w.lAmp1 * cos(2 * pi * (doyT - w.lPeak1) / 365) + w.lAmp2 * cos(4 * pi * (doyT - w.lPeak2) / 365);
    EWf(:, d + 1) = p.re.capW * 24 * min(w.cfWmax, cfW .* mWbar(reg) .* max(0, 1 + w.phiW ^ d * eW));
    ESf(:, d + 1) = p.re.capS * 24 * min(w.cfSmax, cfS .* mSbar(reg) .* max(0, 1 + w.phiS ^ d * eS));
    ELf(:, d + 1) = p.load.mean * 24 * lf .* (1 + w.phiL ^ d * eL);
end

mode = lower(p.forecast.mode);
if ~strcmp(mode, 'conditional')
    if isfield(seg, 'year') && isfield(seg, 'd0')
        rs = RandStream('twister', 'Seed', 7919 * seg.year + seg.d0);
    else
        rs = RandStream('twister', 'Seed', 7919);
    end
    uW = zeros(1, Hm);
    uS = zeros(1, Hm);
    uL = zeros(1, Hm);
    rho = p.forecast.rho;
    for k = 1:N
        if strcmp(mode, 'noisytruth')
            uW = rho * uW + sqrt(1 - rho ^ 2) * randn(rs, 1, Hm);
            uS = rho * uS + sqrt(1 - rho ^ 2) * randn(rs, 1, Hm);
            uL = rho * uL + sqrt(1 - rho ^ 2) * randn(rs, 1, Hm);
        end
        for d = 1:Hm
            if k + d <= N
                switch mode
                    case 'noisytruth'
                        sd = p.forecast.sigma0 + p.forecast.growth * (d - 1);
                        EWf(k, d + 1) = seg.EW(k + d) * max(0, 1 + sd * uW(d));
                        ESf(k, d + 1) = seg.ES(k + d) * max(0, 1 + sd * uS(d));
                        ELf(k, d + 1) = seg.EL(k + d) * max(0, 1 + 0.3 * sd * uL(d));
                    case 'oracle'
                        EWf(k, d + 1) = seg.EW(k + d);
                        ESf(k, d + 1) = seg.ES(k + d);
                        ELf(k, d + 1) = seg.EL(k + d);
                    otherwise
                        error('forecaster:mode', 'Unknown forecast mode %s.', p.forecast.mode);
                end
            end
        end
    end
end

% Derived quantities (flatten to compute hourly profiles in batches)
doyAll = mod(doy - 1 + (0:Hm), 365) + 1;                 % N×(Hm+1)
[RE, D] = hourlyProfiles(EWf(:)', ESf(:)', ELf(:)', doyAll(:)', w);
dv = dailyDerived(RE, D, p);
F.EW = EWf;
F.ES = ESf;
F.EL = ELf;
F.must = reshape(dv.must, N, Hm + 1);
F.may = reshape(dv.may, N, Hm + 1);
F.absorb = reshape(dv.absorb, N, Hm + 1);
F.peakMust = reshape(dv.peakMust, N, Hm + 1);
F.peakMay = reshape(dv.peakMay, N, Hm + 1);
end

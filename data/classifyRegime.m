function reg = classifyRegime(EW, ES, doy, p)
%CLASSIFYREGIME Classify weather regimes from measured daily energy (1 normal, 2 low wind/solar, 3 surplus).
%   Ratio r = (EW + ES)/(capW·24·cfW(doy) + capS·24·cfS(doy)), where cfW and cfS are seasonal baselines (first harmonics in p.weather);
%   r < p.weather.regLow means low wind/solar, r > p.weather.regHigh means surplus, otherwise normal.
%   Shared by readWeatherCSV (reading) and fitWeatherModel (estimating transition matrices and regime multipliers) for consistent definitions.

w = p.weather;
cfW = w.cfW0 + w.cfWamp * cos(2 * pi * (doy - w.cfWpeak) / 365);
cfS = w.cfS0 + w.cfSamp * cos(2 * pi * (doy - w.cfSpeak) / 365);
ratio = (EW + ES) ./ (p.re.capW * 24 * cfW + p.re.capS * 24 * cfS);
reg = ones(size(ratio));
reg(ratio < w.regLow) = 2;
reg(ratio > w.regHigh) = 3;
end

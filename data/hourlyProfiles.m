function [RE, D, shS] = hourlyProfiles(EW, ES, EL, doy, w)
%HOURLYPROFILES Generate hourly wind/solar generation and load from daily energy and day of year (typical daily shape × daily energy).
%   Inputs: EW, ES, EL are 1×N daily energy (MWh); doy is 1×N day of year (1..365); w = p.weather.
%   Outputs: RE, D are 24×N (MW; Δt = 1 h, so hourly energy numerically equals power); shS is a 24×N PV shape.
%   Wind shape: 1 + a·cos(2π(t − t0)/24); PV shape: a sine profile centered on solarNoon with seasonally varying daylight duration;
%   load shape: daytime rise, nighttime decline, and evening peak superposed. Normalize each shape by column to conserve daily energy.

EW = reshape(EW, 1, []);
ES = reshape(ES, 1, []);
EL = reshape(EL, 1, []);
doy = reshape(doy, 1, []);
t = (1:24)' - 0.5;

shW = 1 + w.shapeWAmp * cos(2 * pi * (t - w.shapeWPeak) / 24);
shW = shW / sum(shW);

dl = w.dayLen0 + w.dayLenAmp * cos(2 * pi * (doy - 172) / 365);   % 1×N daylight duration
noon = 12;
if isfield(w, 'solarNoon')
    noon = w.solarNoon;                                          % Generation centroid time (Beijing time; estimated by fitWeatherModel for observed data)
end
sr = noon - dl / 2;                                              % 1×N sunrise time
shS = max(0, sin(pi * (t - sr) ./ dl));                          % 24×N
shS = shS ./ max(sum(shS, 1), eps);

shL = 1 + w.loadDayAmp * sin(pi * (t - 7) / 14) .* (t >= 7 & t <= 21) ...
    - w.loadNightDip * (t <= 6) ...
    + w.loadEveAmp * exp(-((t - w.loadEvePeak) / w.loadEveWidth) .^ 2);
shL = shL / sum(shL);

RE = shW * EW + shS .* ES;
D = shL * EL;
end

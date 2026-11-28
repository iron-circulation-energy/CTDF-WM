function out = era5ToHourly(T, site, kind, cfg)
%ERA5TOHOURLY Convert hourly ERA5 data for one site-year into a 24×365 generation or temperature matrix.
%   out = era5ToHourly(T, site, kind, cfg)
%   T     One-year hourly table returned by fetchERA5OpenMeteo (Beijing time).
%   site  Struct: lat, lon (degrees).
%   kind  'wind': output out.U, air-density-corrected 100 m equivalent wind speed (m/s); calculate generation with windCF(α·U, cfg),
%                 where α is the bias-correction coefficient (see prepareRealData);
%         'pv': output out.CF, hourly capacity factors for fixed-tilt, south-facing PV (without bias correction);
%         'temp': output out.Tday, 1×365 daily mean 2 m temperature (°C), used for load temperature response.
%   cfg   p.weather.era5 (see the haoji case in params_default for fields).
%
%   Calendar: remove February 29 in leap years; each year has 365 days, consistent with model day of year doy = 1..365.
%   Time alignment: Open-Meteo radiation is averaged over the preceding hour, so timestamp s represents [s − 1, s]; first shift the entire series one hour earlier so matrix row h
%   represents the Beijing-time interval [h − 1, h] (consistent with t = h − 0.5 in hourlyProfiles). Wind speed, temperature, and pressure are instantaneous and are not shifted
%   (offset by 0.5 h from the interval midpoint, with no effect on daily energy).
%   Wind: ρ = p_s/(R_d·T), U = v_100·(ρ/1.225)^(1/3) (equal-power-density conversion to standard air density, at which the power curve is defined).
%   PV: approximate solar position using Cooper declination and a Spencer-type equation of time; use the isotropic-sky model for tilted-plane irradiance,
%         POA = B_h·R_b + D_h·(1 + cos β)/2 + G_h·ρ_g·(1 − cos β)/2, R_b = max(cos θ, 0)/cos Z (set to 0 when solar elevation < 5°);
%         cell temperature T_c = T_a + POA/800·(NOCT − 20); CF = PR·POA/1000·(1 + γ·(T_c − 25)), clipped to [0, 1].

t = T.time;
switch lower(kind)
    case 'wind'
        v = T.wind_speed_100m;
        rho = T.surface_pressure * 100 ./ (287.05 * (T.temperature_2m + 273.15));
        x = v .* (rho / 1.225) .^ (1 / 3);
    case 'pv'
        x = [shiftRad(T.shortwave_radiation), shiftRad(T.direct_radiation), shiftRad(T.diffuse_radiation), ...
            T.temperature_2m];
    case 'temp'
        x = T.temperature_2m;
    otherwise
        error('era5ToHourly:kind', 'Unknown type %s.', kind);
end
keep = ~(month(t) == 2 & day(t) == 29);
x = x(keep, :);
if size(x, 1) ~= 8760
    error('era5ToHourly:length', 'Hourly data length is %d (expected 8760 after removing February 29); check that the downloaded year is complete.', size(x, 1));
end
switch lower(kind)
    case 'wind'
        out.U = reshape(x, 24, 365);
    case 'temp'
        out.Tday = mean(reshape(x, 24, 365), 1);
    case 'pv'
        G = reshape(x(:, 1), 24, 365);
        B = reshape(x(:, 2), 24, 365);
        D = reshape(x(:, 3), 24, 365);
        Ta = reshape(x(:, 4), 24, 365);
        beta = pvTiltDeg(site.lat, cfg);
        [cosZ, cosTh] = solarGeometry(site.lat, site.lon, beta);
        Rb = zeros(size(cosZ));
        up = cosZ > sind(5);
        Rb(up) = max(cosTh(up), 0) ./ cosZ(up);
        poa = B .* Rb + D * (1 + cosd(beta)) / 2 + G * cfg.pvAlbedo * (1 - cosd(beta)) / 2;
        Tc = Ta + poa / 800 * (cfg.pvNOCT - 20);
        out.CF = min(1, max(0, cfg.pvPR * poa / 1000 .* (1 + cfg.pvGamma * (Tc - 25))));
end
end

function beta = pvTiltDeg(lat, cfg)
% Fixed tilt (°): use cfg.pvTilt directly if numeric; if NaN, use the Northern Hemisphere optimal-tilt fit of Jacobson & Jadhav (2018, Solar Energy 169:55–66),
% β = 1.3793 + φ·(1.2011 + φ·(−0.014404 + φ·0.000080509)) ([to verify] check coefficients against the original article)
if isfinite(cfg.pvTilt)
    beta = cfg.pvTilt;
else
    beta = 1.3793 + lat * (1.2011 + lat * (-0.014404 + lat * 0.000080509));
end
end

function v = shiftRad(v)
% Shift preceding-hour averages one hour earlier: v(k) becomes the mean over [s_k, s_k + 1] (the year's final hour is nighttime, so retain its original value)
v = [v(2:end); v(end)];
end

function [cosZ, cosTh] = solarGeometry(lat, lon, beta)
% 24×365 cosines of solar zenith angle and incidence angle on a south-facing tilted plane (Beijing-time interval midpoint h − 0.5; UTC+8 standard meridian 120°E)
h = (1:24)' - 0.5;
n = 1:365;
dec = 23.45 * sind(360 * (284 + n) / 365);                   % Declination (Cooper)
Bd = 360 * (n - 81) / 364;
eot = 9.87 * sind(2 * Bd) - 7.53 * cosd(Bd) - 1.5 * sind(Bd);  % Equation of time (min)
ts = h + (lon - 120) / 15 + eot / 60;                        % Apparent solar time (h), 24×365
w = 15 * (ts - 12);                                          % Hour angle (°)
cosZ = sind(lat) * sind(dec) + cosd(lat) * cosd(dec) .* cosd(w);
cosTh = sind(lat - beta) * sind(dec) + cosd(lat - beta) * cosd(dec) .* cosd(w);
end

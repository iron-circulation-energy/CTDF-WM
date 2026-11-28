function cf = windCF(U, cfg)
%WINDCF Generic normalized wind-turbine power curve (standard air density 1.225 kg/m³).
%   cf = windCF(U, cfg): U is equivalent wind speed (m/s, already density- and bias-corrected),
%     U < v_in or U ≥ v_out: 0; v_in ≤ U < v_r: (U³ − v_in³)/(v_r³ − v_in³); v_r ≤ U < v_out: 1;
%   then multiply by (1 − cfg.windLoss) (wake, availability, and in-farm electrical losses).
%   For cfg.windVin, windVr, windVout, windLoss, see params_default (haoji case, [to verify], typical multi-megawatt onshore turbine values).
%   Note: the cubic approximation is a generic power curve commonly used in energy-systems research; prepareRealData bias correction aligns annual generation with official utilization hours,
%   so curve shape affects only the interday distribution, not annual energy in the calibration year.

cf = zeros(size(U));
m = U >= cfg.windVin & U < cfg.windVr;
cf(m) = (U(m) .^ 3 - cfg.windVin ^ 3) / (cfg.windVr ^ 3 - cfg.windVin ^ 3);
cf(U >= cfg.windVr & U < cfg.windVout) = 1;
cf = cf * (1 - cfg.windLoss);
end

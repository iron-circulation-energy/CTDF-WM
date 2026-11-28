function Emin = plantMinEnergy(p, pLast)
%PLANTMINENERGY Minimum full-day generation when committed (MWh), accounting for minimum output and downward ramping from the previous day's final-hour output:
%   pLast > 0：Emin = Σ_{t=1}^{24} max(p̲, pLast − t·R)；pLast = 0：Emin = 24·p̲。
%   used for action feasibility (environment step 2) and unit commitment (policy).

pmin = p.plant.pmin(:);
R = p.plant.ramp(:);
pLast = pLast(:);
t = 1:24;
Emin = sum(max(pmin, pLast - R .* t), 2);
Emin(pLast <= 0) = 24 * pmin(pLast <= 0);
end

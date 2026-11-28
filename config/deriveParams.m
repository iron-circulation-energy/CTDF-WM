function p = deriveParams(p)
%DERIVEPARAMS Compute derived parameters from base parameters (called at the end of params_default; call again after changing base parameters for E6 sensitivity or E7 scaling).
%   Plants: full-output daily iron burn b^full_i = p̄_i·24 / (η^st_i·h_Fe) (t/d);
%         iron-bin capacity capFe = capFeDays·b^full, oxide-bin capacity capOx = capOxDays·b^full, safety iron inventory I̲^Fe = safetyDays·b^full;
%   Reduction stations: specific reduction electricity consumption e^red_j = h_Fe·κ_j/η^el_j + ε_j (MWh/t), reduction capacity ρ̄_j = p̄^red_j·24 / e^red_j (t/d);
%         iron-bin capacity capFe = capFeDays·ρ̄, oxide-bin capacity capOx = capOxDays·ρ̄, safety oxide inventory S̲^Ox = safetyDays·ρ̄.

dailyFull = p.plant.pmax(:) * 24 ./ (p.plant.etaSt(:) * p.iron.hFe);
p.plant.dailyFull = dailyFull;
p.plant.capFe = p.plant.capFeDays * dailyFull;
p.plant.capOx = p.plant.capOxDays * dailyFull;
p.plant.safetyFe = p.plant.safetyDays * dailyFull;
eRed = p.iron.hFe * p.station.kappa(:) ./ p.station.etaEl(:) + p.station.epsAux(:);
p.station.eRedNom = eRed;
p.station.rhoMax = p.station.pRedMax(:) * 24 ./ eRed;
p.station.capFe = p.station.capFeDays * p.station.rhoMax;
p.station.capOx = p.station.capOxDays * p.station.rhoMax;
p.station.safetyOx = p.station.safetyDays * p.station.rhoMax;
end

function dv = dailyDerived(RE, D, p)
%DAILYDERIVED Compute daily quantities from hourly wind/solar and load (for forecasts, state features, policies, and statistics).
%   Inputs: RE and D are 24×N (MW). All output struct fields are 1×N:
%     must     Energy plants must supply (deficit beyond backup, capped at total plant capacity), MWh — energy basis for committed discharge b̂
%     may      Energy plants may supply (fully replacing backup), MWh
%     absorb   Surplus energy stations can absorb (capped at total reduction power), MWh — energy basis for ρ̂
%     peakMust Maximum hourly deficit beyond backup, MW (for unit commitment)
%     peakMay  Maximum hourly deficit, MW
%     capShed  Lower bound on unserved load due to inadequate capacity, MWh (for calibration checks)

r = D - RE;
Pp = sum(p.plant.pmax);
Pr = sum(p.station.pRedMax);
Pb = p.backup.pmax;
dv.must = sum(min(Pp, max(0, r - Pb)), 1);
dv.may = sum(min(Pp, max(0, r)), 1);
dv.absorb = sum(min(Pr, max(0, -r)), 1);
dv.peakMust = max(max(0, r - Pb), [], 1);
dv.peakMay = max(max(0, r), [], 1);
dv.capShed = sum(max(0, r - Pb - Pp), 1);
end

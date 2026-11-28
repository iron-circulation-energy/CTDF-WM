function [lcos, comp, eta] = natCost(route, svc, pin, n, dist, loopDays, store)
%NATCOST Levelized cost of storage LCOS (CNY/kWh discharged, per 1 MW discharge power), shared by national-assessment routes.
%   [lcos, comp, eta] = natCost(route, svc, pin, n, dist, loopDays, store)
%   route     'fe' (iron powder–oxide: electrolytic hydrogen for reduction + combustion in retrofitted coal plants), 'h2' (electrolysis + hydrogen storage + hydrogen turbine)
%             or 'nh3' (electrolysis + ammonia synthesis + liquid-ammonia tanks + pure-ammonia combustion in retrofitted coal plants)
%   svc       Storage service: D (full-power autonomy days), hOut (discharge utilization hours, h/year), hIn (charging utilization hours, h/year)
%   pin       Charging electricity price (CNY/kWh)
%   n         params_national()
%   dist      Iron-powder/oxide rail distance (km, one way; for 'fe')
%   loopDays  Closed-loop turnover time (d, in-transit inventory; for 'fe')
%   store     Hydrogen storage capacity cost (CNY/kWh_H2; for 'h2')
%   comp      1×4 cost components [input electricity, conversion equipment, storage capacity, transport] (CNY/kWh)
%
%   Iron: e_red = h_Fe(κ/η_el + ε), e_out = η_st·h_Fe, η = e_out/e_red; E_out = h_out, E_in = E_out/η, P_in = E_in/h_in;
%       conversion equipment = electrolyzer c_el·P_in·(κ/η_el)/(κ/η_el + ε) + reduction plant c_red·P_in/(κ/η_el + ε) (annuity + O&M) + retrofit c_retro;
%       storage capacity = inventory (24·D/e_out + annual throughput/365 × turnover days) × iron price × r + storage-bin annuity + per-cycle losses;
%       transport = (base rate 1 + per-km rate × distance) × (1 + m_Ox) × annual throughput (two-part tariff; outbound iron powder + returning oxide, charged by actual mass).
%   Hydrogen: η = η_el·η_GT; conversion equipment = c_el·P_in + c_GT (annuity + O&M); storage capacity = hydrogen storage investment × 24·D/η_GT (kWh_H2).
%   Formulas match the Haoji corridor's three-route comparison (unit test TestNational reproduces its baseline results).

crf = @capitalFactor;
r = n.r;
Eout = svc.hOut;                                    % MWh/year (per MW discharge power)
switch lower(route)
    case 'fe'
        f = n.fe;
        k = f.kappa / f.etaEl + f.eps / f.hFe;
        eRed = f.hFe * k;
        eOut = f.etaSt * f.hFe;
        eta = eOut / eRed;
        Ein = Eout / eta;
        Pin = Ein / svc.hIn;                        % MW
        capSt = (n.fe.capEl * Pin * (f.kappa / f.etaEl) / k + f.capRed * Pin / k) * 1e3;
        capPl = f.capRetro * 1e3;
        thru = Eout / eOut;                         % t/year
        inv = 24 * svc.D / eOut + thru / 365 * loopDays;
        c1 = pin * Ein * 1e3;
        c2 = capSt * (crf(r, f.lifeSt) + n.om) + capPl * (crf(r, f.lifeRetro) + n.om);
        c3 = inv * f.price * r + inv * f.siloPerT * (crf(r, f.lifeSt) + n.om) + f.loss * thru * f.price;
        c4 = (n.rail.base1 + n.rail.perKm * dist) * (1 + f.mOx) * thru;
    case 'h2'
        h = n.h2;
        eta = h.etaEl * h.etaGT;
        Ein = Eout / eta;
        Pin = Ein / svc.hIn;
        c1 = pin * Ein * 1e3;
        c2 = (h.capEl * Pin + h.capGT) * 1e3 * (crf(r, h.life) + n.om);
        c3 = store * 24 * svc.D / h.etaGT * 1e3 * (crf(r, h.lifeStore) + n.om);
        c4 = 0;
    case 'nh3'
        % Green ammonia: electrolysis + ammonia synthesis (including air-separation and compression electricity) + refrigerated atmospheric-pressure liquid-ammonia tanks + pure-ammonia combustion in retrofitted coal plants (reusing the steam-water cycle).
        % Size synthesis equipment for charging power and operate it with charging-power fluctuations (excluding hydrogen buffering and flexible-operation costs, favorable to ammonia).
        h = n.nh3;
        k = h.h2PerNH3 / n.fe.etaEl + h.elSyn;      % MWh_el / MWh_NH3
        eta = h.etaSt / k;
        Ein = Eout / eta;
        Pin = Ein / svc.hIn;                        % MW charging power
        capCh = (n.fe.capEl * Pin * (h.h2PerNH3 / n.fe.etaEl) / k + h.capSyn * Pin / k) * 1e3;
        capPl = h.capRetro * 1e3;
        c1 = pin * Ein * 1e3;
        c2 = capCh * (crf(r, h.life) + n.om) + capPl * (crf(r, n.fe.lifeRetro) + n.om);
        c3 = h.store * 24 * svc.D / h.etaSt * 1e3 * (crf(r, h.lifeStore) + n.om);
        c4 = 0;
    otherwise
        error('natCost:route', 'Unknown route %s.', route);
end
comp = [c1, c2, c3, c4] / (Eout * 1e3);
lcos = sum(comp);
end

function v = capitalFactor(r, life)
if r == 0
    v = 1 ./ life;
else
    v = r ./ (-expm1(-life .* log1p(r)));
end
end

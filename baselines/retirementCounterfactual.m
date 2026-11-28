function res = retirementCounterfactual(ctx, wx, retro, opts)
%RETIREMENTCOUNTERFACTUAL Counterfactual comparison of retrofit versus outright retirement.
%   Retirement scenario: retire all retrofitted plants (p.retire.selected includes all plants) and add replacement capacity (p.retire.type: 'h2', hydrogen turbines with hydrogen storage, or 'battery', 4 h batteries),
%   without building reduction stations or circulating iron inventory. Replacement capacity is dispatched by an hourly perfect-foresight linear program over the evaluation period (favoring retirement,
%   thus making the retained-value estimate conservative):
%       min Σ_t [c^bk·p^bk_t + π^cur·P^cur_t + π^shed·(P^shed_t + P^ovg_t) + ε·(ch_t + dis_t)]
%       s.t. dis_t − ch_t + p^bk_t − P^cur_t + P^shed_t − P^ovg_t = D_t − P^RE_t
%            e_t = e_{t−1} + η_c·ch_t − dis_t/η_d，0 ≤ e_t ≤ E_cap = P·hours/η_d，e_0 = 0.5·E_cap，e_N ≥ e_0
%            0 ≤ ch_t, dis_t ≤ P, 0 ≤ p^bk_t ≤ backup capacity, 0 ≤ P^cur_t ≤ P^RE_t
%   Use bisection to adjust replacement power P so that retirement-scenario expected unserved energy EUE over the evaluation period does not exceed the retrofit scenario (relative tolerance p.retire.eueTol,
%   absolute tolerance p.exp.eueAbsTol).
%   Annualized costs (capital recovery factor CRF(r, N) = r(1+r)^N / ((1+r)^N − 1)):
%     Retrofit: retrofit investment (retrofitFrac·new-build investment·capacity, remaining lifetime) + reduction stations and electrolyzers, circulating iron inventory c·iron powder price, and silos (reduction-station lifetime)
%           + annual O&M (opexFrac) + evaluation-period operating costs annualized (including logistics, storage, makeup iron, and penalties);
%     Retirement: replacement-capacity investment (power + energy, lifetime lifeRep) + annual O&M + operating costs (backup,
%           curtailment, and load-shedding penalties).
%   Historical book value is reported separately and never added to prospective cost.
%   Recoverable iron incurs financing r; capital CRFs imply a financial residual credit
%   for assets surviving the common horizon, which ends at the first selected retirement.
%   Retained asset value RV = (A_retirement − A_retrofit)·(1 − (1+r)^(−N))/r, where N is the remaining lifetime; decomposed into capacity value (difference in investment-related annual costs)
%   and energy value (difference in operating costs).
%   Inputs: wx is a cell array whose elements contain hourly evaluation-period curves RE and D (24×nd, MW) and carbon; retro fields: eueMWh, opCost (CNY),
%         curMWh, REMWh, evalDays, c; opts fields: cache (optional, reuse a previously computed P—EUE curve), type.
%   Output res: P, Ecap, eue, eueTarget, matched, costs (table), RV, capValue, enValue, curRateRetro, curRateRet, cache.

p = ctx.p;
if nargin < 4
    opts = struct();
end
if ~isequal(sort(p.retire.selected(:))', 1:ctx.topo.nP)
    error('retirementCounterfactual:partial', 'The retirement scenario retires all retrofitted plants (p.retire.selected must be 1:nP).');
end
typ = getf(opts, 'type', p.retire.type);
sp = p.retire.(typ);
cache = getf(opts, 'cache', struct('P', [], 'eue', [], 'op', [], 'cur', [], 'RE', []));
Ppl = sum(p.plant.pmax);
Pmax = 3 * Ppl;
eueTolerance = max(retro.eueMWh * p.retire.eueTol, p.exp.eueAbsTol);
eueT = retro.eueMWh + eueTolerance;

[r0, cache] = evalP(0, cache);
matched = true;
if r0.eue <= eueT
    Pstar = 0;
else
    [rM, cache] = evalP(Pmax, cache);
    if rM.eue > eueT
        Pstar = Pmax;
        matched = false;
    else
        lo = 0;
        hi = Pmax;
        for it = 1:p.retire.bisectIter
            mid = 0.5 * (lo + hi);
            [rm, cache] = evalP(mid, cache);
            if rm.eue <= eueT
                hi = mid;
            else
                lo = mid;
            end
        end
        Pstar = hi;
    end
end
[rs, cache] = evalP(Pstar, cache);
Ecap = Pstar * sp.hours / sp.etaDischarge;

% ---------------- Annualized costs ----------------
r = p.retire.discount;
crf = @(N) capitalFactor(r, N);
lifeRetro = p.plant.remainLife(:);
if any(lifeRetro <= 0)
    error('retirementCounterfactual:expired', 'Selected retrofit assets must have positive remaining life.');
end
Nrem = getf(opts, 'horizon', min([lifeRetro; p.station.life; p.retire.lifeRep]));
validateattributes(Nrem, {'numeric'}, {'scalar','finite','positive','<=',min([lifeRetro; p.station.life; p.retire.lifeRep])});
af = 1 / crf(Nrem);
yrScale = 365 / retro.evalDays;
kW = 1e3;
capexRetroByPlant = p.plant.retrofitFrac * p.plant.newCapex * p.plant.pmax(:) * kW;
capexRetro = sum(capexRetroByPlant);
eRedNom = p.iron.hFe * p.station.kappa(:) ./ p.station.etaEl(:) + p.station.epsAux(:);
elShare = (p.station.kappa(:) ./ p.station.etaEl(:)) * p.iron.hFe ./ eRedNom;
capexRed = p.station.capexRedPerKwFe * sum(p.station.rhoMax(:) * p.iron.hFe / 24) * kW;
capexEl = p.station.capexElPerKw * sum(p.station.pRedMax(:) .* elShare) * kW;
capexIron = retro.c * p.iron.price;
capexSilo = p.retire.siloCapexPerT * sum(ctx.capInv);
Aretro.capex = sum(capexRetroByPlant .* crf(lifeRetro)) + ...
    (capexRed + capexEl + capexSilo) * crf(p.station.life) + capexIron * r;
Aretro.fixedOM = p.retire.opexFrac * (capexRetro + capexRed + capexEl + capexSilo);
Aretro.op = retro.opCost * yrScale;
capexRepP = sp.capexP * Pstar * kW;
capexRepE = sp.capexE * Ecap * kW;
book = p.plant.bookValueFrac(:)' * (p.plant.newCapex * p.plant.pmax(:) * kW);
Aret.capex = (capexRepP + capexRepE) * crf(p.retire.lifeRep);
Aret.fixedOM = p.retire.opexFrac * (capexRepP + capexRepE);
Aret.op = rs.op * yrScale;
dCap = (Aret.capex + Aret.fixedOM) - (Aretro.capex + Aretro.fixedOM);
dEn = Aret.op - Aretro.op;
res.P = Pstar;
res.Ecap = Ecap;
res.eue = rs.eue;
res.eueTarget = eueT;
res.eueReference = retro.eueMWh;
res.eueTolerance = eueTolerance;
res.serviceFeasible = matched && rs.eue <= eueT;
res.matched = res.serviceFeasible && abs(rs.eue - retro.eueMWh) <= eueTolerance;
res.informationBoundary = 'Replacement dispatched with perfect foresight; retrofit under realised control.';
res.accountingBoundary = 'Prospective resources; historical book value separate; full real recovery of iron; financial residual credits for longer-lived assets.';
res.RV = (dCap + dEn) * af;
res.capValue = dCap * af;
res.enValue = dEn * af;
res.curRateRetro = retro.curMWh / max(retro.REMWh, 1e-9);
res.curRateRet = rs.cur / max(rs.RE, 1e-9);
res.Aretro = Aretro;
res.Aret = Aret;
res.detail = struct('capexRetro', capexRetro, 'capexRed', capexRed, 'capexEl', capexEl, 'capexIron', capexIron, ...
    'capexSilo', capexSilo, 'capexRepP', capexRepP, 'capexRepE', capexRepE, 'book', book, 'Nrem', Nrem, ...
    'annuityFactor', af, 'yrScale', yrScale);
res.detail.capexRetroByPlant = capexRetroByPlant;
res.detail.remainingLifeByPlant = lifeRetro;
res.detail.terminalResidualRetro = terminalResidual(capexRetroByPlant, r, lifeRetro, Nrem);
res.detail.terminalResidualCharging = terminalResidual(capexRed + capexEl + capexSilo, r, p.station.life, Nrem);
res.detail.terminalResidualReplacement = terminalResidual(capexRepP + capexRepE, r, p.retire.lifeRep, Nrem);
res.detail.terminalRecoveredIron = capexIron;
if ~res.serviceFeasible
    res.RV = NaN; res.capValue = NaN; res.enValue = NaN;
end
Item = {'年化投资'; '固定运维'; '运行成本'; '合计'};
Retrofit = [Aretro.capex; Aretro.fixedOM; Aretro.op; Aretro.capex + Aretro.fixedOM + Aretro.op];
Retire = [Aret.capex; Aret.fixedOM; Aret.op; Aret.capex + Aret.fixedOM + Aret.op];
res.costs = table(Item, Retrofit, Retire);
res.cache = cache;

    function [out, cache] = evalP(P, cache)
        hit = find(abs(cache.P - P) <= 1e-9 * max(1, P), 1);
        if ~isempty(hit)
            out = struct('eue', cache.eue(hit), 'op', cache.op(hit), 'cur', cache.cur(hit), 'RE', cache.RE(hit));
            return;
        end
        out = struct('eue', 0, 'op', 0, 'cur', 0, 'RE', 0);
        for m = 1:numel(wx)
            o1 = storageDispatchLP(wx{m}, P, sp, p);
            out.eue = out.eue + o1.eue;
            out.op = out.op + o1.op;
            out.cur = out.cur + o1.cur;
            out.RE = out.RE + o1.RE;
        end
        cache.P(end + 1) = P;
        cache.eue(end + 1) = out.eue;
        cache.op(end + 1) = out.op;
        cache.cur(end + 1) = out.cur;
        cache.RE(end + 1) = out.RE;
    end
end

function v = capitalFactor(r, N)
if r == 0
    v = 1 ./ N;
else
    v = r ./ (1 - (1 + r) .^ (-N));
end
end

function v = terminalResidual(capital, r, life, horizon)
% Unamortised financial value: PV(capital minus discounted residual)=CRF(life)*AF(horizon).
if r == 0
    v = capital .* max(1 - horizon ./ life, 0);
else
    v = capital .* ((1 + r) ^ horizon - capitalFactor(r, life) * ((1 + r) ^ horizon - 1) / r);
    v = max(v, 0);
end
end


function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

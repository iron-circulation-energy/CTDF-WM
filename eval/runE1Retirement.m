function e1 = runE1Retirement(C, ctrlFactory, years, seeds, opts)
%RUNE1RETIREMENT E1 retrofit versus direct retirement (Figure 5).
%   Retrofit case: run the iron–oxide closed-loop system with the specified controller (p.exp.e1Method) over normal-condition episodes for test years × seeds,
%   collecting evaluation-period unserved energy (EUE), operating cost, curtailed energy, and available wind/solar energy;
%   Retirement case: retirementCounterfactual (hourly wind/solar and load over the same period, perfect-foresight dispatch, bisection to match EUE).
%   Optional opts fields: extra spec fields (carbon, h2 overrides for E6), cache (retirement-case P—EUE cache), type,
%   altType (if true, also evaluate other alternatives in p.retire.altTypes, default 4 h batteries and 100 h long-duration storage, producing e1.resAlt
%   and e1.resAlts for Figure F17; unused by E6),
%   epDir (per-episode cache directory for resuming; see evalEpisodes; unused by E6),
%   foresightDays (alternative's rolling foresight in days, default p.retire.foresightDays; Inf skips the finite-foresight version),
%   e2 (E2 results; if supplied, compute reliability–retained-value curve e1.curve).
%   Output e1: res (retirement-counterfactual results, including retained asset value and its capacity/energy decomposition), retro (retrofit summary), episodes.
%   Accounting period: res.RV uses a common period (remaining life of the earliest-expiring plant; longer-lived assets enter at residual value, a conservative treatment);
%   res.RVplant allocates the same annualized cost difference by each plant's own remaining life (capacity-weighted); res.RVhorizon covers accounting periods of 5—25 years;
%   both are accounting-period sensitivities and do not alter res.RV.

p = C.p;
if nargin < 5
    opts = struct();
end
epDir = '';
if isfield(opts, 'epDir')
    epDir = opts.epDir;
end
extra = struct();
if isfield(opts, 'carbon')
    extra.carbon = opts.carbon;
end
if isfield(opts, 'h2')
    extra.h2 = opts.h2;
end
Tall = {};
wx = {};
logi = 0;      % Total retrofit logistics freight cost (CNY)
logiRail = 0;  % Railway portion (CNY)
opOnly = 0;    % Unit variable, backup, and ammonia co-firing components of operating cost (CNY, excluding logistics and penalties)
for s = seeds(:)'
    ctrl = ctrlFactory(s);
    specs = makeEvalSpecs(p, years, s, {'normal'}, C.cNominal, extra);
    [Rr, T] = evalEpisodes(C.ctx, C.W, specs, ctrl, [], epDir);
    for q = 1:numel(Rr)
        nd = Rr(q).spec.len - Rr(q).spec.warmup;
        logi = logi + Rr(q).metrics.costParts(2);
        opOnly = opOnly + Rr(q).metrics.costParts(1);
        logiRail = logiRail + nd * sum(Rr(q).lineFlow(:) .* C.ctx.lineCostPerT(:) .* (C.topo.mode(:) == 1));
    end
    Tall{end + 1} = T; %#ok<AGROW>
    for q = 1:numel(specs)
        seg = buildEvalSegment(C.ctx, C.W, specs(q));
        ev = (specs(q).warmup + 1):specs(q).len;
        [RE, D] = hourlyProfiles(seg.EW(ev), seg.ES(ev), seg.EL(ev), seg.doy(ev), p.weather);
        wx{end + 1} = struct('RE', RE, 'D', D, 'carbon', seg.carbon); %#ok<AGROW>
    end
end
E = vertcat(Tall{:});
retro.eueMWh = sum(E.shedMWh);
retro.opCost = sum(E.cost);
retro.curMWh = sum(E.curMWh);
retro.REMWh = sum(E.REMWh);
retro.logisticsCost = logi;
retro.railCost = logiRail;
retro.opOnly = opOnly;
retro.evalDays = height(E) * p.exp.evalDays;
retro.c = C.cNominal;
retro.pF = mean(E.pF);
ro = struct('type', p.retire.type);
if isfield(opts, 'cache') && ~isempty(opts.cache)
    ro.cache = opts.cache;
end
e1.res = retirementCounterfactual(C.ctx, wx, retro, ro);
e1.res.type = p.retire.type;
e1.res = addHorizons(e1.res, p);
if isfield(opts, 'altType') && opts.altType
    ctxA = C.ctx;
    alts = altTypes(p);
    for k = 1:numel(alts)
        ctxA.p.retire.(alts{k}) = altSpec(p, alts{k});
    end
    alts = setdiff(alts, {p.retire.type}, 'stable');
    e1.resAlts = {};
    for k = 1:numel(alts)
        rk = retirementCounterfactual(ctxA, wx, retro, struct('type', alts{k}));
        rk.type = alts{k};
        e1.resAlts{end + 1} = addHorizons(rk, p);
    end
    if ~isempty(e1.resAlts)
        e1.resAlt = e1.resAlts{1};
    end
end
e1.retro = retro;
e1.episodes = E;
if isfield(p.retire, 'acct')
    e1.acct = e1Comprehensive(e1.res, p, C.stats.Phi, retro);   % Comprehensive accounting (accounting changes only; do not rerun the closed loop)
end
% Symmetric information: rolling finite foresight for alternatives (retirementForesight), reported alongside perfect foresight
fdays = Inf;
if isfield(p.retire, 'foresightDays') && ~isempty(p.retire.foresightDays)
    fdays = p.retire.foresightDays;
end
if isfield(opts, 'foresightDays')
    fdays = opts.foresightDays;
end
if isfinite(fdays)
    rf = retirementForesight(C.ctx, wx, retro, struct('type', p.retire.type, 'foresightDays', fdays, 'Pref', e1.res.P));
    rf.type = p.retire.type;
    e1.resForesight = addHorizons(rf, p);
    if isfield(p.retire, 'acct')
        e1.acctForesight = e1Comprehensive(rf, p, C.stats.Phi, retro);
    end
end
% Reliability–retained-value curve: retrofit results for the same method, test years, and seeds at each E2 mass point; match alternatives to each point's EUE
if isfield(opts, 'e2') && ~isempty(opts.e2)
    e1.curve = reliabilityCurve(C, wx, opts.e2, p, e1.res.cache);
end
end

function T = reliabilityCurve(C, wx, e2, p, cache)
% At each mass c: use E2 episodes for p.exp.e1Method (same test years × seeds and normal conditions as E1),
% match alternative EUE by perfect-foresight dispatch and bisection (mass-independent P—EUE cache shared across points), and report retained asset value and comprehensive accounting.
E = e2.episodes;
E = E(strcmp(E.method, p.exp.e1Method), :);
loadMWh = 0;
for m = 1:numel(wx)
    loadMWh = loadMWh + sum(wx{m}.D(:));
end
cs = unique(E.c)';
rows = {};
for c = cs
    Ec = E(E.c == c, :);
    rc = struct('eueMWh', sum(Ec.shedMWh), 'opCost', sum(Ec.cost), 'curMWh', sum(Ec.curMWh), 'REMWh', sum(Ec.REMWh), ...
        'evalDays', height(Ec) * p.exp.evalDays, 'c', c, 'pF', mean(Ec.pF));
    if height(Ec) ~= numel(wx)
        warning('runE1Retirement:curve', 'Skipping mass %.0f t: %d episodes do not match the %d E1 evaluation periods.', c, height(Ec), numel(wx));
        continue;
    end
    r = retirementCounterfactual(C.ctx, wx, rc, struct('type', p.retire.type, 'cache', cache));
    r.type = p.retire.type;
    cache = r.cache;
    rvCore = NaN; rvDesign = NaN; rvAll = NaN;
    if isfield(p.retire, 'acct')
        A = e1Comprehensive(r, p, C.stats.Phi, rc);
        rvCore = A.summary.RV_core;
        rvDesign = A.summary.RV_design2030;
        rvAll = A.summary.RV_all2030;
    end
    rows(end + 1, :) = {c, rc.eueMWh / max(loadMWh, eps), rc.pF, r.P, r.matched, r.RV, rvCore, rvDesign, rvAll}; %#ok<AGROW>
end
T = cell2table(rows, 'VariableNames', {'c', 'eueShare', 'pF', 'Prep', 'matched', 'RV', 'RVcore', 'RVdesign2030', 'RVall2030'});
end

function a = altTypes(p)
a = {'battery', 'ldes100'};
if isfield(p.retire, 'altTypes') && ~isempty(p.retire.altTypes)
    a = p.retire.altTypes;
end
end

function sp = altSpec(p, name)
% Alternative parameters: use p.retire values if present, otherwise defaults (100 h metal–air-type long-duration storage, with scenario parameters)
if isfield(p.retire, name)
    sp = p.retire.(name);
    return;
end
switch name
    case 'ldes100'
        sp = struct('capexP', 1500, 'capexE', 150, 'etaCharge', 0.65, 'etaDischarge', 0.65, 'hours', 100);
    otherwise
        error('runE1Retirement:altType', 'Undefined replacement option %s.', name);
end
end

function res = addHorizons(res, p)
% Accounting-period sensitivity: discount the same annualized cost difference over different periods (annualized difference ΔA = RV/AF(N_common))
r = p.retire.discount;
af = @(N) (r == 0) .* N + (r ~= 0) .* (1 - (1 + r) .^ (-N)) ./ max(r, eps);
if ~isfield(res, 'detail') || ~isfinite(res.RV)
    res.RVplant = NaN;
    res.RVhorizon = table();
    return;
end
dA = res.RV / res.detail.annuityFactor;
life = min(p.plant.remainLife(:), p.retire.lifeRep);
w = p.plant.pmax(:) / sum(p.plant.pmax(:));
res.RVplant = dA * sum(w .* af(life));
N = (5:5:25)';
res.RVhorizon = table(N, dA * af(N), 'VariableNames', {'horizonYears', 'RV'});
res.annualDiff = dA;
end

function out = runEpisode(ctx, W, spec, ctrl)
%RUNEPISODE Run one evaluation episode with a controller in the environment and compute standardized metrics.
%   Daily order: observe → predecision margins and state of charge → controller decision (timed) → env.step.
%   Metrics cover only evalDays after warmup:
%     pF          Supply-interruption probability: fraction of days when, after arrivals, at least one plant lacks enough available iron for its capacity-allocated required discharge
%     forecastExposure  H-day forecast margin below zero; distinct from realised supply
%     pShed       Fraction of days with load shedding
%     shedMWh     Unserved energy (MWh)
%     curRate     Curtailment rate = curtailed energy / available wind/solar energy
%     rustBlockMWh Curtailment caused by oxide blockage (MWh)
%     cost        Total cost (CNY, sum of all components), costParts (7×1, CNY)
%     decTime     Mean time per decision (s)
%     localFe     plant-days of current-day iron shortfall;
%                 localForecastFe/localOx count forecast-margin violations separately.
%     events      Number of low-wind/solar events (consecutive reg = 2); eventShed, eventF: fraction of events with load shedding /
%                 daily iron shortfall during the event or within ⌈T_loop⌉ days afterward; forecast-margin exposure saved separately.
%     loadMWh     Evaluation-period load energy (MWh), maxConsRel relative conservation error, trunc total action truncation
%   If spec.keepTrace is true, output daily trajectory trace (for Figures F06, F09).
%   Also always output (evaluation period, single precision, for plotting):
%     out.daily     minMuFe (min_i μ^Fe_i, t), soc, cost (CNY), RE, load, shed, cur, nh3 (MWh),
%                   shipFe (iron powder dispatched from reduction stations, t), shipOx (oxide returned to reduction stations, t), fc7 (sum of forecasts for required iron-fired generation over days 1—7, MWh), reg;
%     out.lineFlow  Evaluation-period daily mean shipments by route (nE×1, t/d).

p = ctx.p;
topo = ctx.topo;
[seg, cap, ext] = buildEvalSegment(ctx, W, spec);
env = IronRustEnv(ctx);
env.reset(spec.seed, spec.c, spec.initSOC, struct('seg', seg, 'capSched', cap, 'initMode', 'deterministic'));
L = spec.len;
nP = topo.nP;
nR = topo.nR;
st.rs = RandStream('twister', 'Seed', 1e4 * spec.seed + 17 * spec.year + 3);
st.prevId = [];
muFe = zeros(nP, L);
muOx = zeros(nR, L);
soc = zeros(1, L);
shed = zeros(1, L);
cur = zeros(1, L);
RE = zeros(1, L);
rb = zeros(1, L);
rbJ = zeros(nR, L);
cost = zeros(1, L);
Z = zeros(ctx.L.nCost, L);
shortFe = zeros(nP, L);
safetyFe = zeros(nP, L);
shortFeMWh = zeros(nP, L);
decT = zeros(1, L);
risk = nan(1, L);
Qv = nan(1, L);
ids = zeros(nP + nR + 1, L);
IFe = zeros(nP, L);
SOx = zeros(nR, L);
bAct = zeros(nP, L);
rhoAct = zeros(nR, L);
mpcT = nan(1, L);
fc7 = zeros(1, L);
shipFe = zeros(1, L);
shipOx = zeros(1, L);
nh3 = zeros(1, L);
flowSum = zeros(topo.nE, 1);
eFeOut = (topo.mat == 1) & ismember(topo.from, topo.R);     % Iron-powder routes departing reduction stations
eOxIn = (topo.mat == 2) & ismember(topo.to, topo.R);        % Oxide routes returning to reduction stations
truncSum = 0;
maxCons = 0;
for t = 1:L
    obs = env.getObs();
    [mf, mo] = computeMargins(obs.s, ctx);
    muFe(:, t) = mf;
    muOx(:, t) = mo;
    soc(t) = env.soc();
    IFe(:, t) = obs.x(ctx.idx.IFe);
    SOx(:, t) = obs.x(ctx.idx.SOx);
    fc7(t) = sum(obs.fc.must(2:min(8, numel(obs.fc.must))));
    t0 = tic;
    [a, st, dg] = controllerAct(ctrl, obs, ctx, st);
    decT(t) = toc(t0);
    info = env.step(a);
    ir = realizedIronShortfall(obs, info, ctx);
    shortFe(:, t) = ir.shortfallT;
    safetyFe(:, t) = ir.safetyShortfallT;
    shortFeMWh(:, t) = ir.shortfallMWh;
    shed(t) = info.shed;
    cur(t) = info.cur;
    RE(t) = info.RE;
    rb(t) = info.rustBlockMWh;
    rbJ(:, t) = info.rustBlockJ;
    cost(t) = info.cost;
    Z(:, t) = info.z;
    risk(t) = dg.risk;
    Qv(t) = dg.Q;
    if ~isempty(dg.id) && numel(dg.id) == size(ids, 1)
        ids(:, t) = dg.id;
    end
    if ~isempty(dg.mpc)
        mpcT(t) = dg.mpc.time;
    end
    bAct(:, t) = info.b;
    rhoAct(:, t) = info.rho;
    shipFe(t) = sum(info.f(eFeOut));
    shipOx(t) = sum(info.f(eOxIn));
    nh3(t) = info.nh3MWh;
    if t > spec.warmup
        flowSum = flowSum + info.f(:);
    end
    tr = info.trunc;
    truncSum = truncSum + tr.b + tr.rho + tr.f;
    maxCons = max(maxCons, abs(sum(env.x) - spec.c) / spec.c);
end
ev = (spec.warmup + 1):L;
m.pF = mean(any(shortFe(:, ev) > 1e-6, 1));
m.forecastExposure = mean(any(muFe(:, ev) < 0, 1));
m.safetyExposure = mean(any(safetyFe(:, ev) > 1e-6, 1));
m.ironShortfallMWh = sum(shortFeMWh(:, ev), 'all');
m.pShed = mean(shed(ev) > 1e-6);
m.shedMWh = sum(shed(ev));
m.curRate = sum(cur(ev)) / max(sum(RE(ev)), 1e-9);
m.curMWh = sum(cur(ev));
m.rustBlockMWh = sum(rb(ev));
m.cost = sum(cost(ev));
m.costParts = sum(Z(:, ev), 2);
m.decTime = mean(decT(ev));
m.localFe = nnz(shortFe(:, ev) > 1e-6);
m.localForecastFe = nnz(muFe(:, ev) < 0);
m.localOx = nnz(muOx(:, ev) < 0);
m.localRB = nnz(rbJ(:, ev) > 1e-6);
m.loadMWh = sum(seg.EL(ev));
m.REMWh = sum(RE(ev));
m.maxConsRel = maxCons;
m.trunc = truncSum;
m.mpcTime = mean(mpcT(ev), 'omitnan');
% Supply-interruption and load-shedding statistics within actual low-wind/solar event windows.
reg = seg.reg(1:L);
[lens, starts] = runLengths(reg(ev) == 2);
starts = starts + spec.warmup;
lag = ceil(ctx.Tl.mean);
eShed = false(1, numel(lens));
eF = false(1, numel(lens));
eForecast = false(1, numel(lens));
for q = 1:numel(lens)
    win = starts(q):min(L, starts(q) + lens(q) - 1 + lag);
    eShed(q) = any(shed(win) > 1e-6);
    eF(q) = any(any(shortFe(:, win) > 1e-6));
    eForecast(q) = any(any(muFe(:, win) < 0));
end
m.events = numel(lens);
m.eventLens = lens;
m.eventShed = mean(eShed);
m.eventF = mean(eF);
m.eventForecastExposure = mean(eForecast);
if isempty(lens)
    m.eventShed = NaN;
    m.eventF = NaN;
    m.eventForecastExposure = NaN;
end
threshold=.5;
if isfield(p.exp,'warningRiskThreshold'), threshold=p.exp.warningRiskThreshold; end
es=struct('shed',shed,'cur',cur,'ironShortT',sum(shortFe,1), ...
    'forecastMin',min(muFe,[],1),'safetySlack',IFe-ctx.safeFe,'risk',risk);
out.injectedEvent=eventWindowMetrics(es,ext,spec.warmup,lag,threshold);
im=out.injectedEvent;
m.injectedShedMWh=NaN; m.injectedAnyShed=NaN; m.injectedSafeDays=NaN;
m.followupShedMWh=NaN; m.followupAnyShed=NaN; m.injectedWarningLeadDays=NaN;
m.injectedComplete=NaN; m.followupComplete=NaN;
if im.available
    m.injectedComplete=double(im.core.complete); m.followupComplete=double(im.followup.complete);
    if im.core.complete
        m.injectedShedMWh=im.core.shedMWh; m.injectedAnyShed=im.core.anyShed;
        m.injectedSafeDays=im.core.safeAllPlantDays; m.injectedWarningLeadDays=im.warningLeadDays;
    end
    if im.followup.complete
        m.followupShedMWh=im.followup.shedMWh; m.followupAnyShed=im.followup.anyShed;
    end
end
out.metrics = m;
out.spec = spec;
out.ctrlName = ctrl.name;
out.ext = ext;
out.starvationDefinition = ir.definition;
out.reliabilityDefinition = 'pShed/eventShed and injectedShedMWh: realised unserved load; pF/eventF: plant iron starvation.';
out.transitionScope = 'Normal-capacity fitted weather reference; outages and station failures are distribution-shift stress tests with current capacities observed.';
out.eventDefinition = 'Low-renewable spell plus one loop-time follow-up; overlapping windows are clustered by weather year.';
out.daily = struct('minMuFe', single(min(muFe(:, ev), [], 1)), 'soc', single(soc(ev)), 'cost', single(cost(ev)), ...
    'RE', single(RE(ev)), 'load', single(seg.EL(ev)), 'shed', single(shed(ev)), 'cur', single(cur(ev)), ...
    'nh3', single(nh3(ev)), 'shipFe', single(shipFe(ev)), 'shipOx', single(shipOx(ev)), 'fc7', single(fc7(ev)), ...
    'reg', uint8(seg.reg(ev)));
out.daily.ironShortfallT = single(sum(shortFe(:, ev), 1));
out.daily.ironShortfallMWh = single(sum(shortFeMWh(:, ev), 1));
out.daily.safetyShortfallT = single(sum(safetyFe(:, ev), 1));
out.lineFlow = flowSum / max(numel(ev), 1);
out.trace = [];
if isfield(spec, 'keepTrace') && spec.keepTrace
    out.trace = struct('soc', soc, 'muFe', muFe, 'muOx', muOx, 'shed', shed, 'cur', cur, 'RE', RE, ...
        'rustBlock', rb, 'rustBlockJ', rbJ, 'cost', cost, 'Z', Z, 'risk', risk, 'Q', Qv, 'ids', ids, ...
        'IFe', IFe, 'SOx', SOx, 'b', bAct, 'rho', rhoAct, 'reg', reg, 'decTime', decT, 'warmup', spec.warmup, ...
        'mpcTime', mpcT);
    out.trace.ironShortfallT = shortFe;
    out.trace.safetyShortfallT = safetyFe;
end
end

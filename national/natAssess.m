function R = natAssess(n, N, Cl)
%NATASSESS National assessment of 31 provinces: seasonal storage demand, critical circulating iron mass, and route-competition boundaries.
%   R = natAssess(n, N, Cl)；n = params_national()，N = natLoadInputs(n)，Cl = natClimate(N, n)。
%   Evaluate every scenario in n.scenarios (scenarios change parameters only, not weather data); write baseline provincial results to R.T,
%   summaries of all scenarios to R.scen, and export n.outDir/national_results.csv, national_scenarios.csv, and .mat.
%
%   For each province:
%     Storage service  natStorage(r, d, η_ref, λ, pinQ), r = φ_W·cf_W + (1 − φ_W)·cf_S (φ_W is the 2019 wind-capacity share),
%               where d is the daily load index and η_ref is the iron route's round-trip efficiency (hydrogen under h2Service).
%     Input electricity price  Provincial wind/solar mix LCOE_i × surplusValue (bias-corrected ERA5 multi-year mean capacity factors).
%     Routes (LCOS, CNY/kWh discharged, natCost):
%       FeL  Local reduction, local rail transfer (distance dLocal), and combustion in local retrofitted coal plants;
%       FeX  Reduction in another province h (using h's electricity price and charging utilization hours), interprovincial iron transport by rail (distance dHub(h, i)) to province i's plants, minimized over h;
%       FeT  Local iron cycle in UHV sending province h (h's electricity price, charging utilization hours, and local distance), with electricity sent to province i by UHV DC:
%            LCOS_h/(1 − line loss) + transmission tariff, minimized over lines entering province i (only receiving provinces with lines);
%       H2S  Local electrolysis + salt-cavern hydrogen storage + hydrogen turbine (only provinces with salt-cavern tier ≤ saltTierMax);
%       H2T  Local electrolysis + aboveground hydrogen tanks + hydrogen turbine;
%       NH3L Local electrolysis + ammonia synthesis + liquid-ammonia tanks + pure-ammonia combustion in local retrofitted coal units (reusing local units as in FeL).
%     Critical circulating iron mass  With coal capacity C_i commissioned after 2005 as discharge power, the firm average load is
%                     P̄_i = min(C_i/P_dis, provincial 2019 average load), and actual retrofitted capacity = P̄_i·P_dis;
%                     multiply sequent-peak inventory M_sp and critical circulating-mass event buffer M_event (natCapacityCheck) by P̄_i, recording the local-route reference as MtSP;
%                     total MtTotal includes only provinces where iron routes win, recalculated with each winning route's (FeL, FeX, FeT) charging conditions and turnover time (MtWin).
%     Retainable asset value  Remaining-life value of units at risk of stranding, depreciated linearly over n.coal.life years to premature-retirement year n.coal.retireYear
%                     (unit cost n.coal.capex); include provinces where FeL or FeX wins (retrofitting local units); also report ±5 years and net value after retrofit investment.
%     Wind/solar mix      Scale the odds of φ_W by n.svc.windOdds (mix2024 and pv2035 alter the relative scale of wind and PV).
%     Hydropower          Baseline provincial hydropower is steady output at its 2019 consumption share, subtracted from daily load (n.svc.hydro).
%   Cl.years must contain strictly increasing, consecutive actual calendar years to avoid falsely joining a process across missing years.

if ~isfield(Cl,'years') || ~isnumeric(Cl.years) || ~isreal(Cl.years) || ...
        isempty(Cl.years) || ~isvector(Cl.years) || any(~isfinite(Cl.years)) || ...
        any(Cl.years~=fix(Cl.years)) || any(diff(Cl.years(:))~=1)
    error('natAssess:nonConsecutiveYears', ...
        ['Cl.years must contain strictly increasing consecutive integer calendar years. ', ...
         'Complete missing years before chronological sizing; cached data are unchanged.']);
end
if size(Cl.cfW,2)~=numel(Cl.years) || size(Cl.cfS,2)~=numel(Cl.years) || size(Cl.load,2)~=numel(Cl.years)
    error('natAssess:yearDimension','The year axis of cfW, cfS and load must match Cl.years.');
end
R.n = n;
R.years = Cl.years(:)';
sc = n.scenarios;
S = cell(numel(sc), 1);
R.winners = strings(height(N.prov), numel(sc));
serviceCache = struct('key', {}, 'svc', {});
for k = 1:numel(sc)
    ns = applyScenario(n, sc(k).set);
    % Technology sensitivities retain the baseline renewable/load service.
    % Only an explicitly changed service reference (e.g. h2Service) resizes it.
    if strcmpi(ns.svc.etaRef, 'h2')
        ns.svc.referenceEta = n.h2.etaEl*n.h2.etaGT;
    else
        ns.svc.referenceEta = n.fe.etaSt/(n.fe.kappa/n.fe.etaEl+n.fe.eps/n.fe.hFe);
    end
    key = [double(ns.svc.hydro), ns.svc.lambda, ns.svc.pinQ, ns.svc.referenceEta, windOdds(ns)];
    if isfield(n, 'portfolio') && isfield(n.portfolio, 'enable')
        ns.portfolio.enable = n.portfolio.enable && any(strcmp(sc(k).name, n.portfolio.scenarios));
    end
    hit = find(arrayfun(@(a) isequal(a.key,key),serviceCache),1);
    cached = [];
    if ~isempty(hit), cached = serviceCache(hit).svc; end
    [T, info] = assessOnce(ns, N, Cl, cached);
    if isempty(hit)
        serviceCache(end+1) = struct('key',key,'svc',{info.svc}); %#ok<AGROW>
    end
    if k == 1
        R.T = T;
        R.info = info;
    end
    S{k} = summarize(T, sc(k), ns);
    R.winners(:, k) = T.winner;
    if isfield(ns, 'portfolio') && isfield(ns.portfolio, 'enable') && ns.portfolio.enable && any(T.portOK)
        R.Tport.(sc(k).name) = T(:, portCols());
    end
end
R.scen = vertcat(S{:});
if ~exist(n.outDir, 'dir')
    mkdir(n.outDir);
end
Tout = R.T;
Tout.compFeL = [];
writetable(Tout, fullfile(n.outDir, 'national_results.csv'), 'Encoding', 'UTF-8');
writetable(R.scen, fullfile(n.outDir, 'national_scenarios.csv'), 'Encoding', 'UTF-8');
save(fullfile(n.outDir, 'national_results.mat'), 'R');
b = R.scen(1, :);
if isfield(n, 'quiet') && n.quiet
    return;
end
fprintf(['National assessment (baseline, ERA5 %d–%d): least-cost routes by province: FeL %d, FeX %d, FeT %d, H2S %d, H2T %d, NH3L %d; ', ...
    'median seasonal-storage autonomy %.0f d; circulating iron required by the winning routes in iron-leading provinces totals %.0f Mt (%.0f%% of 2019 national crude-steel production); ', ...
    'retrofitted coal capacity in iron-leading provinces %.0f GW, retained remaining-life value %.0f × 10^8 CNY (%.0f–%.0f).\n'], ...
    R.years(1), R.years(end), b.nFeL, b.nFeX, b.nFeT, b.nH2S, b.nH2T, b.nNH3L, b.medD, b.MtTotal, 100 * b.steelShare, ...
    b.gwFeWin, b.assetBn, b.assetBnLo, b.assetBnHi);
if isfield(R, 'Tport')
    pn = fieldnames(R.Tport);
    for q = 1:numel(pn)
        bq = R.scen(R.scen.name == string(pn{q}), :);
        fprintf(['National portfolio optimization (%s): %d provinces solved; iron supplies >= %.0f%% of discharge in %d provinces (coexisting with other routes in %d); ', ...
            'national storage-discharge shares: iron %.0f%%, ammonia %.0f%%, hydrogen %.0f%%; portfolio cost reduction relative to the best single route: median %.1f%%, energy-weighted %.1f%%.\n'], ...
            bq.label, bq.nPortProv, 100 * getfOr(n, 'portfolio', 'minShare', 0.05), bq.nFeInPort, bq.nMixed, ...
            100 * bq.feSharePort, 100 * bq.nh3SharePort, 100 * bq.h2SharePort, 100 * bq.mixGainMed, 100 * bq.mixGainWeighted);
        fn = 'national_portfolio.csv';
        if ~strcmp(pn{q}, 'base')
            fn = sprintf('national_portfolio_%s.csv', pn{q});
        end
        writetable(R.Tport.(pn{q}), fullfile(n.outDir, fn), 'Encoding', 'UTF-8');
    end
    save(fullfile(n.outDir, 'national_results.mat'), 'R');
end
end

function c = portCols()
c = {'name', 'short', 'winner', 'portOK', 'singleBestRoute', 'singleBest', 'portCost', 'mixGain', 'shareFe', ...
    'shareNH3', 'shareH2S', 'shareH2T', 'portEoutTWh', 'saltTier', 'gwYoung'};
end

function v = getfOr(n, a, b, d)
v = d;
if isfield(n, a) && isfield(n.(a), b)
    v = n.(a).(b);
end
end

function [T, info] = assessOnce(n, N, Cl, cached)
P = N.prov;
nP = height(P);
f = n.fe;
etaFe = f.etaSt / (f.kappa / f.etaEl + f.eps / f.hFe);
etaH2 = n.h2.etaEl * n.h2.etaGT;
etaNH3 = n.nh3.etaSt / (n.nh3.h2PerNH3 / f.etaEl + n.nh3.elSyn);
etaRef = etaFe;
if strcmpi(n.svc.etaRef, 'h2')
    etaRef = etaH2;
end
if isfield(n.svc,'referenceEta')
    etaRef = n.svc.referenceEta;
end
crf = @capitalFactor;
svc = cell(nP, 1);
svcFe = cell(nP, 1);
svcH2 = cell(nP, 1);
svcNH3 = cell(nP, 1);
th = cell(nP, 1);
rAll = cell(nP, 1);
lcoe = zeros(nP, 1);
phiUsed = zeros(nP, 1);
loopL = 2 * P.dLocal / n.rail.speed + n.rail.dwell;
for i = 1:nP
    cw = squeeze(Cl.cfW(i, :, :));
    cs = squeeze(Cl.cfS(i, :, :));
    dl = squeeze(Cl.load(i, :, :));
    if isvector(cw)
        cw = cw(:)';
        cs = cs(:)';
        dl = dl(:)';
    end
    if n.svc.hydro
        dl = dl - P.hydroShare(i);                  % Hydropower provides steady output at its 2019 consumption share; wind/solar + storage serve the remaining load
    end
    phi = P.phiW(i);
    o = windOdds(n);
    phi = phi * o / (phi * o + 1 - phi);             % Scale wind-capacity-share odds by scenario
    phiUsed(i) = phi;
    r = phi * cw + (1 - phi) * cs;
    rAll{i} = r;
    if isempty(cached)
        svc{i} = natStorage(r, dl, etaRef, n.svc.lambda, n.svc.pinQ, Cl.years);
    else
        svc{i} = cached{i};
    end
    sFe = natRouteService(svc{i},etaFe);
    svcFe{i} = sFe;
    svcH2{i} = natRouteService(svc{i},etaH2);
    svcNH3{i} = natRouteService(svc{i},etaNH3);
    th{i} = natCapacityCheck(sFe, r, n, loopL(i));
    th{i}.SFe = sFe.S;
    th{i}.peakFe = svc{i}.peakDis;
    if ~sFe.feasible
        th{i}.Msp = NaN;
        th{i}.Mevent = NaN;
    end
    annW = n.re.capexW * (crf(n.r, n.re.lifeW) + n.re.om);
    annS = n.re.capexS * (crf(n.r, n.re.lifeS) + n.re.om);
    lcoe(i) = (phi * annW + (1 - phi) * annS) / (8760 * (phi * mean(cw(:)) + (1 - phi) * mean(cs(:))));
end
pin = lcoe * n.re.surplusValue;
hIn = cellfun(@(s) s.hIn, svc);
C = N.coal;
young = C.year >= n.coal.yearMin & C.provIdx > 0 & C.year+n.coal.life > n.coal.retireYear;
gwY = accumarray(C.provIdx(young), C.mw(young), [nP, 1]) / 1e3;

FeL = nan(nP, 1);
FeX = nan(nP, 1);
FeT = nan(nP, 1);
H2S = nan(nP, 1);
H2T = nan(nP, 1);
NH3L = nan(nP, 1);
hubX = zeros(nP, 1);
shX = cell(nP, 1);                                   % Route service at the optimal source for interprovincial iron transport (for winning-route iron mass)
loopX = nan(nP, 1);
shT = cell(nP, 1);                                   % Source-side route service for the optimal UHV line
hT = zeros(nP, 1);
lineT = strings(nP, 1);
compFeL = zeros(nP, 4);
U = N.uhv;
useLine = U.status == "operating";
if n.uhv.includeConstruction
    useLine = useLine | U.status == "construction";
end
for i = 1:nP
    s = svc{i};
    if svcFe{i}.feasible && gwY(i) > 0
        [FeL(i), compFeL(i, :)] = natCost('fe', svcFe{i}, pin(i), n, P.dLocal(i), loopL(i));
    end
    best = inf;
    for h = setdiff(1:nP, i)
        sh = natRouteService(s,etaFe,svc{h}.chAvailable);
        if ~sh.feasible || gwY(i) <= 0
            continue;
        end
        dd = N.dHub(h, i);
        c = natCost('fe', sh, pin(h), n, dd, 2 * dd / n.rail.speed + n.rail.dwell);
        if c < best
            best = c;
            hubX(i) = h;
            shX{i} = sh;
            loopX(i) = 2 * dd / n.rail.speed + n.rail.dwell;
        end
    end
    FeX(i) = best;
    li = find(useLine & U.toIdx == i);
    best = inf;
    for q = li(:)'
        h = U.fromIdx(q);
        % The sending store supplies the same delivered trajectory plus line losses.
        sent = s;
        sent.de = s.de/(1-n.uhv.loss);
        sh = natRouteService(sent,etaFe,svc{h}.chAvailable);
        if ~sh.feasible || U.mw(q) <= 0 || gwY(h) <= 0
            continue;
        end
        c = natCost('fe', sh, pin(h), n, P.dLocal(h), loopL(h)) / (1 - n.uhv.loss) + n.uhv.tariff;
        if c < best
            best = c;
            lineT(i) = U.name(q);
            shT{i} = sh;
            hT(i) = h;
        end
    end
    if isfinite(best)
        FeT(i) = best;
    end
    if P.saltTier(i) <= n.h2.saltTierMax && svcH2{i}.feasible
        H2S(i) = natCost('h2', svcH2{i}, pin(i), n, 0, 0, n.h2.storeSalt);
    end
    if svcH2{i}.feasible
        H2T(i) = natCost('h2', svcH2{i}, pin(i), n, 0, 0, n.h2.storeTank);
    end
    if svcNH3{i}.feasible && gwY(i) > 0
        NH3L(i) = natCost('nh3', svcNH3{i}, pin(i), n, 0, 0);
    end
end
% Ammonia co-firing ceiling β < 1: single route NH3L becomes ammonia–iron co-firing in the same unit (discharge share β from ammonia, 1 − β from the local iron cycle),
% with costs weighted by discharge-energy shares; infeasible if the local iron cycle is infeasible.
betaNH3 = 1;
if isfield(n.nh3, 'blendMax') && ~isempty(n.nh3.blendMax)
    betaNH3 = n.nh3.blendMax;
end
if betaNH3 < 1
    NH3L = betaNH3 * NH3L + (1 - betaNH3) * FeL;
end
L = [FeL, FeX, FeT, H2S, H2T, NH3L];
routes = ["FeL", "FeX", "FeT", "H2S", "H2T", "NH3L"];
Ls = L;
Ls(isnan(Ls)) = inf;
[srt, ord] = sort(Ls, 2);
winner = routes(ord(:, 1))';
winner(~isfinite(srt(:,1))) = "infeasible";
margin = srt(:, 2) - srt(:, 1);
margin(~isfinite(margin)) = NaN;
bestFe = min([FeL, FeX, FeT], [], 2, 'omitnan');
bestH2 = min([H2S, H2T], [], 2, 'omitnan');
bestNH3 = NH3L;

% Units at risk of stranding (young2010 changes the commissioning-year cutoff) and remaining-life value
Trs = n.coal.retireYear + [-5, 0, 5];
A = zeros(nP, 3);                                    % 100 million CNY, remaining-life value depreciated linearly to the premature-retirement year
for j = 1:3
    remF = max(0, C.year(young) + n.coal.life - Trs(j)) / n.coal.life;
    A(:, j) = accumarray(C.provIdx(young), C.mw(young) * 1e3 * n.coal.capex .* remF, [nP, 1]) / 1e8;
end
feWin = winner == "FeL" | winner == "FeX";           % Routes retrofitting local units (FeT retrofits units in the sending province, excluded from the receiving province)
coalWin = feWin | winner == "NH3L";                 % All fuel routes reusing local coal plants (iron or ammonia)

% Critical circulating iron mass (using at-risk coal capacity as discharge power)
eOut = f.etaSt * f.hFe;
% Firm average load supplied by at-risk units as discharge capacity, capped at provincial 2019 average load (surplus units serve exports or retire and are excluded)
pk = cellfun(@(t) t.peakFe, th);
Pbar = min(gwY * 1e3 ./ pk, P.consGWh * 1e3 / 8760);         % MW average load
retroGW = Pbar .* pk / 1e3;                                  % Actual retrofitted capacity (GW)
retroShare = retroGW ./ max(gwY, eps);
Msp = cellfun(@(t) t.Msp, th) .* Pbar / 1e6;                   % Mt
Mevent = cellfun(@(t) t.Mevent, th) .* Pbar / 1e6;
% Winning-route circulating iron mass (Mt): local iron uses local conditions; interprovincial transport is recalculated with source charging conditions and interprovincial turnover time;
% source-side UHV is recalculated with source storage (including line losses) and turnover time, with firm load limited by source retrofitted capacity and receiving load; noniron routes use 0.
MtWin = zeros(nP, 1);
MtWinThm = zeros(nP, 1);
for i = 1:nP
    switch winner(i)
        case "FeL"
            MtWin(i) = Msp(i);
            MtWinThm(i) = Mevent(i);
        case "FeX"
            t = natCapacityCheck(shX{i}, rAll{i}, n, loopX(i));
            MtWin(i) = t.Msp * Pbar(i) / 1e6;
            MtWinThm(i) = t.Mevent * Pbar(i) / 1e6;
        case "FeT"
            h = hT(i);
            t = natCapacityCheck(shT{i}, rAll{i}, n, loopL(h));
            pT = min(gwY(h) * 1e3 / max(shT{i}.peakDis, eps), P.consGWh(i) * 1e3 / 8760);
            MtWin(i) = t.Msp * pT / 1e6;
            MtWinThm(i) = t.Mevent * pT / 1e6;
    end
end
T = table(P.name, P.short, 'VariableNames', {'name', 'short'});
T.D = cellfun(@(s) s.D, svc);
T.S = cellfun(@(s) s.S, svc);
T.peakDis = cellfun(@(s) s.peakDis, svc);
T.hOut = cellfun(@(s) s.hOut, svc);
T.hIn = hIn;
T.K = cellfun(@(s) s.K, svc);
T.curt = cellfun(@(s) s.curt, svc);
T.direct = cellfun(@(s) s.direct, svc);
T.cfW = mean(reshape(Cl.cfW, nP, []), 2);
T.cfS = mean(reshape(Cl.cfS, nP, []), 2);
T.phiW = phiUsed;
T.lcoe = lcoe;
T.pin = pin;
T.FeL = FeL;
T.FeX = FeX;
T.hubX = strings(nP, 1);
T.hubX(hubX > 0) = P.short(hubX(hubX > 0));
T.FeT = FeT;
T.lineT = lineT;
T.H2S = H2S;
T.H2T = H2T;
T.NH3L = NH3L;
T.winner = winner;
T.margin = margin;
T.feMinusH2 = bestFe - bestH2;
T.feMinusNH3 = bestFe - bestNH3;
T.compFeL = compFeL;
T.saltTier = P.saltTier;
T.gwYoung = gwY;
T.retroGW = retroGW;
T.hydroShare = P.hydroShare;
T.assetAllBn = A(:, 2);                              % Remaining-life value of at-risk units in the premature-retirement year (100 million CNY)
T.assetBn = A(:, 2) .* retroShare .* feWin;         % Retainable value of the actual retrofitted portion in iron-winning provinces (proportional to retrofitted capacity)
T.assetBnLo = A(:, 3) .* retroShare .* feWin;       % Premature-retirement year +5 years: lower residual value
T.assetBnHi = A(:, 1) .* retroShare .* feWin;       % Premature-retirement year −5 years: higher residual value
T.retrofitBn = n.fe.capRetro * retroGW * 1e6 / 1e8 .* feWin;   % Retrofit investment (100 million CNY)
T.assetCoalBn = A(:, 2) .* retroShare .* coalWin;   % Retainable value in provinces where iron or ammonia fuel routes win
T.PbarGW = Pbar / 1e3;
T.firmTWh = Pbar * 8760 / 1e6;
T.firmShare = T.firmTWh * 1e3 ./ P.consGWh;
T.MtSP = Msp;                                        % Reference circulating iron mass for local iron cycles (all provinces, independent of the winning route)
T.MtThm = Mevent;
T.MtWin = MtWin;                                     % Circulating iron mass where an iron-based route wins (0 in other provinces)
T.MtWinThm = MtWinThm;
T.thmRatio = cellfun(@(t) t.Mevent / max(t.Msp, eps), th);          % Independent of capacity (per MW)
T.tPerMW = cellfun(@(t) t.Msp, th) ./ cellfun(@(t) t.peakFe, th);   % t iron / MW retrofitted capacity
T.Dmax = cellfun(@(t) t.Dmax, th);
T.lowFreq = cellfun(@(t) t.lowFreq, th);
T.loopDays = loopL;
% Portfolio optimization (daily capacity-expansion LP, natPortfolio): multiple routes jointly meet the same discharge demand, compared with selecting a single route
T.portOK = false(nP, 1);
T.portCost = nan(nP, 1);                             % CNY/MWh discharged
T.singleBest = nan(nP, 1);                           % Cost of the best single route under the same linear program (CNY/MWh)
T.singleBestRoute = strings(nP, 1);
T.mixGain = nan(nP, 1);                              % Portfolio cost reduction relative to the best single route
T.shareFe = zeros(nP, 1);
T.shareH2S = zeros(nP, 1);
T.shareH2T = zeros(nP, 1);
T.shareNH3 = zeros(nP, 1);
T.portEoutTWh = zeros(nP, 1);                        % Provincial annual storage discharge (TWh)
if isfield(n, 'portfolio') && isfield(n.portfolio, 'enable') && n.portfolio.enable
    for i = 1:nP
        Lmean = P.consGWh(i) * 1e3 / 8760;           % MW average load
        capCoal = gwY(i) * 1e3 / max(Lmean, eps);
        saltOK = P.saltTier(i) <= n.h2.saltTierMax;
        po = natPortfolio(svc{i}, pin(i), n, capCoal, saltOK, P.dLocal(i), loopL(i));
        if ~po.ok
            continue;
        end
        T.portOK(i) = true;
        T.portCost(i) = po.costPerMWh;
        for k = 1:numel(po.techs)
            switch po.techs{k}
                case 'Fe', T.shareFe(i) = po.share(k);
                case 'H2S', T.shareH2S(i) = po.share(k);
                case 'H2T', T.shareH2T(i) = po.share(k);
                case 'NH3', T.shareNH3(i) = po.share(k);
            end
        end
        best = inf;
        for k = 1:numel(po.techs)
            if strcmp(po.techs{k}, 'NH3') && betaNH3 < 1
                continue;                            % Ammonia cannot supply power alone under the co-firing ceiling
            end
            ps = natPortfolio(svc{i}, pin(i), n, capCoal, saltOK, P.dLocal(i), loopL(i), po.techs(k));
            if ps.ok && ps.costPerMWh < best
                best = ps.costPerMWh;
                T.singleBestRoute(i) = string(po.techs{k});
            end
        end
        T.singleBest(i) = best;
        T.mixGain(i) = 1 - po.costPerMWh / best;
        T.portEoutTWh(i) = svc{i}.Eout * 24 * Lmean / 1e6;
    end
end
T.dLocal = P.dLocal;
T.feChargeFeasible = cellfun(@(s) s.feasible,svcFe);
T.h2ChargeFeasible = cellfun(@(s) s.feasible,svcH2);
T.nh3ChargeFeasible = cellfun(@(s) s.feasible,svcNH3);
T.feCycleResidual = cellfun(@(s) s.cycleResidual,svcFe);
T.h2CycleResidual = cellfun(@(s) s.cycleResidual,svcH2);
info.etaFe = etaFe;
info.etaH2 = etaH2;
info.etaNH3 = etaNH3;
info.pin = pin;
info.gwY = gwY;
info.loopL = loopL;
info.etaRef = etaRef;
info.eOut = eOut;
info.svc = svc;
info.svcFe = svcFe;
info.svcH2 = svcH2;
info.svcNH3 = svcNH3;
info.scope = 'Provincial service assessment; donor charging uses its reference surplus per MW mean load; UHV routes use line presence and rating.';
info.th = th;
info.routes = routes;
end

function s = summarize(T, sc, n)
w = T.winner;
s = table(string(sc.name), string(sc.label), 'VariableNames', {'name', 'label'});
s.nFeL = nnz(w == "FeL");
s.nFeX = nnz(w == "FeX");
s.nFeT = nnz(w == "FeT");
s.nH2S = nnz(w == "H2S");
s.nH2T = nnz(w == "H2T");
s.nNH3L = nnz(w == "NH3L");
s.nFe = s.nFeL + s.nFeX + s.nFeT;
s.medD = median(T.D);
s.medFeL = median(T.FeL);
s.medH2T = median(T.H2T);
s.medNH3L = median(T.NH3L, 'omitnan');
s.MtTotal = sum(T.MtWin,'omitnan');                 % Aggregate circulating iron mass by winning route in iron-winning provinces
s.MtThmTotal = sum(T.MtWinThm,'omitnan');
s.MtRefAll = sum(T.MtSP,'omitnan');                  % Reference total for local iron cycles in all provinces (not used for route conclusions)
s.nFeChargeInfeasible = nnz(~T.feChargeFeasible);
s.nNoFeasibleRoute = nnz(w == "infeasible");
if ismember('portOK', T.Properties.VariableNames) && any(T.portOK)
    ms = 0.05;
    if isfield(n, 'portfolio') && isfield(n.portfolio, 'minShare')
        ms = n.portfolio.minShare;
    end
    ok = T.portOK;
    wE = T.portEoutTWh(ok);
    s.nPortProv = nnz(ok);
    s.nFeInPort = nnz(ok & T.shareFe >= ms);           % Number of provinces where iron-based routes supply ≥ minShare of discharge in the optimal portfolio
    s.feSharePort = sum(T.shareFe(ok) .* wE) / max(sum(wE), eps);   % Iron-based share of national storage discharge
    s.nh3SharePort = sum(T.shareNH3(ok) .* wE) / max(sum(wE), eps);
    s.h2SharePort = sum((T.shareH2S(ok) + T.shareH2T(ok)) .* wE) / max(sum(wE), eps);
    s.mixGainMed = median(T.mixGain(ok), 'omitnan');
    s.mixGainWeighted = sum(T.mixGain(ok) .* wE, 'omitnan') / max(sum(wE), eps);
    s.nMixed = nnz(ok & (T.shareFe >= ms) & (T.shareFe <= 1 - ms));   % Number of provinces where iron coexists with other routes
else
    s.nPortProv = 0; s.nFeInPort = NaN; s.feSharePort = NaN; s.nh3SharePort = NaN; s.h2SharePort = NaN;
    s.mixGainMed = NaN; s.mixGainWeighted = NaN; s.nMixed = NaN;
end
s.steelShare = s.MtTotal * 1e6 / n.steel2019;
s.firmTWh = sum(T.firmTWh);
fe = T.winner == "FeL" | T.winner == "FeX";
s.gwFeWin = sum(T.retroGW(fe));
s.retroGW = sum(T.retroGW);
s.assetBn = sum(T.assetBn);
s.assetBnLo = sum(T.assetBnLo);
s.assetBnHi = sum(T.assetBnHi);
s.netAssetBn = s.assetBn - sum(T.retrofitBn);
s.assetCoalBn = sum(T.assetCoalBn);
end

function o = windOdds(n)
o = 1;
if isfield(n.svc, 'windOdds')
    o = n.svc.windOdds;
end
end

function n = applyScenario(n, set)
for k = 1:2:numel(set)
    parts = strsplit(set{k}, '.');
    n.(parts{1}).(parts{2}) = set{k + 1};
end
end

function v = capitalFactor(r, life)
if r == 0
    v = 1 ./ life;
else
    v = r ./ (-expm1(-life .* log1p(r)));
end
end

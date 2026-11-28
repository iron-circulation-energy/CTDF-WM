function e2 = runE2CriticalMass(C, methods, years, seeds, epDir, extra)
%RUNE2CRITICALMASS E2 critical circulating-mass scan.
%   c grid: p.exp.cGridN uniformly spaced points from 0.5·M_LL to 2·M_crit, plus p.exp.cDenseN denser points from 0.8·M_0 to 1.15·M_crit(ε)
%   (geometric-tail transition region; use M_crit if M_crit(ε) is unavailable); merge, sort ascending, and deduplicate. Each point covers all test years × seeds (normal conditions).
%   Uniform points match the old version, allowing direct reuse of cached per-episode results.
%   If p.exp.cGridAbs is nonempty, use that absolute grid instead (adding M_0, M_crit(ε), M_crit, and nominal mass); add dense points as usual (no densification if cDenseN = 0).
%   pF/eventF are plant outage probabilities; forecastExposure is forecast-margin exposure; eventShed/shedMWh are load shedding;
%   plot the event-outage-frequency knee against the geometric-tail calculation with fixed reserved buffers.
%   Bootstrap with years paired across c points defaults to 200 replicates; do not report interannual intervals with fewer than 2 years.
%   methods: struct array with name and factory (@(seed) controller) fields.
%   epDir (optional): per-episode cache directory for resuming (see evalEpisodes); read completed episodes directly.
%   extra (optional): comparator methods evaluated only at selected mass points (struct array with name, factory, cList), saved separately in e2.extra,
%                  paired with main methods at identical mass points, years, and seeds (to test conservation constraints at both ends of the training distribution); excluded from knee estimation and F05.
%   e2.designOpt: each method's minimum-total-cost mass point and cost after including annualized circulating-iron financing cost (c·iron powder price·discount rate),
%                 addressing whether comparative advantage depends on nominal mass: compare every method at its own optimal mass.
%   Output e2: cGrid, episodes (all episode metrics), daily (daily minimum iron margin by method × c × seed, F05),
%            summary (means and confidence intervals by method × c), knee (knee estimates),
%            capacity (M_LL, M_crit, M_crit(ε), M_0, P_F curves), local (local bottleneck counts for c ≥ M_crit).

if nargin < 5
    epDir = '';
end
if nargin < 6
    extra = [];
end
p = C.p;
cm = C.cm;
cGrid = linspace(0.5 * cm.M_LL, 2 * cm.M_crit, p.exp.cGridN);
if isfield(p.exp, 'cGridAbs') && ~isempty(p.exp.cGridAbs)
    an = [cm.M_0, cm.M_eps, cm.M_crit, C.cNominal];          % Add theoretical anchors and nominal mass to the grid for F05 annotations.
    an = an(isfinite(an) & an >= min(p.exp.cGridAbs) & an <= max(p.exp.cGridAbs));
    cGrid = unique(sort([p.exp.cGridAbs(:)', an]));
end
nDense = 8;
if isfield(p.exp, 'cDenseN') && ~isempty(p.exp.cDenseN)
    nDense = p.exp.cDenseN;
end
mHi = cm.M_eps;
if ~(isfinite(mHi) && mHi > cm.M_0)
    mHi = cm.M_crit;
end
if nDense > 0 && isfinite(cm.M_0) && mHi > cm.M_0
    cDense = linspace(0.8 * cm.M_0, 1.15 * mHi, nDense);
    cDense = cDense(cDense > cGrid(1) & cDense < cGrid(end));
    keep = arrayfun(@(c) all(abs(cGrid - c) > 0.005 * (cGrid(end) - cGrid(1))), cDense);
    cGrid = sort([cGrid, cDense(keep)]);
end
Tall = {};
daily = struct('method', {}, 'c', {}, 'minMuFe', {});
for m = 1:numel(methods)
    for s = seeds(:)'
        ctrl = methods(m).factory(s);
        for c = cGrid
            specs = makeEvalSpecs(p, years, s, {'normal'}, c);
            [Rk, T] = evalEpisodes(C.ctx, C.W, specs, ctrl, [], epDir);
            T.method = repmat({methods(m).name}, height(T), 1);
            Tall{end + 1} = T; %#ok<AGROW>
            md = arrayfun(@(r) r.daily.minMuFe, Rk, 'UniformOutput', false);
            daily(end + 1) = struct('method', methods(m).name, 'c', c, 'minMuFe', [md{:}]); %#ok<AGROW>
        end
    end
end
E = vertcat(Tall{:});
% Comparator methods at selected mass points (paired with main methods by year, seed, and mass)
e2.extra = struct('episodes', [], 'summary', [], 'paired', []);
if ~isempty(extra)
    Tx = {};
    for m = 1:numel(extra)
        cx = cGrid(arrayfun(@(c) any(abs(extra(m).cList(:) - c) <= 1e-6 * max(1, c)), cGrid));
        if isempty(cx)
            cx = extra(m).cList(:)';
        end
        for s = seeds(:)'
            ctrl = extra(m).factory(s);
            for c = cx
                specs = makeEvalSpecs(p, years, s, {'normal'}, c);
                [~, T] = evalEpisodes(C.ctx, C.W, specs, ctrl, [], epDir);
                T.method = repmat({extra(m).name}, height(T), 1);
                Tx{end + 1} = T; %#ok<AGROW>
            end
        end
    end
    Ex = vertcat(Tx{:});
    e2.extra.episodes = Ex;
    e2.extra.summary = statsUtils('summaryTable', Ex, {'method', 'c'}, {'pF', 'eventF', 'shedMWh', 'curRate', 'cost'});
    e2.extra.paired = pairedAt(E, Ex, 'M1');
end
e2.cGrid = cGrid;
e2.cNominal = C.cNominal;
e2.episodes = E;
e2.daily = daily;
e2.summary = statsUtils('summaryTable', E, {'method', 'c'}, ...
    {'pF', 'eventF', 'eventShed', 'shedMWh', 'curRate', 'rustBlockMWh', 'cost'});
e2.designOpt = designOptimum(E, p);
% Theoretical curves and knees
cf = linspace(cGrid(1), cGrid(end), 400);
e2.capacity = struct('M_LL', cm.M_LL, 'M_crit', cm.M_crit, 'M_eps', cm.M_eps, 'M_0', cm.M_0, 'eps', cm.eps, ...
    'cFine', cf, 'PF', cm.PF(cf), 'ci', cm.ci);
e2.capacity.referenceOnly=cm.referenceOnly;
e2.capacity.designExact=cm.designExact;
e2.capacity.bufferSpec=cm.bufferSpec;
e2.capacity.boundKind=cm.boundKind;
e2.metricScope='eventF/pF: plant iron starvation; eventShed/shedMWh: realised unserved load.';
[kt1, ~] = statsUtils('knee2seg', cf, cm.PF(cf));
[kt2, ~] = statsUtils('kneeCurv', cf, cm.PF(cf));
e2.knee = struct('method', {}, 'twoSeg', {}, 'twoSegCI', {}, 'curv', {}, 'curvCI', {}, 'theoryTwoSeg', {}, ...
    'theoryCurv', {}, 'devTwoSeg', {}, 'devCurv', {});
rs = RandStream('twister', 'Seed', p.seed + 5);
names = unique(E.method, 'stable');
for m = 1:numel(names)
    sel = strcmp(E.method, names{m});
    Em = E(sel, :);
    y = arrayfun(@(c) mean(Em.eventF(abs(Em.c - c) < 1e-9 * max(1, c)), 'omitnan'), cGrid);
    k1 = statsUtils('knee2seg', cGrid, y);
    k2 = statsUtils('kneeCurv', cGrid, y);
    B = 200;
    if isfield(p.exp,'kneeBootB'), B=p.exp.kneeBootB; end
    kb = nan(B, 2);
    yearIds=unique(Em.year);
    for b = 1:B
        sampledYears=yearIds(randi(rs,numel(yearIds),numel(yearIds),1));
        yb = nan(size(cGrid));
        for q = 1:numel(cGrid)
            v=nan(numel(sampledYears),1);
            for yy=1:numel(sampledYears)
                mask=Em.year==sampledYears(yy) & abs(Em.c-cGrid(q))<1e-9*max(1,cGrid(q));
                v(yy)=mean(Em.eventF(mask),'omitnan');
            end
            yb(q)=mean(v,'omitnan');
        end
        if nnz(~isnan(yb)) >= 4
            kb(b, 1) = statsUtils('knee2seg', cGrid, yb);
            kb(b, 2) = statsUtils('kneeCurv', cGrid, yb);
        end
    end
    e2.knee(m).method = names{m};
    e2.knee(m).twoSeg = k1;
    e2.knee(m).twoSegCI = quantileLin(kb(:, 1), [0.025, 0.975]);
    e2.knee(m).curv = k2;
    e2.knee(m).curvCI = quantileLin(kb(:, 2), [0.025, 0.975]);
    if numel(yearIds)<2
        e2.knee(m).twoSegCI=[NaN NaN]; e2.knee(m).curvCI=[NaN NaN];
    end
    e2.knee(m).theoryTwoSeg = kt1;
    e2.knee(m).theoryCurv = kt2;
    e2.knee(m).devTwoSeg = (k1 - kt1) / kt1;
    e2.knee(m).devCurv = (k2 - kt2) / kt2;
    hiC = Em.c >= cm.M_crit;
    e2.local(m) = struct('method', names{m}, 'localFe', sum(Em.localFe(hiC)), 'localOx', sum(Em.localOx(hiC)), ...
        'localRB', sum(Em.localRB(hiC)), 'episodes', nnz(hiC)); %#ok<AGROW>
end
end

function D = designOptimum(E, p)
% Annualized total cost at each mass point for each method = operating cost (evaluation period annualized) + circulating-iron financing cost c·iron powder price·r; select the minimum;
% also report comparisons at the other method's optimum and at nominal mass. Silo, station, and electrolyzer investments are independent of c and do not affect rankings.
yr = 365 / p.exp.evalDays;
r = p.retire.discount;
meth = unique(E.method, 'stable');
rows = {};
for m = 1:numel(meth)
    Em = E(strcmp(E.method, meth{m}), :);
    cs = unique(Em.c);
    tot = zeros(numel(cs), 1);
    op = zeros(numel(cs), 1);
    for k = 1:numel(cs)
        op(k) = mean(Em.cost(Em.c == cs(k))) * yr;
        tot(k) = op(k) + cs(k) * p.iron.price * r;
    end
    [tb, kb] = min(tot);
    rows(end + 1, :) = {meth{m}, cs(kb), tb, op(kb), cs(kb) * p.iron.price * r}; %#ok<AGROW>
end
D = cell2table(rows, 'VariableNames', {'method', 'cOpt', 'totalAnnual', 'opAnnual', 'ironCapitalAnnual'});
end

function P = pairedAt(E, Ex, ref)
% Paired cost differences (comparator − reference, CNY/evaluation period) and paired t tests at matching years, seeds, and mass points
rows = {};
mx = unique(Ex.method, 'stable');
for m = 1:numel(mx)
    X = Ex(strcmp(Ex.method, mx{m}), :);
    for c = unique(X.c)'
        Xc = X(X.c == c, :);
        Rc = E(strcmp(E.method, ref) & E.c == c, :);
        [ok, ia, ib] = intersect([Xc.year, Xc.seed], [Rc.year, Rc.seed], 'rows');
        if isempty(ok)
            continue;
        end
        dlt = Xc.cost(ia) - Rc.cost(ib);
        n = numel(dlt);
        se = std(dlt) / sqrt(max(n, 1));
        tval = mean(dlt) / max(se, eps);
        pv = NaN;
        if n > 1
            pv = 2 * (1 - tcdfLocal(abs(tval), n - 1));
        end
        rows(end + 1, :) = {mx{m}, ref, c, n, mean(Rc.cost(ib)), mean(Xc.cost(ia)), mean(dlt), ...
            mean(dlt) / max(mean(Rc.cost(ib)), eps), pv}; %#ok<AGROW>
    end
end
if isempty(rows)
    P = table();
    return;
end
P = cell2table(rows, 'VariableNames', {'method', 'ref', 'c', 'n', 'refCost', 'cost', 'dCost', 'dRel', 'pValue'});
end

function v = tcdfLocal(t, df)
% Student t cumulative distribution (without the Statistics Toolbox)
x = df / (df + t ^ 2);
v = 1 - 0.5 * betainc(x, df / 2, 0.5);
end

function D = designSelect(stamps, z)
%DESIGNSELECT Select a design point from designScan results using the "one-standard-error rule" (read cached episodes without rescanning).
%   D = designSelect({'20261106_114007','20261106_122556'})
%   Rule: annualized total cost of each combination = operating cost + charging-side capital annuity + circulating-iron financing cost. With only a few validation years, cost differences smaller than
%   z times the standard error of yearly paired differences (default z = 1) are statistically indistinguishable and treated as tied minima; choose the least annual load shedding among ties.
%   Analogous to the one-standard-error rule in model selection (Breiman et al. 1984; Hastie et al. 2009): choose the more robust candidate among indistinguishable alternatives.
%   Also report the strict total-cost minimum. Write results to config/design_point.mat and redraw F25 (red box: selected point; dashed box: strict minimum).
%   Read yearly episodes for each combination's best candidate from the designScan cache; recompute if missing (approximately 10 s per combination).
setupPaths();
if nargin < 2 || isempty(z)
    z = 1;
end
if ~iscell(stamps), stamps = {stamps}; end
p = params_paper();
p.station.pRedMax = p.station.pRedMax / p.design.pMult;
p.design.pMult = 1;
p = deriveParams(p);
root = fullfile(p.exp.resultsRoot, 'designScan');
T = [];
src = {};
for q = numel(stamps):-1:1                           % Prefer the later scan.
    Tq = readtable(fullfile(root, stamps{q}, 'designScan.csv'));
    if isempty(T)
        keep = true(height(Tq), 1);
    else
        keep = ~ismember([Tq.mult, Tq.cKt], [T.mult, T.cKt], 'rows');
    end
    T = [T; Tq(keep, :)]; %#ok<AGROW>
    src = [src; repmat(stamps(q), nnz(keep), 1)]; %#ok<AGROW>
end
[T, ix] = sortrows(T, {'mult', 'cKt'});
src = src(ix);
C = buildCase(p);
years = p.weather.val;
seed = p.exp.seeds(1);
yr = 365 / p.exp.evalDays;
n = height(T);
ny = numel(years);
opY = nan(n, ny);
shY = nan(n, ny);
mults = unique(T.mult)';
for mlt = mults
    pv = p;
    pv.station.pRedMax = mlt * p.station.pRedMax;
    pv = deriveParams(pv);
    Cv = buildCase(pv, C.W);
    lib = policyLibrary(pv, Cv.topo, Cv.stats, pv.seed);
    for k = find(T.mult == mlt)'
        cand = lib.candidates(:, T.bestCand(k));
        ctrl = makeController('fixed', sprintf('cand%02d', T.bestCand(k)), jointPolicy(lib, cand));
        specs = makeEvalSpecs(pv, years, seed, {'normal'}, T.cKt(k) * 1e3);
        epDir = fullfile(root, src{k}, 'episodes', sprintf('x%g', mlt));
        [~, Te] = evalEpisodes(Cv.ctx, Cv.W, specs, ctrl, [], epDir);
        [~, o] = ismember(years(:), Te.year);
        opY(k, :) = Te.cost(o)' * yr;
        shY(k, :) = Te.shedMWh(o)';
    end
end
fixedK = T.chargeCapexAnnual + T.ironCapitalAnnual;
totY = opY + fixedK;
T.totalAnnualCheck = mean(totY, 2);
[~, b0] = min(T.totalAnnual);
dlt = totY - totY(b0, :);
T.dTotal = mean(dlt, 2);
T.seDiff = std(dlt, 0, 2) / sqrt(ny);
T.seDiff(b0) = 0;
T.tie = T.dTotal <= z * T.seDiff;
T.tie(b0) = true;
T.shedGWh = mean(shY, 2) / 1e3;
cand = find(T.tie);
[~, j] = min(T.shedGWh(cand));
b = cand(j);
design = struct('pMult', T.mult(b), 'cNominal', T.cKt(b) * 1e3, 'kappa', p.station.kappa(1), ...
    'rule', sprintf(['validation years, fixed candidates; least annualised total cost within %g paired standard error ', ...
    '(ties) and, among ties, least unserved load'], z), 'stamp', strjoin(stamps, '+'), 'totalAnnual', T.totalAnnual(b), ...
    'minCostMult', T.mult(b0), 'minCostC', T.cKt(b0) * 1e3);
f = fullfile(fileparts(mfilename('fullpath')), 'config', 'design_point.mat');
save(f, 'design', 'T');
disp(T(T.tie, {'mult', 'cKt', 'pRedMW', 'totalAnnual', 'dTotal', 'seDiff', 'shedGWh', 'bestCurRate'}));
fprintf(['Minimum total cost: ×%g (%.0f MW), %.2f Mt, %.4g CNY/year, unserved energy %.0f GWh/year.\n', ...
    'One-standard-error selection: ×%g (%.0f MW), %.2f Mt, %.4g CNY/year (%.1f%% higher, standard error %.1f%%), unserved energy %.0f GWh/year. Written to %s.\n'], ...
    T.mult(b0), T.pRedMW(b0), T.cKt(b0) / 1e3, T.totalAnnual(b0), T.shedGWh(b0), ...
    T.mult(b), T.pRedMW(b), T.cKt(b) / 1e3, T.totalAnnual(b), 100 * T.dTotal(b) / T.totalAnnual(b0), ...
    100 * T.seDiff(b) / T.totalAnnual(b0), T.shedGWh(b), f);
outDir = fullfile(root, ['select_' char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))]);
mkdir(outDir);
writetable(T, fullfile(outDir, 'designSelect.csv'), 'Encoding', 'UTF-8');
S = plotStyle(p);
setappdata(groot, 'CTDF_keepFigures', true);
try
    F25_designMap(T, p, S, fullfile(outDir, 'F25_designMap'), b0, b);
catch err
    warning('designSelect:fig', 'Could not draw the design figure: %s', err.message);
end
setappdata(groot, 'CTDF_keepFigures', false);
D = struct('design', design, 'table', T, 'dir', outDir);
end

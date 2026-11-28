function dg = runDiagSizing(C, years, seed, mults, epRoot, cList)
%RUNDIAGSIZING Reduction-power scale sweep: multiply total electrolysis + reduction power at each station by mults, rebuild the case, then evaluate all candidate fixed policies on validation years
%   (normal operation, original nominal circulating mass); report the lowest-validation-cost candidate at each scale, its unserved load, supply interruptions, and curtailment, plus means across all candidates.
%   cList (optional, t): circulating-mass grid; default uses only original nominal mass; if supplied, scan every reduction-power × circulating-mass combination.
%   Evaluate fixed policies only, with no training or changes to trained models; diagnose whether unserved load is limited by charging (reduction) capacity or circulating mass.

p0 = C.p;
if nargin < 6 || isempty(cList)
    cList = C.cNominal;
end
rows = {};
for k = 1:numel(mults)
  for c = cList(:)'
    t0 = tic;
    pv = p0;
    pv.station.pRedMax = mults(k) * p0.station.pRedMax;
    pv = deriveParams(pv);
    Cv = buildCase(pv, C.W);
    lib = policyLibrary(pv, Cv.topo, Cv.stats, pv.seed);
    cands = lib.candidates;
    nC = size(cands, 2);
    specs = makeEvalSpecs(pv, years, seed, {'normal'}, c);
    epDir = fullfile(epRoot, sprintf('x%g', mults(k)));       % Episode filenames include c, so different masses may share a directory
    M = zeros(nC, 6);
    for m = 1:nC
        ctrl = makeController('fixed', sprintf('cand%02d', m), jointPolicy(lib, cands(:, m)));
        [~, T] = evalEpisodes(Cv.ctx, Cv.W, specs, ctrl, [], epDir);
        M(m, :) = [mean(T.cost), mean(T.shedMWh), mean(T.eventF, 'omitnan'), mean(T.pF), mean(T.curRate), ...
            mean(T.rustBlockMWh)];
    end
    [~, b] = min(M(:, 1));
    rows(end + 1, :) = {mults(k), c / 1e3, sum(pv.station.pRedMax), sum(pv.station.rhoMax), M(b, 1), M(b, 2), M(b, 3), ...
        M(b, 4), M(b, 5), M(b, 6), mean(M(:, 1)), mean(M(:, 2)), b}; %#ok<AGROW>
    fprintf('Scale ×%g, mass %.0f kt: best candidate %d, cost %.4g CNY, unserved energy %.4g MWh (%.1f min).\n', mults(k), c / 1e3, b, ...
        M(b, 1), M(b, 2), toc(t0) / 60);
  end
end
dg.table = cell2table(rows, 'VariableNames', {'mult', 'cKt', 'pRedMW', 'rhoMaxTpd', 'bestCost', 'bestShedMWh', 'bestEventF', ...
    'bestPF', 'bestCurRate', 'bestRustBlockMWh', 'meanCost', 'meanShedMWh', 'bestCand'});
end

function M = natMonteCarlo(n, N, Cl, R)
%NATMONTECARLO Robustness of national optimal-route rankings to joint uncertainty in retrofit investment, per-cycle losses, reduction hydrogen requirements, and storage-facility investment.
%   M = natMonteCarlo(n, N, Cl, R); R is the baseline natAssess result.
%   Independently sample n.mc.draws parameter sets uniformly over the ranges in n.mc (mt19937ar random stream, seed n.mc.seed):
%     retrofit investment fraction n.mc.retrofitFrac (applied to coal-plant retrofits for both iron and ammonia routes), per-cycle iron loss n.mc.loss,
%     reduction hydrogen requirement κ n.mc.kappa, and iron-powder storage-facility investment n.mc.siloPerT.
%   Pass each parameter set to natAssess as a scenario (same storage-service definition as scenario analysis; compute service once using the baseline reference efficiency and reuse it),
%   writing results to n.outDir/mc without overwriting baseline results.
%   M.prov  By province: baseline optimal route, fraction matching baseline pSame, fraction with an iron-fuel route (FeL/FeX/FeT) optimal pIron, fraction with green ammonia optimal pNH3
%   M.draws By draw: parameters and aggregates (number of provinces where iron fuel is optimal, total circulating iron, retained asset value)
%   Cache results by n.mc and years in n.outDir/national_mc.mat; read directly when parameters and years are unchanged.

cacheFile = fullfile(n.outDir, 'national_mc.mat');
key = struct('mc', n.mc, 'years', Cl.years(:)', 'base', R.winners(:, 1)', 'version', 3);   % version 3: Chongqing and Tibet use representative wind points from neighboring provinces.
if isfile(cacheFile)
    try
        L = load(cacheFile, 'M');
        if isfield(L.M, 'key') && isequaln(L.M.key, key)
            M = L.M;
            fprintf('Reusing cached Monte Carlo results (%d draws).\n', height(M.draws));
            return;
        end
    catch
    end
end
c = n.mc;
rs = RandStream('mt19937ar', 'Seed', c.seed);
u = rand(rs, c.draws, 4);
pick = @(rg, v) rg(1) + (rg(2) - rg(1)) * v;
frac = pick(c.retrofitFrac, u(:, 1));
loss = pick(c.loss, u(:, 2));
kappa = pick(c.kappa, u(:, 3));
silo = pick(c.siloPerT, u(:, 4));
sc = struct('name', {}, 'label', {}, 'set', {});
for k = 1:c.draws
    sc(k).name = sprintf('mc%03d', k);
    sc(k).label = sc(k).name;
    sc(k).set = {'fe.capRetro', frac(k) * n.coal.capex, 'nh3.capRetro', frac(k) * n.coal.capex, ...
        'fe.loss', loss(k), 'fe.kappa', kappa(k), 'fe.siloPerT', silo(k)};
end
nm = n;
nm.scenarios = sc;
nm.outDir = fullfile(n.outDir, 'mc');
nm.quiet = true;
nm.portfolio.enable = false;                       % Monte Carlo checks only single-route rankings; portfolio optimization is solved only for specified scenarios.
fprintf('Monte Carlo: %d parameter draws (retrofit fraction, losses, reduction hydrogen demand, storage-facility investment).\n', c.draws);
Rm = natAssess(nm, N, Cl);
W = Rm.winners;
base = R.winners(:, 1);
iron = W == "FeL" | W == "FeX" | W == "FeT";
M.prov = table(R.T.name, R.T.short, base, mean(W == base, 2), mean(iron, 2), mean(W == "NH3L", 2), ...
    'VariableNames', {'name', 'short', 'baseWinner', 'pSame', 'pIron', 'pNH3'});
s = Rm.scen;
M.draws = table(frac, loss, kappa, silo, s.nFe, s.nNH3L, s.nH2S + s.nH2T, s.MtTotal, s.assetBn, ...
    'VariableNames', {'retrofitFrac', 'loss', 'kappa', 'siloPerT', 'nFe', 'nNH3', 'nH2', 'MtTotal', 'assetBn'});
q = @(x) quantile(x, [0.05, 0.5, 0.95]);
M.nFeQ = q(M.draws.nFe);
M.assetQ = q(M.draws.assetBn);
M.MtQ = q(M.draws.MtTotal);
M.key = key;
writetable(M.prov, fullfile(n.outDir, 'national_mc_provinces.csv'), 'Encoding', 'UTF-8');
writetable(M.draws, fullfile(n.outDir, 'national_mc_draws.csv'), 'Encoding', 'UTF-8');
save(cacheFile, 'M');
fprintf(['Monte Carlo (%d draws): iron-leading provinces %.0f (5%%–95%%: %.0f–%.0f); ', ...
    'median share of provinces retaining the baseline winning route %.0f%%; retained asset value %.0f × 10^8 CNY (%.0f–%.0f).\n'], ...
    c.draws, M.nFeQ(2), M.nFeQ(1), M.nFeQ(3), 100 * median(M.prov.pSame), M.assetQ(2), M.assetQ(1), M.assetQ(3));
end

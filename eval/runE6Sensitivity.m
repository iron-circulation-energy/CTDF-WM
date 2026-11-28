function e6 = runE6Sensitivity(p, W, refId, years, seeds, varDir)
%RUNE6SENSITIVITY E6 sensitivity analysis and conditions for spatial decoupling.
%   One-factor sensitivity: low/high levels for each factor in p.exp.sens (round-trip efficiency, reduction hydrogen demand, transport mode, distance, retrofit cost,
%   carbon price, hydrogen price); rebuild each case and statistics, selecting nominal circulating iron mass by the same design rule (M_crit(ε) or M_crit),
%   run the retrofit case with the M0 reference policy (same joint-policy index refId; parameters expressed in statistical units adapt to each variant),
%   then compute the retirement counterfactual and report retained asset value and supply-interruption probability.
%   2D heatmap: actual round-trip-efficiency multiplier × freight-rate multiplier (p.exp.heatN × p.exp.heatN; see applyVariant 'roundtrip' for the efficiency-multiplier definition).
%   Transport economics: rail/water freight cost per kWh c^tr·d·(1 + m_Ox)/(η^st·h_Fe·1000) (CNY/kWh, including oxide return freight,
%   where m_Ox is the oxide-to-iron-equivalent mass ratio) versus distance d, compared with UHV transmission cost u_0 + u_1·d/1000 to find break-even distance.
%   Note: E6 consistently uses M0 for retrofit cases (learned models are trained only on baseline physical parameters and not retrained for variants); carbon and hydrogen prices also affect inner dispatch, requiring resimulation.
%   Optional varDir for resuming: save each variant's results (rv, pf, and retirement cache) under varDir as base.mat,
%   sens_<factor name>_<level index>.mat (with _rte for round-trip efficiency), heatRTE_<a>_<b>.mat (heatmap cell indices); load existing variants without rebuilding or rerunning.
%   All variant controllers share the name M0, so E6 does not use per-episode caching (evalEpisodes epDir).
%   Output e6: base, tornado (table), heat (grid and matrices), breakeven.

if nargin < 6
    varDir = '';
end
if ~isempty(varDir) && ~exist(varDir, 'dir')
    mkdir(varDir);
end
[rvB, pfB, cacheB] = cachedVariant(varDir, 'base', p, W, struct(), refId, years, seeds, struct());
e6.base = struct('RV', rvB, 'pF', pfB);
rows = cell(0, 8);
for k = 1:numel(p.exp.sens)
    f = p.exp.sens(k);
    lv = {f.lo, f.hi};
    rv = zeros(1, 2);
    pf = zeros(1, 2);
    for h = 1:2
        [pv, over] = applyVariant(p, f.name, f.kind, lv{h});
        cache = struct();
        if any(strcmpi(f.name, {'roundtrip', 'kappa', 'mode', 'distance', 'retrofit', 'h2'}))
            cache = cacheB;                         % Retirement case depends only on weather, load, backup cost, and alternative-capacity parameters
        end
        tag = sprintf('sens_%s_%d', regexprep(f.name, '[^A-Za-z0-9]', '_'), h);
        if strcmpi(f.name, 'roundtrip')
            tag = [tag, '_rte'];                    % Round-trip efficiency uses the actual multiplier (do not reuse old caches that multiplied both ends)
        end
        [rv(h), pf(h)] = cachedVariant(varDir, tag, pv, W, over, refId, years, seeds, cache);
    end
    rows(end + 1, :) = {f.name, f.label, num2str(f.lo), num2str(f.hi), rv(1), rv(2), pf(1), pf(2)}; %#ok<AGROW>
end
e6.tornado = cell2table(rows, 'VariableNames', {'Factor', 'Label', 'Low', 'High', 'RVlow', 'RVhigh', 'pFlow', 'pFhigh'});
% Heatmap
nH = p.exp.heatN;
gR = linspace(p.exp.heatRoundtrip(1), p.exp.heatRoundtrip(2), nH);
gT = linspace(p.exp.heatTransport(1), p.exp.heatTransport(2), nH);
RV = zeros(nH);
PF = zeros(nH);
for a = 1:nH
    for b = 1:nH
        pv = applyVariant(p, 'roundtrip', 'scale', gR(a));
        pv = applyVariant(pv, 'transport', 'scale', gT(b));
        [RV(a, b), PF(a, b)] = cachedVariant(varDir, sprintf('heatRTE_%d_%d', a, b), pv, W, struct(), refId, years, ...
            seeds, cacheB);
    end
end
e6.heat = struct('roundtrip', gR, 'transport', gT, 'RV', RV, 'pF', PF);
% Transport economics and break-even distance
d = linspace(0, p.exp.breakevenMaxKm, 200);
eta = mean(p.plant.etaSt);
mOx = p.iron.oxMassRatio;
perKwh = @(cost) cost * d * (1 + mOx) / (eta * p.iron.hFe * 1000);
uhv = p.transport.uhvCostPerKwh + p.transport.uhvCostPer1000km * d / 1000;
be = @(cost) breakevenKm(p.transport.uhvCostPerKwh, cost * (1 + mOx) / (eta * p.iron.hFe * 1000), ...
    p.transport.uhvCostPer1000km / 1000);
e6.breakeven = struct('d', d, 'rail', perKwh(p.transport.railCost), 'water', perKwh(p.transport.waterCost), ...
    'uhv', uhv, 'dRail', be(p.transport.railCost), 'dWater', be(p.transport.waterCost), 'eta', eta, 'mOx', mOx);
% Seasonal firm-supply accounting: UHV transmits only during deficits; recover line investment at actual utilization hours (transmission tariff × design utilization hours / actual utilization hours);
% oxide returns use empty backhaul vehicles (freight rate × backhaulFrac). Also report break-even distance versus line utilization hours.
e6c = struct('uhvRefHours', 5000, 'uhvHours', 2000, 'backhaulFrac', 1);
if isfield(p, 'retire') && isfield(p.retire, 'e6')
    fn = fieldnames(p.retire.e6);
    for k = 1:numel(fn)
        e6c.(fn{k}) = p.retire.e6.(fn{k});
    end
end
slope = @(cost, back) cost * (1 + back * mOx) / (eta * p.iron.hFe * 1000);   % CNY/kWh/km
uFirm = @(h) p.transport.uhvCostPerKwh * e6c.uhvRefHours / h;
hGrid = [1000 1500 2000 3000 4000 5000];
e6.breakeven.firm = struct('uhvRefHours', e6c.uhvRefHours, 'uhvHours', e6c.uhvHours, 'backhaulFrac', e6c.backhaulFrac, ...
    'uhv', uFirm(e6c.uhvHours), ...
    'dRail', breakevenKm(uFirm(e6c.uhvHours), slope(p.transport.railCost, e6c.backhaulFrac), 0), ...
    'dWater', breakevenKm(uFirm(e6c.uhvHours), slope(p.transport.waterCost, 1), 0), ...
    'hours', hGrid, ...
    'dRailH', arrayfun(@(h) breakevenKm(uFirm(h), slope(p.transport.railCost, e6c.backhaulFrac), 0), hGrid), ...
    'dWaterH', arrayfun(@(h) breakevenKm(uFirm(h), slope(p.transport.waterCost, 1), 0), hGrid));
end

function [rv, pf, cache] = cachedVariant(varDir, tag, pv, W, over, refId, years, seeds, cache)
% Single variant (resumable): if varDir is nonempty and <tag>.mat exists, load rv, pf, and retirement cache; otherwise construct the case,
% run retrofit and retirement cases, and save (temporary file then rename prevents corrupt result files after interruption)
f = '';
if ~isempty(varDir)
    f = fullfile(varDir, [tag, '.mat']);
    if isfile(f)
        try
            L = load(f, 'rv', 'pf', 'cache');
            rv = L.rv;
            pf = L.pf;
            cache = L.cache;
            return;
        catch
            % Corrupt file: rerun and overwrite
        end
    end
end
C = buildCase(pv, W);
[rv, pf, cache] = evalVariant(C, over, refId, years, seeds, cache);
if ~isempty(f)
    tmp = fullfile(varDir, [tag, '.tmp.mat']);
    save(tmp, 'rv', 'pf', 'cache');
    movefile(tmp, f, 'f');
end
end

function [rv, pf, cache] = evalVariant(C, over, refId, years, seeds, cache)
lib = policyLibrary(C.p, C.topo, C.stats, C.p.seed);
w0 = jointPolicy(lib, refId);
fac = @(s) makeController('fixed', 'M0', w0);
opts = over;
opts.foresightDays = Inf;                    % Sensitivity uses perfect foresight only (consistent with the original E6 setup, avoiding repeated rolling-dispatch calculations for each variant)
if ~isempty(fieldnames(cache))
    opts.cache = cache;
end
e1 = runE1Retirement(C, fac, years, seeds, opts);
rv = e1.res.RV;
pf = e1.retro.pF;
cache = e1.res.cache;
end

function d = breakevenKm(u0, aIron, u1)
% Break-even distance between iron freight per unit energy aIron·d and UHV u0 + u1·d: d* = u0/(aIron − u1).
% If the slope difference is nonpositive, the lines do not intersect at a positive distance (iron transport is always cheaper, or never worse if UHV fixed cost is zero); return Inf.
ds = aIron - u1;
if ds > 0 && u0 >= 0
    d = u0 / ds;
elseif u0 <= 0 && ds >= 0
    d = 0;
else
    d = Inf;
end
end

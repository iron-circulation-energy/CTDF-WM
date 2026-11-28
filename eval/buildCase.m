function C = buildCase(p, W, seedStats)
%BUILDCASE Construct a case from parameters: topology, state indices, closed-loop turnover time, weather years, training-year statistics, context, and critical mass.
%   If W is empty, call genWeatherYears(p, p.seed). Statistics use training years only (p.weather.train).
%   Nominal total circulating iron mass cNominal: p.stats.cNominalMode = 'eps' uses M_crit(ε), 'crit' uses M_crit, 'fixed' uses p.stats.cNominalFixed (design point).
%   Output C: p, topo, idx, Tl, W, stats, ctx, cm, cNominal.

if nargin < 2 || isempty(W)
    W = genWeatherYears(p, p.seed);
end
if nargin >= 3 && ~isempty(seedStats)
    p.seed = seedStats;
end
topo = buildTopology(p);
idx = buildStateIndex(topo);
Tl = computeTloop(topo, p);
stats = estimateStats(W, p.weather.train, p, Tl);
ctx = buildContext(p, topo, idx, Tl, stats);
cm = criticalMass(stats, Tl, p);
C.p = p;
C.topo = topo;
C.idx = idx;
C.Tl = Tl;
C.W = W;
C.stats = stats;
C.ctx = ctx;
C.cm = cm;
switch lower(p.stats.cNominalMode)
    case 'eps'
        if ~isfinite(cm.M_eps)
            error('buildCase:unidentifiedTail', ['No finite risk-calibrated mass is identified: low-renewable transitions or exits are missing. ' ...
                'Provide more independent training weather; do not clip q below one to manufacture a finite bound.']);
        end
        C.cNominal = cm.M_eps;
    case 'crit'
        C.cNominal = cm.M_crit;
    case 'fixed'
        C.cNominal = p.stats.cNominalFixed;
    otherwise
        error('buildCase:cNominal', 'Unknown cNominalMode %s.', p.stats.cNominalMode);
end
end

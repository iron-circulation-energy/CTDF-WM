function lib = policyLibrary(p, topo, stats, seed)
%POLICYLIBRARY Parameterized base-stock policy library.
%   Agents: each plant, each reduction station, and one logistics agent. Each agent type's sublibrary contains four named prototypes
%   (conservative iron hoarding, aggressive generation, balanced, base-stock) plus Latin-hypercube samples (p.policy.nLhs).
%   Parameters (units): (the fifth named prototype, anticipatory, uses forward replenishment; other named prototypes use fwd = 0)
%     Plants   kRes (reserve, low-wind/solar days in units of δ̄^D_i), band (transition band, low-wind/solar days), thNH3 (co-firing threshold, reserve fraction)
%     Stations kapRho (planned reduction fraction), kOx (oxide target, surplus days in units of δ̄^U_j)
%     Logistics omega (plant replenishment target, low-wind/solar days), psi (return fraction), hubDays (hub turnover inventory, days),
%            fwd (forward replenishment coefficient: add fwd × predicted required iron burn over the next H days to the plant replenishment target, H = ⌈T_loop⌉)
%   Joint-policy ID id = [plant sublibrary IDs(nP); station sublibrary IDs(nR); logistics sublibrary ID],
%   policy embedding concatenates sublibrary parameters normalized by their ranges (dimension 3·nP + 2·nR + 4).
%   lib.candidates contains GPI candidate joint policies (uniform prototypes + p.ctdf.nRandCand random combinations, fixed seed).

if nargin < 4
    seed = p.seed;
end
rg = p.policy.ranges;
kB = max(4, round(quantileLin(stats.Druns, 0.9)));
names = {'conservative', 'aggressive', 'balanced', 'basestock', 'anticipatory'};
plantProto = [20, 4, 0.8; 0, 1, 0.0; 8, 3, 0.4; kB, 2, 0.5; kB, 2, 0.5];
stationProto = [1.0, 12; 1.0, 5; 1.0, 8; 1.0, 10; 1.0, 10];
logProto = [22, 1.0, 3, 0; 6, 1.0, 1, 0; 12, 0.8, 2, 0; kB, 1.0, 2, 0; kB, 1.0, 2, 1.0];

rs = RandStream('twister', 'Seed', seed + 101);
nL = p.policy.nLhs;
plantLhs = lhsScaled(nL, [rg.kRes; rg.band; rg.thNH3], rs);
stationLhs = lhsScaled(nL, [rg.kapRho; rg.kOx], rs);
logLhs = lhsScaled(nL, [rg.omega; rg.psi; rg.hubDays; rg.fwd], rs);
lhsNames = arrayfun(@(m) sprintf('lhs%d', m), 1:nL, 'UniformOutput', false);

lib.names = [names, lhsNames];
lib.plant = array2table([plantProto; plantLhs], 'VariableNames', {'kRes', 'band', 'thNH3'});
lib.station = array2table([stationProto; stationLhs], 'VariableNames', {'kapRho', 'kOx'});
lib.logistics = array2table([logProto; logLhs], 'VariableNames', {'omega', 'psi', 'hubDays', 'fwd'});
lib.nOpt = numel(lib.names);
lib.nP = topo.nP;
lib.nR = topo.nR;
lib.nAgents = topo.nP + topo.nR + 1;
lib.ranges = rg;
lib.dimEmb = 3 * topo.nP + 2 * topo.nR + 4;
lib.kB = kB;

% GPI candidates: uniform prototypes + random combinations
aligned = zeros(lib.nAgents, numel(names));
for m = 1:numel(names)
    aligned(:, m) = m;
end
nRand = p.ctdf.nRandCand;
randC = randi(rs, lib.nOpt, lib.nAgents, nRand);
lib.candidates = unique([aligned, randC]', 'rows', 'stable')';
lib.alignedIds = aligned;
end

function X = lhsScaled(n, ranges, rs)
% Latin-hypercube sampling: divide each dimension into n strata, jitter uniformly within strata, and permute dimensions independently.
d = size(ranges, 1);
X = zeros(n, d);
if n == 0
    return;
end
for j = 1:d
    perm = randperm(rs, n);
    u = (perm' - rand(rs, n, 1)) / n;
    X(:, j) = ranges(j, 1) + u * (ranges(j, 2) - ranges(j, 1));
end
end

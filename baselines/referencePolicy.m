function out = referencePolicy(ctx, W, lib, valYears, c, seeds)
%REFERENCEPOLICY M0 reference policy: the fixed base-stock policy with the lowest mean validation cost among the policy library's candidate joint policies (for E2).
%   Candidates are lib.candidates (uniform prototypes + random combinations); each is evaluated over normal-operation episodes for validation years × seeds,
%   and selected by mean total cost (validation years only; no test years are used).
%   Output out: w (selected joint policy), id, table (each candidate's mean cost, supply interruption probability, unserved load, and curtailment rate), name.

p = ctx.p;
cands = lib.candidates;
nC = size(cands, 2);
specs = makeEvalSpecs(p, valYears, seeds, {'normal'}, c);
meanCost = zeros(nC, 1);
pF = zeros(nC, 1);
shed = zeros(nC, 1);
curR = zeros(nC, 1);
names = cell(nC, 1);
for m = 1:nC
    names{m} = candidateName(lib, cands(:, m));
    ctrl = makeController('fixed', names{m}, jointPolicy(lib, cands(:, m)));
    [~, T] = evalEpisodes(ctx, W, specs, ctrl);
    meanCost(m) = mean(T.cost);
    pF(m) = mean(T.pF);
    shed(m) = mean(T.shedMWh);
    curR(m) = mean(T.curRate);
end
[~, b] = min(meanCost);
out.id = cands(:, b);
out.w = jointPolicy(lib, out.id);
out.name = names{b};
out.table = table(names, meanCost, pF, shed, curR, 'VariableNames', {'Candidate', 'MeanCost', 'pF', 'ShedMWh', 'CurRate'});
end

function s = candidateName(lib, id)
if all(id == id(1)) && id(1) <= numel(lib.names)
    s = lib.names{id(1)};
else
    s = ['mix[' sprintf('%d', id) ']'];
end
end

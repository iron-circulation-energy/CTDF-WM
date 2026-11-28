function [id, out] = gpiSelectCRN(model, obs, ctx, lib, opts)
%GPISELECTCRN Daily risk-aware GPI selection, estimating candidate values with common random numbers (riskValueCRN).
%   opts fields:
%     mode       'central': w* = argmax_w [Q̃_w(s) + b_w − λ·R_w(s)], with candidate set lib.candidates;
%                'distributed': start from the current day's centralized optimum; in plant → reduction station → logistics order, each agent holds the other agents' choices fixed,
%                selects only from its local sublibrary, using system value and its own node risk (plant R^Fe_i, station R^Ox_j, logistics max_i R^Fe_i),
%                and performs one round of best responses (as in gpiSelect); all evaluations within a day share the same source samples.
%     lambda、K、rs
%     offset     1×nCand value-calibration offsets b_w (only for 'central', default 0; see CalibStore)
%     riskMode   'ghm' (default) or 'stepwise'; gammaEval and Tcap are 'stepwise' parameters.
%     safeZ, baseId  Safe improvement (only for 'central'): baseId is the candidate index column for the fixed baseline policy (M0); retain the baseline if the best candidate's
%                predicted gain over it does not exceed safeZ paired standard errors; safeZ = 0 (default) disables this.
%   Output out: selected (id, Q, R), central (Q, R, score, best), nEval.

mode = lower(getf(opts, 'mode', 'central'));
lambda = getf(opts, 'lambda', 0);
K = getf(opts, 'K', model.cfg.K);
rs = getf(opts, 'rs', RandStream('twister', 'Seed', 1));
rmode = getf(opts, 'riskMode', 'ghm');
ropt = struct('mode', rmode, 'gammaEval', getf(opts, 'gammaEval', 0.99), 'Tcap', getf(opts, 'Tcap', 200));
if strcmpi(rmode, 'ghm')
    ropt.X0 = sampleSource(model.meta, model.norm.n, model.norm.matScale, K, model.cfg, rs);
end
cands = lib.candidates;
E = embeddingsFromIds(lib, cands);
rv = riskValueCRN(model, obs.s, obs.c, E, ctx, rs, K, ropt);
offset = getf(opts, 'offset', []);
if isempty(offset) || ~strcmp(mode, 'central')
    offset = zeros(1, size(cands, 2));
end
score = rv.Q + reshape(offset, 1, []) - lambda * rv.R;
[~, b] = max(score);
% Safe improvement anchored to the fixed policy selected on validation data: deviate from the baseline only if the best candidate's predicted gain exceeds safeZ paired standard errors.
% (Pair samples under common random numbers; standard error = std(Q̃_b,k − Q̃_0,k)/√K.) safeZ = 0 recovers the original rule.
safeZ = getf(opts, 'safeZ', 0);
baseId = getf(opts, 'baseId', []);
out.safe = struct('gated', false, 'gain', NaN, 'se', NaN);
if safeZ > 0 && ~isempty(baseId) && strcmp(mode, 'central')
    i0 = find(all(cands == baseId(:), 1), 1);
    if ~isempty(i0) && b ~= i0
        g = score(b) - score(i0);
        se = std(rv.Qk(:, b) - rv.Qk(:, i0)) / sqrt(size(rv.Qk, 1));
        out.safe = struct('gated', g < safeZ * se, 'gain', g, 'se', se);
        if g < safeZ * se
            b = i0;
        end
    end
end
id = cands(:, b);
out.central = struct('Q', rv.Q, 'R', rv.R, 'score', score, 'best', b);
out.selected = struct('id', id, 'Q', rv.Q(b), 'R', rv.R(b));
out.nEval = size(cands, 2);
if strcmp(mode, 'distributed')
    cur = id;
    nP = lib.nP;
    nR = lib.nR;
    for a = 1:lib.nAgents
        ids = repmat(cur, 1, lib.nOpt);
        ids(a, :) = 1:lib.nOpt;
        rva = riskValueCRN(model, obs.s, obs.c, embeddingsFromIds(lib, ids), ctx, rs, K, ropt);
        if a <= nP
            localRisk = rva.nodeFe(a, :);
        elseif a <= nP + nR
            localRisk = rva.nodeOx(a - nP, :);
        else
            localRisk = max(rva.nodeFe, [], 1);
        end
        [~, ob] = max(rva.Q - lambda * localRisk);
        cur(a) = ob;
        out.selected = struct('id', cur, 'Q', rva.Q(ob), 'R', rva.R(ob));
        out.nEval = out.nEval + lib.nOpt;
    end
    id = cur;
end
out.id = id;
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

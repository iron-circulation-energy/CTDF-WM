function [id, out] = gpiSelect(model, obs, ctx, lib, opts)
%GPISELECT Risk-aware generalized policy improvement: w* = argmax_w [Q̃_w(s) − λ·R_w(s)].
%   Centralized (opts.mode = 'central'): evaluate lib.candidates and select the maximum.
%   Distributed ('distributed'): start from today's centralized optimum; in order, plants → reduction stations → logistics,
%   each agent holds others' choices fixed and selects within its local sublibrary, using system value (shared reward) and its node risk:
%     plant i: Q̃ − λ·R^Fe_i; reduction station j: Q̃ − λ·R^Ox_j; logistics agent: Q̃ − λ·max_i R^Fe_i (shared node risk);
%   perform one round of best responses. The world model is shared and centrally trained (CTDE).
%   Physical quantities support reward revaluation under a fixed transition kernel; if prices change inner dispatch, the kernel changes and must be revalidated.
%   opts fields: mode, lambda, K, rs, riskMode ('ghm' or 'stepwise'), gammaEval, Tcap, prevId.

if nargin < 5
    opts = struct();
end
mode = getf(opts, 'mode', model.cfg.gpiMode);
lambda = getf(opts, 'lambda', model.cfg.lambda);
rs = getf(opts, 'rs', RandStream('twister', 'Seed', 1));
ropt = struct('K', getf(opts, 'K', model.cfg.K), 'mode', getf(opts, 'riskMode', 'ghm'), ...
    'gammaEval', getf(opts, 'gammaEval', 0.99), 'Tcap', getf(opts, 'Tcap', 200));
s = obs.s;
c = obs.c;
cands = lib.candidates;
E = embeddingsFromIds(lib, cands);
rv = riskValue(model, s, c, E, ctx, rs, ropt);
score = rv.Q - lambda * rv.R;
[~, b] = max(score);
id = cands(:, b);
out.central = struct('Q', rv.Q, 'R', rv.R, 'score', score, 'best', b);
out.nEval = size(cands, 2);
out.selected = struct('id',id,'Q',rv.Q(b),'R',rv.R(b));
out.lastResponse = struct('Q',rv.Q,'R',rv.R,'chosen',b);
if strcmpi(mode, 'distributed')
    cur = id;
    out.initialResponseId = cur;
    nP = lib.nP;
    nR = lib.nR;
    for a = 1:lib.nAgents
        ids = repmat(cur, 1, lib.nOpt);
        ids(a, :) = 1:lib.nOpt;
        rva = riskValue(model, s, c, embeddingsFromIds(lib, ids), ctx, rs, ropt);
        if a <= nP
            localRisk = rva.nodeFe(a, :);
        elseif a <= nP + nR
            localRisk = rva.nodeOx(a - nP, :);
        else
            localRisk = max(rva.nodeFe, [], 1);
        end
        [~, ob] = max(rva.Q - lambda * localRisk);
        cur(a) = ob;
        out.selected = struct('id',cur,'Q',rva.Q(ob),'R',rva.R(ob));
        out.lastResponse = struct('Q',rva.Q,'R',rva.R,'chosen',ob);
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

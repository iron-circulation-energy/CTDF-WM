function rv = riskValueCRN(model, s, c, candEmb, ctx, rs, K, opts)
%RISKVALUECRN Candidate values and outage risks under common random numbers (same estimator as riskValue).
%   All candidates share the same random numbers, changing only policy condition w, so most sampling noise in candidate value differences Q̃_w − Q̃_w′
%   cancels; each candidate's Q̃ remains an unbiased Monte Carlo estimate. The model and training are unchanged; only decision-time sampling changes.
%   opts (optional):
%     mode       'ghm' (default, CTDF-WM, flow without conservation, and component ablations) or 'stepwise' (stepwise M3 one-step-model rollout)
%     X0         D×K source samples (model coordinates); use directly if supplied (shared across multiple evaluations within one day; see distributed mode in gpiSelectCRN)
%     gammaEval, Tcap   Discount and truncation steps in 'stepwise' mode
%   Output fields match riskValue: Q, R, nodeFe, nodeOx, gamma, theta; additionally Qk (value of each common sample, K×C).

if nargin < 8
    opts = struct();
end
C = size(candEmb, 2);
cfg = model.cfg;
mode = getf(opts, 'mode', 'ghm');
switch lower(mode)
    case 'ghm'
        X0 = getf(opts, 'X0', []);
        if isempty(X0)
            X0 = sampleSource(model.meta, model.norm.n, model.norm.matScale, K, cfg, rs);   % D×K (model coordinates)
        end
        X0in = repmat(double(gather(X0)), 1, C);                     % Column (m−1)·K + k = common sample k
        smp = sampleGHM(model, repmat(s, 1, C), c, candEmb, K, rs, [], X0in);   % D×K×C
        gamma = model.gammaFinal;
    case 'stepwise'
        gamma = getf(opts, 'gammaEval', 0.99);
        smp = stepwiseRolloutCRN(model, s, c, candEmb, K, gamma, getf(opts, 'Tcap', 200), rs);
    otherwise
        error('riskValueCRN:mode', 'Unknown mode %s.', mode);
end
D = size(smp, 1);
Sflat = reshape(smp, D, K * C);
prices = struct('carbon', s(ctx.L.xi.carbon), 'h2', s(ctx.L.xi.h2));
r = stateReward(Sflat, ctx, prices);
[muFe, muOx] = computeMargins(Sflat, ctx, ctx.margin);
st = ctx.stats;
th = cfg.varthetaDays * max(mean(st.deltaDbarP), 1e-6);
thOx = cfg.varthetaDays * max(mean(st.deltaUbarR), 1e-6);
sig = @(v) 1 ./ (1 + exp(-v));
rv.Qk = reshape(r, K, C) / (1 - gamma);             % Values of common samples (K×C), for the standard error of paired comparisons
rv.Q = mean(rv.Qk, 1);
rv.R = mean(reshape(sig(-min(muFe, [], 1) / th), K, C), 1);
nP = size(muFe, 1);
nR = size(muOx, 1);
rv.nodeFe = reshape(mean(reshape(sig(-muFe / th), nP, K, C), 2), nP, C);
rv.nodeOx = reshape(mean(reshape(sig(-muOx / thOx), nR, K, C), 2), nR, C);
rv.gamma = gamma;
rv.theta = th;
end

function smp = stepwiseRolloutCRN(model1, s, c, candEmb, K, gamma, Tcap, rs)
% Stepwise rollout (common random numbers): share the K rollout lengths T ~ Geometric(1 − γ) (T ≥ 1, truncated at Tcap) and source samples at every step
% across all candidates, changing only policy conditions; otherwise identical to riskValue's stepwiseRollout.
C = size(candEmb, 2);
D = numel(s);
U = rand(rs, 1, K);
T = 1 + floor(log(max(U, realmin)) / log(gamma));
T = min(max(T, 1), Tcap);
TT = repmat(T, 1, C);                         % Column (m−1)·K + k = rollout k for candidate m
cur = repmat(s, 1, K * C);
wR = repelem(candEmb, 1, K);
fin = zeros(D, K * C);
params = prepareGHMParams(model1, model1.ema);
for step = 1:max(T)
    actK = T >= step;
    act = repmat(actK, 1, C);
    X0 = double(gather(sampleSource(model1.meta, model1.norm.n, model1.norm.matScale, nnz(actK), model1.cfg, rs)));
    X0in = repmat(X0, 1, C);
    nxt = sampleGHM(model1, cur(:, act), c, wR(:, act), 1, rs, params, X0in);
    cur(:, act) = reshape(nxt, D, []);
    done = TT == step;
    fin(:, done) = cur(:, done);
end
smp = reshape(fin, D, K, C);
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function rv = riskValue(model, s, c, candEmb, ctx, rs, opts)
%RISKVALUE Candidate-policy values and supply interruption risks.
%   For each candidate w, sample K future states X^(m) from the world model:
%     Q̃_w = mean_m r(X^(m)) /(1 − γ), with r(X) calculated from physical quantities and price weights;
%     R_w = mean_m σ(−min_i μ^Fe_i(X^(m)) / ϑ), where σ is Sigmoid and ϑ = varthetaDays·mean_i δ̄^D_i;
%   also return sample means of each plant's risk σ(−μ^Fe_i/ϑ) and each station's oxide-blocking risk σ(−μ^Ox_j/ϑ_Ox) (for distributed execution).
%   opts.mode = 'ghm' (default, CTDF-WM / M4) or 'stepwise' (M3: roll out the one-step model,
%   T ~ Geometric(1 − γ_eval), truncated at Tcap, applying the same terminal projection each step).
%   s: D×1 raw state; candEmb: dimW×C.

if nargin < 7
    opts = struct();
end
K = getf(opts, 'K', model.cfg.K);
mode = getf(opts, 'mode', 'ghm');
C = size(candEmb, 2);
switch mode
    case 'ghm'
        gamma = model.gammaFinal;
        smp = sampleGHM(model, repmat(s, 1, C), c, candEmb, K, rs);      % D×K×C
    case 'stepwise'
        gamma = getf(opts, 'gammaEval', 0.99);
        Tcap = getf(opts, 'Tcap', 200);
        smp = stepwiseRollout(model, s, c, candEmb, K, gamma, Tcap, rs);
    otherwise
        error('riskValue:mode', 'Unknown mode %s.', mode);
end
D = size(smp, 1);
Sflat = reshape(smp, D, K * C);
prices = getf(opts, 'prices', struct('carbon', s(ctx.L.xi.carbon), 'h2', s(ctx.L.xi.h2)));
r = stateReward(Sflat, ctx, prices);
marginSpec=getf(opts,'marginSpec',ctx.margin);
[muFe, muOx] = computeMargins(Sflat, ctx, marginSpec);
st = ctx.stats;
th = model.cfg.varthetaDays * max(mean(st.deltaDbarP), 1e-6);
thOx = model.cfg.varthetaDays * max(mean(st.deltaUbarR), 1e-6);
sig = @(v) 1 ./ (1 + exp(-v));
riskAll = sig(-min(muFe, [], 1) / th);
rv.Q = mean(reshape(r, K, C), 1) / (1 - gamma);
rv.R = mean(reshape(riskAll, K, C), 1);
nP = size(muFe, 1);
nR = size(muOx, 1);
rv.nodeFe = squeeze(mean(reshape(sig(-muFe / th), nP, K, C), 2));
rv.nodeOx = squeeze(mean(reshape(sig(-muOx / thOx), nR, K, C), 2));
if nP == 1
    rv.nodeFe = reshape(rv.nodeFe, 1, C);
end
if nR == 1
    rv.nodeOx = reshape(rv.nodeOx, 1, C);
end
rv.gamma = gamma;
rv.theta = th;
rv.marginKind = getf(marginSpec,'kind','unspecified_affine');
if getf(opts, 'keepSamples', false)
    rv.samples = smp;
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function smp = stepwiseRollout(model1, s, c, candEmb, K, gamma, Tcap, rs)
% Stepwise rollout: from s, sample T consecutive steps with the one-step model (T ~ Geometric(1 − γ), T ≥ 1, truncated at Tcap), and take S_T.
C = size(candEmb, 2);
D = numel(s);
Mtot = C * K;
U = rand(rs, 1, Mtot);
T = 1 + floor(log(max(U, realmin)) / log(gamma));
T = min(max(T, 1), Tcap);
cur = repmat(s, 1, Mtot);
wR = repelem(candEmb, 1, K);
fin = zeros(D, Mtot);
params = prepareGHMParams(model1, model1.ema);
for step = 1:max(T)
    act = T >= step;
    nxt = sampleGHM(model1, cur(:, act), c, wR(:, act), 1, rs, params);
    cur(:, act) = reshape(nxt, D, []);
    done = T == step;
    fin(:, done) = cur(:, done);
end
smp = reshape(fin, D, K, C);
end

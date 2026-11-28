function [smp, rawX] = sampleGHM(model, S, c, wEmb, K, rs, params, X0in)
%SAMPLEGHM Sample future states from the geometric-horizon model m^{π_w}(·|s).
%   Generate K samples for each condition (s_m, w_m): X_0 ~ m_0; integrate from t = 0 to 1 using the midpoint method (cfg.nOde steps),
%   apply scaled-simplex Euclidean projection to material components (terminal projection when cfg.useTerminalProj is true), then transform back to original coordinates (t).
%   S: D×M original states; c: 1×M or scalar; wEmb: dimW×M; params defaults to model.ema (target network).
%   Optional X0in: D×(K·M) supplied source samples (model coordinates; column (m−1)·K + k is sample k for condition m),
%   for common-random-number comparisons (empirical distribution-contraction check).
%   Outputs smp: D×K×M (original coordinates, double); rawX: D×K×M (model coordinates before terminal projection, for checks in Supplementary Tables 3 and 4).
%   Process oversized batches in chunks.

if nargin < 7 || isempty(params)
    params = model.ema;
end
if nargin < 8
    X0in = [];
end
cfg = model.cfg;
meta = model.meta;
norm = model.norm;
n = norm.n;
D = norm.D;
M = size(S, 2);
if isscalar(c)
    c = c * ones(1, M);
end
c = reshape(c, 1, []);
[params, useGPU] = prepareGHMParams(model, params);
prec = cfg.precision;
Xs = toModel(S, c, norm);
cond = [Xs; log(c / norm.cRef)];
condR = repelem(cond, 1, K);
wR = repelem(wEmb, 1, K);
cR = repelem(c, 1, K);
N = M * K;
out = zeros(D, N);
chunk = 8192;
for st = 1:chunk:N
    cols = st:min(N, st + chunk - 1);
    if isempty(X0in)
        X0 = sampleSource(meta, n, norm.matScale, numel(cols), cfg, rs);
    else
        X0 = cast(X0in(:, cols), prec);
    end
    if useGPU
        X0 = gpuArray(X0);
        cc = gpuArray(cast(condR(:, cols), prec));
        ww = gpuArray(cast(wR(:, cols), prec));
    else
        cc = cast(condR(:, cols), prec);
        ww = cast(wR(:, cols), prec);
    end
    X1 = odeMidpoint(params, X0, cc, ww, 1, cfg.nOde, meta, cfg);
    if isa(X1, 'dlarray')
        X1 = extractdata(X1);
    end
    out(:, cols) = double(gather(X1));
end
if nargout > 1
    rawX = reshape(out, D, K, M);
end
if cfg.useTerminalProj
    out(1:n, :) = projectSimplex(out(1:n, :), norm.matScale);
end
Sout = fromModel(out, cR, norm);
smp = reshape(Sout, D, K, M);
end

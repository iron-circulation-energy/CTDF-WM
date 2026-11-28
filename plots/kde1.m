function f = kde1(x, g, bw)
%KDE1 One-dimensional Gaussian kernel density estimate (binning + convolution, equally spaced grid g, no Statistics Toolbox dependency).
%   f = kde1(x, g): Silverman bandwidth rule 0.9·min(σ, IQR/1.34)·n^(−1/5); f = kde1(x, g, bw) specifies bandwidth.
%   Output f has the same size as g and integrates to 1 (samples outside the grid are treated as truncated).

x = double(x(:));
x = x(isfinite(x));
g = double(g(:)');
f = zeros(size(g));
n = numel(x);
if n < 2
    return;
end
if nargin < 3 || isempty(bw)
    q = quantileLin(x, [0.25, 0.75]);
    s = min(std(x), (q(2) - q(1)) / 1.34);
    if s <= 0
        s = max(std(x), eps);
    end
    bw = 0.9 * s * n ^ (-0.2);
end
dg = g(2) - g(1);
idx = round((x - g(1)) / dg) + 1;
idx = idx(idx >= 1 & idx <= numel(g));
cnt = accumarray(idx, 1, [numel(g), 1])';
h = max(1, ceil(4 * bw / dg));
k = exp(-0.5 * ((-h:h) * dg / bw) .^ 2);
f = conv(cnt, k, 'same');
f = f / max(sum(f) * dg, eps);
end

function [Z, xc, yc] = kde2(x, y, xe, ye, bw)
%KDE2 2D Gaussian kernel density estimate (2D histogram + separable Gaussian smoothing, no Statistics Toolbox required).
%   x, y are samples; xe, ye are equally spaced bin edges; bw = [bx, by] contains bandwidths (default Silverman rule per dimension).
%   Output Z (numel(yc)×numel(xc), usable directly in contour(xc, yc, Z)); xc, yc are bin centers.

x = double(x(:));
y = double(y(:));
ok = isfinite(x) & isfinite(y);
x = x(ok);
y = y(ok);
n = numel(x);
if nargin < 5 || isempty(bw)
    bw = [0.9 * std(x) * n ^ (-1 / 6), 0.9 * std(y) * n ^ (-1 / 6)];
end
N = histcounts2(x, y, xe, ye);          % numel(xc)×numel(yc)
dx = xe(2) - xe(1);
dy = ye(2) - ye(1);
hx = max(1, ceil(4 * bw(1) / dx));
hy = max(1, ceil(4 * bw(2) / dy));
kx = exp(-0.5 * ((-hx:hx)' * dx / bw(1)) .^ 2);
ky = exp(-0.5 * ((-hy:hy) * dy / bw(2)) .^ 2);
Z = conv2(kx, ky, N, 'same')';          % Transpose so rows = y
Z = Z / max(sum(Z(:)) * dx * dy, eps);
xc = (xe(1:end - 1) + xe(2:end)) / 2;
yc = (ye(1:end - 1) + ye(2:end)) / 2;
end

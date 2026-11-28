function [h, cnt] = hexbinPatch(ax, x, y, nx, ny, xl, yl)
%HEXBINPATCH Hexagonal-bin density plot (same grid definition as matplotlib hexbin, no toolbox dependency).
%   nx and ny are horizontal and vertical hexagon counts, xl and yl are ranges; color is log10(count) (current axes colormap, CDataMapping scaled),
%   with white edges. Return the patch handle and counts for each hexagon.

x = double(x(:));
y = double(y(:));
ok = isfinite(x) & isfinite(y) & x >= xl(1) & x <= xl(2) & y >= yl(1) & y <= yl(2);
x = x(ok);
y = y(ok);
sx = (xl(2) - xl(1)) / nx;
sy = (yl(2) - yl(1)) / ny;
xs = (x - xl(1)) / sx;
ys = (y - yl(1)) / sy;
ix1 = round(xs);
iy1 = round(ys);
ix2 = floor(xs);
iy2 = floor(ys);
d1 = (xs - ix1) .^ 2 + 3 * (ys - iy1) .^ 2;
d2 = (xs - ix2 - 0.5) .^ 2 + 3 * (ys - iy2 - 0.5) .^ 2;
use1 = d1 < d2;
cx = (ix2 + 0.5) * sx + xl(1);
cy = (iy2 + 0.5) * sy + yl(1);
cx(use1) = ix1(use1) * sx + xl(1);
cy(use1) = iy1(use1) * sy + yl(1);
[C, ~, j] = unique([cx, cy], 'rows');
cnt = accumarray(j, 1);
ox = sx * [0.5, 0.5, 0, -0.5, -0.5, 0];
oy = sy / 3 * [-0.5, 0.5, 1, 0.5, -0.5, -1];
nH = size(C, 1);
V = zeros(6 * nH, 2);
F = reshape(1:6 * nH, 6, nH)';
for k = 1:6
    V(k:6:end, :) = [C(:, 1) + ox(k), C(:, 2) + oy(k)];
end
h = patch(ax, 'Faces', F, 'Vertices', V, 'FaceVertexCData', log10(cnt), 'FaceColor', 'flat', ...
    'EdgeColor', 'w', 'LineWidth', 0.2, 'CDataMapping', 'scaled');
end

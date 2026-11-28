function h = softFill(ax, x, lo, hi, col, a)
%SOFTFILL Interval band: fill [lo, hi] over x (row or column vectors), color col, alpha a, no edges, excluded from the legend.
x = x(:)';
lo = lo(:)';
hi = hi(:)';
ok = isfinite(x) & isfinite(lo) & isfinite(hi);
x = x(ok);
lo = lo(ok);
hi = hi(ok);
if numel(x) < 2
    h = [];
    return;
end
h = fill(ax, [x, fliplr(x)], [lo, fliplr(hi)], col, 'FaceAlpha', a, 'EdgeColor', 'none');
end

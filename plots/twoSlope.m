function t = twoSlope(v, vmin, vmax)
%TWOSLOPE Zero-centered two-slope normalization: v = vmin → 0, v = 0 → 0.5, v = vmax → 1 (clipped to [0, 1]).
%   Keep 0 at the middle color of a diverging colormap when positive and negative ranges are asymmetric. vmin < 0 < vmax.

t = 0.5 * ones(size(v));
neg = v < 0;
t(neg) = 0.5 * (1 - v(neg) / vmin);
pos = v > 0;
t(pos) = 0.5 + 0.5 * v(pos) / vmax;
t = min(1, max(0, t));
end

function C = mapColors(cmap, t)
%MAPCOLORS Map values t in [0, 1] to colors in cmap (K×3) by linear interpolation; output numel(t)×3.

t = min(1, max(0, t(:)));
K = size(cmap, 1);
C = interp1(linspace(0, 1, K), cmap, t);
end

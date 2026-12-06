function nf_basemap(ax, geo, fill, alpha, edge, lw)
%NF_BASEMAP 标准地图省界与境界线（主图只绘至海南岛，南海诸岛在附图中）
%  fill：省份数 × 3 颜色（NaN 行不填色）；alpha：透明度（标量或省份数 × 1）
if nargin < 5 || isempty(edge); edge = [1 1 1]; end
if nargin < 6; lw = 0.35; end
if isscalar(alpha); alpha = alpha*ones(numel(geo.polys), 1); end
for i = 1:numel(geo.polys)
    for q = 1:numel(geo.polys{i})
        P = geo.polys{i}{q};
        if max(P(:,2)) < 18; continue; end
        if ~isempty(fill) && all(isfinite(fill(i,:)))
            patch(ax, P(:,1), P(:,2), fill(i,:), 'EdgeColor', 'none', 'FaceAlpha', alpha(i));
        end
        plot(ax, P(:,1), P(:,2), 'Color', edge, 'LineWidth', lw);
    end
end
for i = 1:numel(geo.lines)
    L = geo.lines{i};  if min(L(:,2)) < 18; continue; end
    plot(ax, L(:,1), L(:,2), 'Color', [0.27 0.27 0.27], 'LineWidth', 0.45);
end
end

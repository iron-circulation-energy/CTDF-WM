function nf_marks(ax, S, c, k)
% 平面图上的节点：还原站六角星、枢纽方块、电厂圆点（面积按装机）
iR = S.type == 'R';  iH = S.type == 'H';  iP = S.type == 'P';
scatter(ax, S.lon(iR), S.lat(iR), 120*k, c.station, 'h', 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.6);
scatter(ax, S.lon(iH), S.lat(iH), 60*k, c.hub, 's', 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.6);
mw = S.MW(iP);  mw(~isfinite(mw)) = 600;
scatter(ax, S.lon(iP), S.lat(iP), k*90*(mw/800).^1.2, c.plant, 'o', 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.6);
end

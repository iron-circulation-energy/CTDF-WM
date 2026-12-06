function nf_coal(ax, Dt)
%NF_COAL 燃煤电厂气泡（补充图 N01 画风）：2005 年后投运为半透明赭色实心圆（白边），更早投运为灰色空心圆，
%  面积 ∝ 装机；左下空白处为 1000、3000、5000 MW 参照
C = Dt.coal;  if isempty(C); return; end
st = Dt.st;  acc = Dt.col.ctdf;  k = 1/45;
old = ~C.young;  y = C.young & C.provIdx > 0;
scatter(ax, C.lon(old), C.lat(old), 4 + C.mw(old)*k, [0.45 0.45 0.45], 'LineWidth', 0.4);
scatter(ax, C.lon(y), C.lat(y), 4 + C.mw(y)*k, acc, 'filled', 'MarkerFaceAlpha', 0.55, 'MarkerEdgeColor', [1 1 1], 'LineWidth', 0.3);
x0 = 75.5;  y0 = 23.4;  ref = [1000 3000 5000];
for q = 1:3
    scatter(ax, x0 + (q - 1)*5.6, y0, 4 + ref(q)*k, acc, 'filled', 'MarkerFaceAlpha', 0.55, 'MarkerEdgeColor', [1 1 1]);
    text(ax, x0 + (q - 1)*5.6, y0 - 2.0, sprintf('%d', ref(q)), 'FontName', st.font, 'FontWeight', 'bold', ...
         'FontSize', 9.5, 'Color', [0.45 0.45 0.45], 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top');
end
text(ax, x0 - 1.8, y0 + 2.4, 'Coal capacity (MW)', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 10, 'Color', st.ink);
end

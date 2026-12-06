function nf_inset(ax, geo, box, c, noGS)
%NF_INSET 在经纬度主图内的空白海域绘制南海诸岛附图（标准地图原样缩绘），box = [经度1 经度2 纬度1 纬度2]
%  附图范围为东经 106°—123°、北纬 2°—24°，按 box 宽度等比缩放，右下注审图号
st = ap_style();
W = [106 123 2 24];
s = (box(2) - box(1))/(W(2) - W(1));
ht = (W(4) - W(3))*s;
x0 = box(1);  y0 = box(3);
tf = @(v) [x0 + (v(:,1) - W(1))*s, y0 + (v(:,2) - W(3))*s];
patch(ax, [x0 x0+s*17 x0+s*17 x0], [y0 y0 y0+ht y0+ht], c.sea, 'EdgeColor', st.ink, 'LineWidth', 0.6);
for i = 1:numel(geo.polys)
    for q = 1:numel(geo.polys{i})
        P = geo.polys{i}{q};
        if max(P(:,1)) < W(1) || min(P(:,1)) > W(2) || max(P(:,2)) < W(3) || min(P(:,2)) > W(4); continue; end
        v = tf(P);
        v(:,1) = min(max(v(:,1), x0), x0 + s*17);  v(:,2) = min(max(v(:,2), y0), y0 + ht);
        patch(ax, v(:,1), v(:,2), [0.91 0.886 0.839], 'EdgeColor', [1 1 1], 'LineWidth', 0.2);
    end
end
for i = 1:numel(geo.lines)
    L = geo.lines{i};
    if max(L(:,1)) < W(1) || min(L(:,1)) > W(2) || max(L(:,2)) < W(3) || min(L(:,2)) > W(4); continue; end
    v = tf(L);
    plot(ax, v(:,1), v(:,2), '-', 'Color', [0.27 0.27 0.27], 'LineWidth', 0.45);
end
if nargin < 5; noGS = false; end
if noGS; return; end
text(ax, x0 + s*17, y0 - 0.3, 'GS(2024)0650', 'FontName', st.font, 'FontSize', 7, 'Color', [0.55 0.56 0.58], ...
     'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');
end

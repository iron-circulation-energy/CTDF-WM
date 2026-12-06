function nf_geoax(ax, w, xt, yt)
%NF_GEOAX 经纬度坐标区：范围 w、纵横比按中纬度余弦修正、刻度标注 °E/°N、四边封闭
st = ap_style();
axis(ax, w);  daspect(ax, [1/cosd(mean(w(3:4))) 1 1]);  set(ax, 'YDir', 'normal');
xl = arrayfun(@(v) sprintf('%g°E', v), xt, 'UniformOutput', false);
yl = arrayfun(@(v) sprintf('%g°N', v), yt, 'UniformOutput', false);
set(ax, 'XTick', xt, 'YTick', yt, 'XTickLabel', xl, 'YTickLabel', yl, 'FontName', st.font, 'FontWeight', 'bold', ...
    'FontSize', 11.5, 'TickDir', 'in', 'TickLength', [0.008 0.008], 'Box', 'on', 'LineWidth', 0.6, 'Layer', 'top', ...
    'XColor', [0.2 0.2 0.2], 'YColor', [0.2 0.2 0.2]);
end

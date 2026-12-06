function ax = ap_pax(f, rect, lab, boxed)
%AP_PAX 在组图中按归一化位置建立子图坐标区，并标注小写粗体子图编号（a、b、c…）
%  boxed：四边封闭坐标框（缺省 true）
st = ap_style();
if nargin < 4; boxed = true; end
ax = axes(f, 'Units', 'normalized', 'Position', rect);
set(ax, 'FontName', st.font, 'FontWeight', st.fw, 'FontSize', st.fs, 'LineWidth', 0.8, 'TickDir', 'out', ...
        'XColor', [0.33 0.33 0.33], 'YColor', [0.33 0.33 0.33], 'Layer', 'top', 'Color', 'none');
if boxed; box(ax, 'on'); else; box(ax, 'off'); end
hold(ax, 'on');
if ~isempty(lab)
    annotation(f, 'textbox', [max(rect(1) - 0.045, 0.002), min(rect(2) + rect(4) - 0.005, 0.965), 0.03, 0.03], 'String', lab, ...
        'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 16, 'EdgeColor', 'none', ...
        'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'left', 'Margin', 0);
end
end

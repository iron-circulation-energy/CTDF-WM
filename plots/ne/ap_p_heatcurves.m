function [ax, ax2] = ap_p_heatcurves(f, rect, lab, xv, Z, rowLab, cmap, cl, cbLab, curves, yl2, ylab2, note)
%AP_P_HEATCURVES 模板3：行×年份热图（白色网格、最大值红框、最小值蓝框）+ 右轴叠加曲线（细线为各天气序列，色带为25–75%）
%  curves(k)：.thin（M×T）.color .name；中位线由 .thin 计算
st = ap_style();
ax = ap_pax(f, rect, lab);
nr = size(Z,1);
imagesc(ax, xv, 1:nr, Z);  colormap(ax, cmap);  caxis(ax, cl);
set(ax, 'YDir', 'reverse', 'YTick', 1:nr, 'YTickLabel', rowLab, 'TickLength', [0 0], 'FontSize', st.fsS);
xlim(ax, [xv(1) - 0.5, xv(end) + 0.5]);  ylim(ax, [0.5 nr + 0.5]);
for k = 1:numel(xv) - 1; plot(ax, (xv(k) + 0.5)*[1 1], [0.5 nr + 0.5], '-', 'Color', 'w', 'LineWidth', 0.9); end
for k = 1:nr - 1; plot(ax, [xv(1) - 0.5, xv(end) + 0.5], (k + 0.5)*[1 1], '-', 'Color', 'w', 'LineWidth', 0.9); end
Zf = Z;  Zf(~isfinite(Zf)) = NaN;
[~, im] = max(Zf(:), [], 'omitnan');  [ri, ci] = ind2sub(size(Z), im);
rectangle(ax, 'Position', [xv(ci) - 0.5, ri - 0.5, 1, 1], 'EdgeColor', st.red, 'LineWidth', 1.6);
[~, in] = min(Zf(:), [], 'omitnan');  [ri, ci] = ind2sub(size(Z), in);
rectangle(ax, 'Position', [xv(ci) - 0.5, ri - 0.5, 1, 1], 'EdgeColor', st.navy, 'LineWidth', 1.6);
xlabel(ax, 'Year');
% 右轴曲线
ax2 = axes(f, 'Units', 'normalized', 'Position', ax.Position, 'Color', 'none', 'YAxisLocation', 'right', ...
           'XLim', ax.XLim, 'XTick', [], 'FontName', st.font, 'FontWeight', st.fw, 'FontSize', st.fsS, ...
           'TickDir', 'out', 'YColor', [0.33 0.33 0.33], 'Box', 'off');
hold(ax2, 'on');  ax2.XAxis.Visible = 'off';
h = gobjects(0);  nm = {};
for k = 1:numel(curves)
    M = curves(k).thin;  c = curves(k).color;
    for i = 1:size(M,1); plot(ax2, xv, M(i,:), '-', 'Color', [c 0.35], 'LineWidth', 0.4); end
    q1 = ap_qrow(M, 25);  q3 = ap_qrow(M, 75);  md = ap_qrow(M, 50);
    fill(ax2, [xv fliplr(xv)], [q1 fliplr(q3)], c, 'FaceAlpha', 0.22, 'EdgeColor', 'none');
    plot(ax2, xv, md, '-', 'Color', 'w', 'LineWidth', 3.2);
    h(end+1) = plot(ax2, xv, md, '-o', 'Color', c, 'LineWidth', 1.8, 'MarkerSize', 3.5, ...
                    'MarkerFaceColor', 'w', 'MarkerEdgeColor', c); %#ok<AGROW>
    nm{end+1} = curves(k).name; %#ok<AGROW>
end
ylim(ax2, yl2);  ylabel(ax2, ylab2);
h(end+1) = plot(ax2, NaN, NaN, 's', 'MarkerSize', 7, 'MarkerEdgeColor', st.red, 'LineWidth', 1.4);  nm{end+1} = 'Maximum';
h(end+1) = plot(ax2, NaN, NaN, 's', 'MarkerSize', 7, 'MarkerEdgeColor', st.navy, 'LineWidth', 1.4);  nm{end+1} = 'Minimum';
lg = legend(ax2, h, nm, 'Box', 'off', 'FontSize', st.fsS, 'FontName', st.font, 'NumColumns', 2);  lg.ItemTokenSize = [18 8];
lg.Units = 'normalized';  lg.Position(1:2) = [rect(1), rect(2) + rect(4) + 0.006];
cb = colorbar(ax, 'eastoutside');
cb.Position = [rect(1) + rect(3) + 0.085, rect(2), 0.008, rect(4)];
ax.Position = rect;  ax2.Position = rect;
cb.FontName = st.font;  cb.FontSize = st.fsS;  cb.Label.String = cbLab;  cb.Label.Color = st.ink;
if ~isempty(note); ap_note_red(f, rect, note); end
end

function q = ap_qrow(M, p)
n = size(M,1);  S = sort(M, 1);  q = zeros(1, size(M,2));
for j = 1:size(M,2)
    if n == 1; q(j) = S(1,j); continue; end
    hh = (n - 1)*p/100 + 1;  lo = floor(hh);  hi = min(lo + 1, n);
    q(j) = S(lo,j) + (hh - lo)*(S(hi,j) - S(lo,j));
end
end

function [ax, ax2] = nf_heatcurves(f, rect, lab, xv, Z, rowLab, cmap, cl, cbLab, curves, yl2, ylab2, xlab, xtl)
%NF_HEATCURVES 热图（白色网格，最大值红框、最小值蓝框）+ 右轴叠加曲线（细线为各样本，色带为 25—75%，粗线为中位数）
%  与模板 ap_p_heatcurves 相同，横轴标题 xlab 与刻度标签 xtl 可指定（xtl 为空时用数值刻度）
st = ap_style();
ax = ap_pax(f, rect, '');
nr = size(Z,1);
imagesc(ax, xv, 1:nr, Z);  colormap(ax, cmap);  caxis(ax, cl);
set(ax, 'YDir', 'reverse', 'YTick', 1:nr, 'YTickLabel', rowLab, 'TickLength', [0 0], 'FontSize', st.fsS);
dx = 1;  if numel(xv) > 1; dx = xv(2) - xv(1); end
xlim(ax, [xv(1) - dx/2, xv(end) + dx/2]);  ylim(ax, [0.5 nr + 0.5]);
for k = 1:numel(xv) - 1; plot(ax, (xv(k) + dx/2)*[1 1], [0.5 nr + 0.5], '-', 'Color', 'w', 'LineWidth', 0.9); end
for k = 1:nr - 1; plot(ax, [xv(1) - dx/2, xv(end) + dx/2], (k + 0.5)*[1 1], '-', 'Color', 'w', 'LineWidth', 0.9); end
Zf = Z;  Zf(~isfinite(Zf)) = NaN;
if any(isfinite(Zf(:)))
    [~, im] = max(Zf(:), [], 'omitnan');  [ri, ci] = ind2sub(size(Z), im);
    rectangle(ax, 'Position', [xv(ci) - dx/2, ri - 0.5, dx, 1], 'EdgeColor', st.red, 'LineWidth', 1.6);
    [~, in] = min(Zf(:), [], 'omitnan');  [ri, ci] = ind2sub(size(Z), in);
    rectangle(ax, 'Position', [xv(ci) - dx/2, ri - 0.5, dx, 1], 'EdgeColor', st.navy, 'LineWidth', 1.6);
end
xlabel(ax, xlab);
if ~isempty(xtl); set(ax, 'XTick', xv, 'XTickLabel', xtl, 'XTickLabelRotation', 0); end
ax2 = axes(f, 'Units', 'normalized', 'Position', ax.Position, 'Color', 'none', 'YAxisLocation', 'right', ...
           'XLim', ax.XLim, 'XTick', [], 'FontName', st.font, 'FontWeight', st.fw, 'FontSize', st.fsS, ...
           'TickDir', 'out', 'YColor', [0.33 0.33 0.33], 'Box', 'off');
hold(ax2, 'on');  ax2.XAxis.Visible = 'off';
h = gobjects(0);  nm = {};
for k = 1:numel(curves)
    M = curves(k).thin;  c = curves(k).color;
    for i = 1:size(M,1); plot(ax2, xv, M(i,:), '-', 'Color', [c 0.35], 'LineWidth', 0.4); end
    q1 = nf_q(M, 25);  q3 = nf_q(M, 75);  md = nf_q(M, 50);
    ok = isfinite(q1) & isfinite(q3);
    if size(M,1) > 1 && any(ok)
        fill(ax2, [xv(ok) fliplr(xv(ok))], [q1(ok) fliplr(q3(ok))], c, 'FaceAlpha', 0.22, 'EdgeColor', 'none');
    end
    plot(ax2, xv, md, '-', 'Color', 'w', 'LineWidth', 3.2);
    h(end+1) = plot(ax2, xv, md, '-o', 'Color', c, 'LineWidth', 1.8, 'MarkerSize', 3.5, ...
                    'MarkerFaceColor', 'w', 'MarkerEdgeColor', c); %#ok<AGROW>
    nm{end+1} = curves(k).name; %#ok<AGROW>
end
ylim(ax2, yl2);  ylabel(ax2, ylab2);
h(end+1) = plot(ax2, NaN, NaN, 's', 'MarkerSize', 7, 'MarkerEdgeColor', st.red, 'LineWidth', 1.4);  nm{end+1} = 'Maximum';
h(end+1) = plot(ax2, NaN, NaN, 's', 'MarkerSize', 7, 'MarkerEdgeColor', st.navy, 'LineWidth', 1.4);  nm{end+1} = 'Minimum';
lg = legend(ax2, h, nm, 'Box', 'off', 'FontSize', st.fsS, 'FontName', st.font, 'NumColumns', ceil(numel(nm)/2), 'AutoUpdate', 'off');
lg.ItemTokenSize = [18 8];
lg.Units = 'normalized';  lg.Position(1:2) = [rect(1), rect(2) + rect(4) + 0.006];
cb = colorbar(ax, 'eastoutside');
cb.Position = [rect(1) + rect(3) + 0.105, rect(2), 0.008, rect(4)];   % 让出右轴标题
ax.Position = rect;  ax2.Position = rect;
cb.FontName = st.font;  cb.FontSize = st.fsS;  cb.Label.String = cbLab;  cb.Label.Color = st.ink;
nf_letter(f, [0.005, min(lg.Position(2) + lg.Position(4) + 0.01, 0.998)], lab);   % 编号放在图左缘，与纵轴刻度和图例错开
end

function q = nf_q(M, p)
n = size(M,1);  q = nan(1, size(M,2));
for j = 1:size(M,2)
    v = sort(M(isfinite(M(:,j)), j));  m = numel(v);
    if m == 0; continue; end
    if m == 1; q(j) = v; continue; end
    hh = (m - 1)*p/100 + 1;  lo = floor(hh);  hi = min(lo + 1, m);
    q(j) = v(lo) + (hh - lo)*(v(hi) - v(lo));
end
end

function nf_fig_econ(Dt)
%NF_FIG_ECON 图 6：情景与参数抽样下的稳健性（模板画风：平行坐标、六边形密度 + 分位线、分省地图）
%  a 平行坐标（米色底、白色竖轴与网格）：全国 21 个情景的九项汇总指标按情景间最小—最大归一化，灰色细线为各情景，
%    赭色带为 25%—75% 区间，白边黑线为情景中位数，白边赭色粗线为基准情景
%  b 六边形密度 + 分位线：全国蒙特卡洛抽样中还原氢耗与可保留煤电资产的联合分布（对数计数着色），
%    赭色粗线为分箱中位数，深蓝虚线为 10% 与 90% 分位数
%  c 分省地图（补充图 N01、N02 画风）：蒙特卡洛抽样中铁循环路线成本最优的概率，实心圆为改造投资
c = Dt.col;  st = Dt.st;  R = Dt.R;
f = figure('Color', 'w', 'Units', 'centimeters', 'Position', [1 1 18.3 16.0], 'PaperUnits', 'centimeters', ...
           'PaperSize', [18.3 16.0], 'Renderer', 'painters', 'InvertHardcopy', 'off');
if isempty(R); error('nf_fig_econ:national', '无全国评估结果'); end
bg = [0.945 0.933 0.906];

%% a 情景平行坐标
try
    S = R.scen;
    cols = {'nFe', 'retroGW', 'gwFeWin', 'MtTotal', 'assetBn', 'netAssetBn', 'firmTWh', 'steelShare', 'medD'};
    labs = {{'Iron-route', 'provinces'}, {'Retrofit', 'capacity'}, {'Iron-route', 'capacity'}, {'Circulating', 'iron'}, ...
            {'Retained', 'assets'}, {'Net asset', 'value'}, {'Firm', 'energy'}, {'Steel', 'share'}, {'Full-power', 'autonomy'}};
    keep = cellfun(@(s) any(strcmp(S.Properties.VariableNames, s)), cols);
    cols = cols(keep);  labs = labs(keep);
    V = zeros(height(S), numel(cols));
    for j = 1:numel(cols); V(:, j) = double(S.(cols{j})); end
    mn = min(V, [], 1, 'omitnan');  mx = max(V, [], 1, 'omitnan');  rg = mx - mn;  rg(~(rg > 0)) = 1;
    N = (V - mn)./rg;
    rect = [0.085 0.64 0.895 0.30];
    ax = ap_pax(f, rect, '');
    set(ax, 'Color', bg, 'XGrid', 'off', 'YGrid', 'off');
    nf_letter(f, [0.005 0.995], 'a');
    xk = 1:numel(cols);  h = gobjects(3, 1);
    ib = 1;  if any(strcmp(S.Properties.VariableNames, 'name')); k = find(strcmpi(string(S.name), 'base'), 1); if ~isempty(k); ib = k; end; end
    for x = xk; plot(ax, [x x], [-0.03 1.05], '-', 'Color', 'w', 'LineWidth', 1.6); end
    for y = 0:0.1:1; plot(ax, [0.8 numel(cols) + 0.2], [y y], '-', 'Color', 'w', 'LineWidth', 0.6); end
    for i = setdiff(1:size(N, 1), ib); plot(ax, xk, N(i,:), '-', 'Color', [0.33 0.33 0.33 0.35], 'LineWidth', 0.6); end
    q1 = nf_q(N, 25);  q3 = nf_q(N, 75);  md = nf_q(N, 50);
    fill(ax, [xk fliplr(xk)], [q1 fliplr(q3)], c.ctdf, 'FaceAlpha', 0.16, 'EdgeColor', 'none');
    plot(ax, xk, md, '-', 'Color', 'w', 'LineWidth', 3.4);
    h(2) = plot(ax, xk, md, '-s', 'Color', [0.1 0.1 0.1], 'LineWidth', 1.4, 'MarkerSize', 5, 'MarkerFaceColor', 'w');
    plot(ax, xk, N(ib,:), '-', 'Color', 'w', 'LineWidth', 4.0);             % 基准情景
    h(1) = plot(ax, xk, N(ib,:), '-o', 'Color', c.ctdf, 'LineWidth', 2.4, 'MarkerSize', 6.5, ...
                'MarkerFaceColor', c.ctdf, 'MarkerEdgeColor', 'w');
    h(3) = plot(ax, NaN, NaN, '-', 'Color', [0.33 0.33 0.33 0.6], 'LineWidth', 0.8);
    tl = cellfun(@(s) sprintf('%s\\newline%s', s{1}, s{2}), labs, 'UniformOutput', false);
    set(ax, 'XTick', xk, 'XTickLabel', tl, 'TickLabelInterpreter', 'tex', 'XLim', [0.8 numel(cols) + 0.2], ...
        'YLim', [-0.03 1.05], 'TickLength', [0 0], 'FontSize', 11, 'Layer', 'top', 'XTickLabelRotation', 0);
    ylabel(ax, 'Normalised value', 'FontSize', 12.5);
    lg = legend(ax, h, {'Base case', 'Scenario median', sprintf('Scenarios (%d)', height(S))}, 'Orientation', 'horizontal', ...
        'Box', 'off', 'FontSize', 11.5, 'FontName', st.font, 'AutoUpdate', 'off');
    lg.ItemTokenSize = [22 8];  lg.Units = 'normalized';  lg.Position(1:2) = [rect(1), rect(2) + rect(4) + 0.006];
catch err
    nf_tw('6a', err);
end

%% b 蒙特卡洛：还原氢耗 × 可保留煤电资产（六边形密度 + 分箱分位线）
try
    Dm = R.mc.draws;
    x = double(Dm.kappa);  y = double(Dm.assetBn);
    ok = isfinite(x) & isfinite(y);  x = x(ok);  y = y(ok);
    px = 0.03*(max(x) - min(x));  py = 0.05*(max(y) - min(y));
    xr = [min(x) - px, max(x) + px];  yr = [max(0, min(y) - py), max(y) + py];
    rect = [0.085 0.105 0.29 0.37];
    ax = ap_pax(f, rect, '');
    nf_letter(f, [0.005 0.535], 'b');
    ap_hexbin(ax, x, y, xr, yr, 13, nf_seq());
    e = linspace(min(x), max(x), 9);  m = (e(1:end-1) + e(2:end))/2;  Q = nan(3, numel(m));
    for k = 1:numel(m)
        s = sort(y(x >= e(k) & x <= e(k+1)));
        if numel(s) >= 3; Q(:, k) = s(max(1, round([0.10 0.50 0.90]*numel(s)))); end
    end
    hb = gobjects(2, 1);
    plot(ax, m, Q(2,:), '-', 'Color', 'w', 'LineWidth', 3.4);
    hb(1) = plot(ax, m, Q(2,:), '-', 'Color', c.ctdf, 'LineWidth', 2.2);
    hb(2) = plot(ax, m, Q(1,:), '--', 'Color', st.navy, 'LineWidth', 1.3);
    plot(ax, m, Q(3,:), '--', 'Color', st.navy, 'LineWidth', 1.3);
    hx = (xr(2) - xr(1))/13;  hy = (yr(2) - yr(1))/13;           % 六边形外缘留白，避免越出坐标框
    xlim(ax, xr + [-0.65 0.65]*hx);  ylim(ax, yr + [-0.75 0.75]*hy);  set(ax, 'FontSize', 11.5, 'ClippingStyle', 'rectangle');
    xlabel(ax, 'Reduction hydrogen use (MWh_{H_2} MWh_{Fe}^{-1})', 'FontSize', 12.5);
    ylabel(ax, 'Retained coal assets (10^8 CNY)', 'FontSize', 12.5);
    lg = legend(ax, hb, {'Median', '10th–90th percentile'}, 'Orientation', 'horizontal', 'Box', 'off', ...
        'FontSize', 11, 'FontName', st.font, 'AutoUpdate', 'off');
    lg.ItemTokenSize = [22 8];  lg.Units = 'normalized';  lg.Position(1:2) = [rect(1), rect(2) + rect(4) + 0.006];
    cb = colorbar(ax, 'eastoutside');
    cb.Position = [rect(1) + rect(3) + 0.012, rect(2), 0.009, rect(4)];
    cb.FontName = st.font;  cb.FontWeight = 'bold';  cb.FontSize = 11;  cb.TickDirection = 'out';  cb.Color = [0.45 0.45 0.45];
    cb.Label.String = 'Draws (log_{10})';  cb.Label.FontSize = 12;  cb.Label.Color = st.ink;
    ax.Position = rect;
catch err
    nf_tw('6b', err);
end

%% c 分省地图：铁循环路线成本最优概率（蒙特卡洛）与改造投资
try
    T = R.T;
    nmT = nf_key(tcol(T, 'name', {}));  nmM = nf_key(tcol(R.mc.prov, 'name', {}));  pI = tcol(R.mc.prov, 'pIron');
    v = nan(height(T), 1);
    for i = 1:height(T); k = find(strcmp(nmM, nmT{i}), 1); if ~isempty(k); v(i) = 100*pI(k); end; end
    ax = axes(f, 'Position', [0.49 0.0 0.51 0.50]);
    nf_provmap(ax, Dt, v, nf_seq(), [0 100], struct('cbLabel', 'Probability iron route is cost-optimal (%)', ...
        'cbTicks', [0 25 50 75 100]));
    inv = double(tcol(T, 'retrofitBn'));
    nf_bubbles(ax, Dt, inv, zeros(size(inv)), '\times10^8 CNY');
    nf_letter(f, [0.495 0.535], 'c');
catch err
    nf_tw('6c', err);
end
ap_savefig(Dt.C, f, 'Fig6');
end

function q = nf_q(M, p)
q = nan(1, size(M, 2));
for j = 1:size(M, 2)
    v = sort(M(isfinite(M(:,j)), j));  n = numel(v);
    if n == 0; continue; end
    if n == 1; q(j) = v; continue; end
    hh = (n - 1)*p/100 + 1;  lo = floor(hh);  hi = min(lo + 1, n);
    q(j) = v(lo) + (hh - lo)*(v(hi) - v(lo));
end
end

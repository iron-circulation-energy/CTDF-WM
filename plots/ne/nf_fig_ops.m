function nf_fig_ops(Dt)
%NF_FIG_OPS 图 4：14 天干旱事件中的运行
%  a 热图 + 副轴曲线：各改造电厂逐日铁裕度（CTDF-WM），右轴为 CTDF-WM、随机 MPC 与分段模型的逐日失负荷
%  b 长江中游倾斜尖峰图：各电厂在干旱窗口内的累计缺铁量，赭色为 CTDF-WM、蓝色为随机 MPC，细针为线路中断事件
%  c 分省地图（补充图 N01 画风）：各省满功率自持天数，实心圆为 2005 年后投运的燃煤电厂，空心灰圈为更早投运的电厂
%  原平行坐标移至补充材料
c = Dt.col;  p = Dt.p;  res = Dt.res;  st = Dt.st;
S = nf_sites(p);
iP = find(S.type == 'P');
f = figure('Color', 'w', 'Units', 'centimeters', 'Position', [1 1 18.3 15.5], 'PaperUnits', 'centimeters', ...
           'PaperSize', [18.3 15.5], 'Renderer', 'painters', 'InvertHardcopy', 'off');
tr = res.e3.traces;
fnd = @(m, s) find(strcmp({tr.method}, m) & strcmpi({tr.scenario}, s), 1);
xd = -10:30;

%% a 电厂 × 天的铁裕度与逐日失负荷
try
    k1 = fnd('M1', 'drought');
    Z = nf_series(tr(k1), 'muFe', xd)/1e3;
    lim = max(abs(Z(:)), [], 'omitnan') + eps;
    rows = S.name(iP);
    cv = struct('thin', {}, 'color', {}, 'name', {});
    ms = {'M1', c.ctdf, 'CTDF-WM'; 'M2', c.mpc, 'Stochastic MPC'; 'M3', c.step, 'Stepwise model'};
    for q = 1:size(ms, 1)
        k = fnd(ms{q,1}, 'drought');
        if isempty(k); continue; end
        cv(end+1).thin = nf_series(tr(k), 'shed', xd)/1e3; %#ok<AGROW>
        cv(end).color = ms{q,2};  cv(end).name = ms{q,3};
    end
    ym = max(cellfun(@(v) max(v(:), [], 'omitnan'), {cv.thin}));
    [ax, ~] = nf_heatcurves(f, [0.215 0.63 0.555 0.27], 'a', xd, Z, rows, st.cmDiv, [-lim lim], ...
        'Plant iron margin (kt)', cv, [0 1.15*ym + eps], 'Unserved energy (GWh d^{-1})', 'Days from drought onset', {});
    plot(ax, [0 0] - 0.5, [0.5 numel(rows) + 0.5], '-', 'Color', st.ink, 'LineWidth', 1.4);
    plot(ax, [14 14] - 0.5, [0.5 numel(rows) + 0.5], '-', 'Color', st.ink, 'LineWidth', 1.4);
catch err
    nf_tw('4a', err);
end

%% b 倾斜尖峰图
try
    win = [111.0 117.0 28.4 31.6];
    v1 = nf_short(tr(fnd('M1', 'drought')), iP);  v2 = nf_short(tr(fnd('M2', 'drought')), iP);
    t1 = [];  t2 = [];
    k = fnd('M1', 'outage');  if ~isempty(k); t1 = nf_short(tr(k), iP); end
    k = fnd('M2', 'outage');  if ~isempty(k); t2 = nf_short(tr(k), iP); end
    nf_spikes(f, [0.01 0.01 0.47 0.50], 'b', Dt.geo, win, S.lon(iP), S.lat(iP), v1, v2, t1, t2, S.name(iP), S.river, c);
catch err
    nf_tw('4b', err);
end

%% c 各省满功率自持天数与燃煤电厂（补充图 N01 画风）
try
    if ~isempty(Dt.R)
        v = double(tcol(Dt.R.T, 'D'));  v(~isfinite(v)) = NaN;
        lo = floor(min(v, [], 'omitnan')/5)*5;  hi = ceil(max(v, [], 'omitnan')/5)*5;
        ax = axes(f, 'Position', [0.49 0.0 0.51 0.525]);
        nf_provmap(ax, Dt, v, nf_seq(), [lo hi], struct('cbLabel', 'Full-power autonomy, D (d)', ...
            'labels', {{'Xinjiang','Tibet','Qinghai','Inner Mongolia','Gansu','Sichuan','Yunnan','Heilongjiang'}}));
        nf_coal(ax, Dt);
        tx = findobj(ax, 'Type', 'text');                         % 省名置于煤电气泡之上
        for k = 1:numel(tx); uistack(tx(k), 'top'); end
        nf_letter(f, [0.50 0.535], 'c');
    end
catch err
    nf_tw('4c', err);
end
ap_savefig(Dt.C, f, 'Fig4');
end

%% ---------------------------------------------------------------------------
function M = nf_series(tr, fld, xd)
% 以干旱开始为零点的逐日序列（行为节点或单行）
t = tr.trace;  s0 = t.warmup + 1;
if isfield(tr.ext, 'start'); s0 = tr.ext.start; end
V = t.(fld);  if isvector(V); V = V(:)'; end
x = (1:size(V, 2)) - s0;
M = nan(size(V, 1), numel(xd));
for i = 1:size(V, 1); M(i,:) = interp1(x, V(i,:), xd, 'linear', NaN); end
end

function v = nf_short(tr, iP)
% 事件开始后 30 天内各电厂累计缺铁量（千吨）
t = tr.trace;  s0 = t.warmup + 1;
if isfield(tr.ext, 'start'); s0 = tr.ext.start; end
w = s0:min(size(t.ironShortfallT, 2), s0 + 30);
v = sum(t.ironShortfallT(:, w), 2)/1e3;
v = v(1:min(numel(v), numel(iP)));
end

function nf_spikes(f, rect, lab, geo, win, x, y, v1, v2, t1, t2, nm, river, c)
% 倾斜尖峰图：地图按斜切投影压扁，针为细三角形，主针旁的细针为线路中断事件
st = ap_style();
ax = ap_pax(f, rect, lab, false);  axis(ax, 'off');  axis(ax, 'equal');
sk = tand(18);  sy = 0.50;  cl = cosd(mean(win(3:4)));
T = @(P) [(P(:,1) - win(1))*cl - sk*(P(:,2) - win(3)), sy*(P(:,2) - win(3))];
sh = [0.08 -0.10];
for pass = 1:2
    for i = 1:numel(geo.polys)
        for q = 1:numel(geo.polys{i})
            P = geo.polys{i}{q};
            if max(P(:,1)) < win(1) || min(P(:,1)) > win(2) || max(P(:,2)) < win(3) || min(P(:,2)) > win(4); continue; end
            P(:,1) = min(max(P(:,1), win(1)), win(2));  P(:,2) = min(max(P(:,2), win(3)), win(4));
            V = T(P);
            if pass == 1
                patch(ax, V(:,1) + sh(1), V(:,2) + sh(2), [0.80 0.85 0.90], 'EdgeColor', 'none');
            else
                patch(ax, V(:,1), V(:,2), [0.945 0.937 0.918], 'EdgeColor', [0.80 0.76 0.70], 'LineWidth', 0.5);
            end
        end
    end
end
R = river(river(:,1) >= win(1) & river(:,1) <= win(2), :);
if ~isempty(R); V = T(R); plot(ax, V(:,1), V(:,2), '-', 'Color', c.river, 'LineWidth', 1.6); end
Hs = 2.2/max([v1(:); v2(:); t1(:); t2(:); eps]);
C = T([x(:) y(:)]);
spk = @(px, py, h, col, w, a, e) patch(ax, [px - w, px + w, px], [py, py, py + h], col, 'FaceAlpha', a, ...
    'EdgeColor', e, 'LineWidth', 0.5);
for i = 1:size(C, 1)
    px = C(i,1);  py = C(i,2);
    if ~isempty(t1) && t1(i) > 0; spk(px - 0.16, py + 0.02, Hs*t1(i), c.ctdf, 0.035, 0.45, 'none'); end
    if ~isempty(t2) && t2(i) > 0; spk(px + 0.16, py + 0.02, Hs*t2(i), c.mpc, 0.035, 0.45, 'none'); end
    if v1(i) > 0; spk(px - 0.07, py, Hs*v1(i), c.ctdf, 0.075, 1, [0.23 0.16 0.13]); end
    if v2(i) > 0; spk(px + 0.07, py, Hs*v2(i), c.mpc, 0.075, 1, [0.23 0.16 0.13]); end
    plot(ax, px, py, 'o', 'MarkerSize', 3, 'MarkerFaceColor', st.ink, 'MarkerEdgeColor', 'none');
end
% 电厂名：统一放在地图平面上沿以上，按针顶高度依次排布并逐行避让，西侧向右、东侧向左引出
B = T([win(1) win(3); win(2) win(4)]);  pTop = max(B(:,2));
top = C(:,2) + Hs*max([v1(:) v2(:)], [], 2);
[~, o] = sort(top, 'descend');  used = [];  mid = median(C(:,1));  yTop = pTop;
for r = 1:numel(o)
    i = o(r);  yt = max(top(i), pTop) + 0.15;
    while any(abs(yt - used) < 0.26); yt = yt + 0.26; end
    used(end+1) = yt;  yTop = max(yTop, yt); %#ok<AGROW>
    if C(i,1) < mid; ha = 'left'; dx = 0.12; else; ha = 'right'; dx = -0.12; end
    plot(ax, [C(i,1) C(i,1) + dx], [top(i), yt], '-', 'Color', [0.55 0.55 0.57], 'LineWidth', 0.4);
    text(ax, C(i,1) + dx, yt, nm{i}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 10.5, ...
         'HorizontalAlignment', ha, 'VerticalAlignment', 'bottom', 'Color', st.ink);
end
% 图例：地图下方
x0 = min(B(:,1)) + 0.3;  y0 = -0.55;
it = {c.ctdf, 'CTDF-WM'; c.mpc, 'Stochastic MPC'};
for q = 1:2
    patch(ax, x0 + [0 0.22 0.11], y0 + [-0.12 -0.12 0.22], it{q,1}, 'EdgeColor', 'none');
    text(ax, x0 + 0.32, y0, it{q,2}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 12, 'VerticalAlignment', 'middle');
    x0 = x0 + 0.8 + 0.2*numel(it{q,2});
end
xlim(ax, [min(B(:,1)) - 1.6, max(B(:,1)) + 1.4]);  ylim(ax, [-0.8, yTop + 0.35]);
end

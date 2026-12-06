function nf_fig_law(Dt)
%NF_FIG_LAW 图 3：充能功率—循环质量规律
%  a 热图 + 副轴曲线：充能功率 × 循环铁质量的年失负荷（设计扫描，最优固定策略），星标为设计点；右轴为各天气年失供事件率，虚线为临界质量
%  b 水墨风山脊图：各循环质量下 CTDF-WM 逐日最小电厂铁裕度的分布，赭色描边为临界质量所在行，虚线为零裕度
%  c 走廊流量地图：设计点下 CTDF-WM 正常年份各线路日均运量（赭为铁粉、青为铁锈，线宽按运量）
%  d 分省地图（补充图 N02 画风）：每吉瓦改造容量所需循环铁（kt/GW），实心圆为铁路线居首省份的循环铁量，空心圆为其余省份就地参考
%  原联合密度与事件率热图移至补充材料
c = Dt.col;  p = Dt.p;  res = Dt.res;
cap = res.e2.capacity;
Mc = cap.M_crit;
f = figure('Color', 'w', 'Units', 'centimeters', 'Position', [1 1 18.3 17.0], 'PaperUnits', 'centimeters', ...
           'PaperSize', [18.3 17.0], 'Renderer', 'opengl', 'InvertHardcopy', 'off', 'UserData', 'raster');

%% a 热图 + 副轴曲线：充能功率 × 循环质量的年失负荷（设计扫描），右轴为各天气年失供事件率随循环质量的变化
try
    T = Dt.T;
    if ~isempty(T)
        pm = unique(T.mult);  cs = unique(T.cKt);
        U = nan(numel(pm), numel(cs));  PR = nan(numel(pm), 1);
        yr = 365/p.exp.evalDays;
        for k = 1:height(T)
            i = find(pm == T.mult(k));  j = find(cs == T.cKt(k));
            U(i, j) = T.bestShedMWh(k)*yr/1e3;
        end
        for i = 1:numel(pm); PR(i) = mean(T.pRedMW(T.mult == pm(i)), 'omitnan')/1e3; end
        U = flipud(U);  PR = flipud(PR);  pmR = flipud(pm);              % 功率自上而下递减
        xv = 1:numel(cs);
        rowLab = arrayfun(@(v) sprintf('%.1f GW', v), PR, 'UniformOutput', false);
        xtl = arrayfun(@(v) sprintf('%.2g', v), cs/1e3, 'UniformOutput', false);
        if numel(xtl) > 5; xtl(2:2:end) = {''}; end
        % 右轴：CTDF-WM 与固定策略各测试天气年的失供事件率，插值到设计扫描的质量网格
        E = res.e2.episodes;
        cc = tcol(E, 'c')/1e6;  me = tcol(E, 'method', {});  ev = tcol(E, 'eventF');  yy = tcol(E, 'year');
        cv = struct('thin', {}, 'color', {}, 'name', {});
        ms = {'M1', c.ctdf, 'CTDF-WM'; 'M0', c.fixed, 'Fixed policy'};
        for q = 1:size(ms, 1)
            sel = strcmp(me, ms{q,1});  ys = unique(yy(sel));
            if isempty(ys); continue; end
            M = nan(numel(ys), numel(cs));
            for r = 1:numel(ys)
                g = sel & yy == ys(r);  [cu, ~, id] = unique(cc(g));  vm = accumarray(id, ev(g), [], @mean);
                if numel(cu) >= 2; M(r,:) = interp1(cu, vm, cs/1e3, 'linear', NaN); end
            end
            cv(end+1).thin = M; %#ok<AGROW>
            cv(end).color = ms{q,2};  cv(end).name = ms{q,3};
        end
        [ax, ax2] = nf_heatcurves(f, [0.10 0.585 0.27 0.34], 'a', xv, U, rowLab, flipud(Dt.st.cmTeal), ...
            [0 max(U(:), [], 'omitnan') + eps], 'Unserved energy (GWh yr^{-1})', cv, [0 1], 'Event probability', ...
            'Circulating iron (Mt)', xtl);
        jc = interp1(cs/1e3, xv, Mc/1e6, 'linear', NaN);
        if isfinite(jc); plot(ax2, [jc jc], [0 1], '--', 'Color', c.mpc, 'LineWidth', 1.6, 'HandleVisibility', 'off'); end
        d = Dt.design;
        if ~isempty(d)
            [~, ib] = min(abs(pmR - d.pMult));  [~, jb] = min(abs(cs*1e3 - d.cNominal));
            plot(ax, jb, ib, 'p', 'MarkerSize', 15, 'MarkerFaceColor', c.ctdf, 'MarkerEdgeColor', 'w', 'LineWidth', 0.8);
        end
        set(ax, 'FontSize', 12);  ax.XLabel.FontSize = 13;
    end
catch err
    nf_tw('3a', err);
end

%% b 水墨风山脊图：各循环质量下 CTDF-WM 逐日最小电厂铁裕度的分布（自上而下质量递增，颜色由深至浅）
try
    dl = res.e2.daily;
    k = find(strcmp({dl.method}, 'M1'));
    ca = arrayfun(@(i) dl(i).c, k)/1e6;
    cg = unique(ca(:));
    Y = cell(numel(cg), 1);
    for j = 1:numel(cg)
        kk = k(abs(ca - cg(j)) < 1e-9);
        Y{j} = cell2mat(arrayfun(@(i) dl(i).minMuFe(:)/1e3, kk(:), 'UniformOutput', false));
    end
    ya = vertcat(Y{:});
    xr = [prctile_s(ya, 0.5), prctile_s(ya, 99.5)];
    gx = linspace(xr(1), xr(2), 300);
    ax = ap_pax(f, [0.69 0.585 0.29 0.36], 'b');
    n = numel(cg);  hgt = 2.2;                                   % 山脊高度为行距的 2.2 倍，相互叠压
    ink = [0.106 0.208 0.314; 0.200 0.380 0.470; 0.420 0.600 0.640; 0.760 0.850 0.860];
    xi = linspace(0, 1, size(ink, 1));
    [~, jc] = min(abs(cg - Mc/1e6));
    for r = 1:n
        v = Y{r};  v = v(isfinite(v));
        if numel(v) < 5; continue; end
        dd = ap_kde1(v, gx);  dd = dd/max(dd);
        base = n - r;
        t = (r - 1)/max(n - 1, 1);
        col = [interp1(xi, ink(:,1), t), interp1(xi, ink(:,2), t), interp1(xi, ink(:,3), t)];
        fill(ax, [gx fliplr(gx)], base + [hgt*dd zeros(size(dd))], col, 'FaceAlpha', 0.88, 'EdgeColor', 'none');
        lc = [1 1 1];  lw = 0.9;
        if r == jc; lc = c.ctdf;  lw = 1.8; end
        plot(ax, gx, base + hgt*dd, '-', 'Color', lc, 'LineWidth', lw);
    end
    plot(ax, [0 0], [-0.3 n - 1 + hgt + 0.3], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.0);
    lab = arrayfun(@(v) sprintf('%.2f', v), cg/(Mc/1e6), 'UniformOutput', false);
    sk = 1:n;  if n > 8; sk = 1:2:n; end
    set(ax, 'YTick', fliplr(n - sk), 'YTickLabel', fliplr(lab(sk)), 'TickLength', [0 0], 'FontSize', 12);   % 刻度须递增
    ylim(ax, [-0.3 n - 1 + hgt + 0.3]);  xlim(ax, xr);
    ax.YAxis.FontSize = 11;
    xlabel(ax, 'Minimum iron margin (kt)', 'FontSize', 13);
    ylabel(ax, 'Circulating mass, c/M_{crit}', 'FontSize', 13);
catch err
    nf_tw('3b', err);
end

%% c 走廊流量地图
try
    S = nf_sites(p);
    W = [106.6 117.6 27.4 40.6];
    ax = axes(f, 'Position', [0.07 0.025 0.27 0.48]);  hold(ax, 'on');
    if ~isempty(Dt.dem)
        [la, lo, z] = nf_crop(Dt.dem, W, 1);
        image(ax, lo, la, nf_shade(z, c.land, 3000, 0.10, c.sea));
    end
    nf_basemap(ax, Dt.geo, [], 1, [1 1 1], 0.5);
    plot(ax, S.river(:,1), S.river(:,2), '-', 'Color', c.river, 'LineWidth', 1.4);
    fl = nf_flows(res, p);
    L = p.net.lines;  fmax = max(fl(:)) + eps;
    for e = 1:size(L, 1)
        if ~(fl(e) > 0); continue; end
        a = strcmp(S.id, L{e,1});  b = strcmp(S.id, L{e,2});
        if ~any(a) || ~any(b); continue; end
        p0 = [S.lon(a) S.lat(a)];  p1 = [S.lon(b) S.lat(b)];
        isFe = strcmp(L{e,3}, 'Fe');
        col = c.plant;  if ~isFe; col = c.station; end
        nf_arc(ax, p0, p1, 0.18*(2*isFe - 1), col, 0.6 + 5.4*sqrt(fl(e)/fmax));
    end
    nf_marks(ax, S, c, 0.8);
    nf_geoax(ax, W, [108 112 116], [30 34 38]);
    % 线宽参照
    ref = 10^floor(log10(fmax));
    plot(ax, [115.0 116.6], [39.6 39.6], '-', 'Color', [0.3 0.3 0.3], 'LineWidth', 0.6 + 5.4*sqrt(ref/fmax));
    text(ax, 115.8, 39.0, sprintf('%g kt d^{-1}', ref), 'FontName', Dt.st.font, 'FontWeight', 'bold', 'FontSize', 10.5, ...
         'HorizontalAlignment', 'center', 'VerticalAlignment', 'top');
    nf_letter(f, [0.005 0.52], 'c');
catch err
    nf_tw('3c', err);
end

%% d 分省临界循环铁（补充图 N02 画风）：设色为每吉瓦改造容量所需循环铁，实心圆为铁路线居首省份的循环铁量，空心圆为其余省份就地参考
try
    if ~isempty(Dt.R)
        T = Dt.R.T;
        v = double(tcol(T, 'tPerMW'));  v(~isfinite(v)) = NaN;
        hi = ceil(max(v, [], 'omitnan')/100)*100;  if ~(hi > 0); hi = 1; end
        ax = axes(f, 'Position', [0.355 0.005 0.64 0.515]);
        nf_provmap(ax, Dt, v, nf_seq(), [0 hi], struct('cbLabel', 'Circulating iron per retrofit GW (kt GW^{-1})'));
        nf_bubbles(ax, Dt, double(tcol(T, 'MtWin')), double(tcol(T, 'MtSP')), 'Mt');
        nf_letter(f, [0.36 0.53], 'd');
    end
catch err
    nf_tw('3d', err);
end
ap_savefig(Dt.C, f, 'Fig3');
end

function v = prctile_s(x, p)
x = sort(x(isfinite(x)));
if isempty(x); v = 0; return; end
v = x(max(1, min(numel(x), round(p/100*numel(x)))));
end

function [q10, q90, mid, q50] = nf_binq(x, y, e)
mid = (e(1:end-1) + e(2:end))/2;  q10 = nan(size(mid));  q90 = q10;  q50 = q10;
for i = 1:numel(mid)
    v = sort(y(x >= e(i) & x < e(i+1)));
    if numel(v) < 5; continue; end
    q10(i) = v(max(1, round(0.1*numel(v))));  q50(i) = v(round(0.5*numel(v)));  q90(i) = v(round(0.9*numel(v)));
end
end

function fl = nf_flows(res, p)
% 设计点下 CTDF-WM 正常年份各线路的日均运量（千吨/天），对全部测试回合取平均
L = p.net.lines;  fl = zeros(size(L, 1), 1);
if ~isfield(res, 'e3') || ~isfield(res.e3, 'daily'); return; end
d = res.e3.daily;
k = find(strcmp({d.method}, 'M1') & strcmpi({d.scenario}, 'normal'));
if isempty(k); k = find(strcmp({d.method}, 'M1')); end
F = zeros(size(L, 1), 0);
for i = k(:)'
    v = d(i).flow(:);
    if numel(v) == size(L, 1); F(:, end+1) = v; end %#ok<AGROW>
end
if ~isempty(F); fl = mean(F, 2)/1e3; end
end

function nf_arc(ax, p0, p1, bend, col, lw)
% 弧形流线（二次贝塞尔），bend 为向左侧的偏移比例；末端加箭头
t = linspace(0, 1, 40)';  v = p1 - p0;  nv = [-v(2) v(1)];
m = (p0 + p1)/2 + bend*nv;
B = (1 - t).^2*p0 + 2*(1 - t).*t*m + t.^2*p1;
plot(ax, B(:,1), B(:,2), '-', 'Color', [col 0.85], 'LineWidth', lw);
u = B(end,:) - B(end-3,:);  u = u/max(norm(u), eps);  n = [-u(2) u(1)];  s = 0.18 + 0.02*lw;
P = [B(end,:); B(end,:) - s*u + 0.45*s*n; B(end,:) - s*u - 0.45*s*n];
patch(ax, P(:,1), P(:,2), col, 'EdgeColor', 'none');
end

function m = nf_warm()
% 浅米色至赭色（不含近黑色），用于质量等正值量
a = [0.975 0.950 0.910; 0.940 0.800 0.640; 0.890 0.600 0.420; 0.784 0.392 0.235];
x = linspace(0, 1, size(a,1));  xi = linspace(0, 1, 256);
m = [interp1(x, a(:,1), xi, 'pchip')', interp1(x, a(:,2), xi, 'pchip')', interp1(x, a(:,3), xi, 'pchip')'];
end

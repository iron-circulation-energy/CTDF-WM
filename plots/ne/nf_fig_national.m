function nf_fig_national(Dt)
%NF_FIG_NATIONAL 图 5：国家尺度评估（四幅分省地图）
%  a 基准情景最优路线，透明度为蒙特卡洛抽样中最优路线不变的比例，圆圈面积为可保留的煤电装机
%  b 倾斜尖峰地图：省份按最优储能组合中铁循环的放电份额着色，针高为可避免搁浅的煤电资产价值
%  c 铁循环与最优氢路线的平准化储能成本之差（负值表示铁循环更低）
%  d 铁循环与绿氨的平准化储能成本之差（负值表示铁循环更低）
%  情景 × 省份热图与蒙特卡洛配对矩阵移至补充材料（原 N06、N08）
if isempty(Dt.R); error('nf_fig_national:R', '缺少国家评估结果。'); end
c = Dt.col;  st = Dt.st;  R = Dt.R;  T = R.T;
nmT = nf_key(tcol(T, 'name', {}));
win = string(tcol(T, 'winner', {}));
f = figure('Color', 'w', 'Units', 'centimeters', 'Position', [1 1 18.3 14.6], 'PaperUnits', 'centimeters', ...
           'PaperSize', [18.3 14.6], 'Renderer', 'painters', 'InvertHardcopy', 'off');
P = {[0.005 0.505 0.49 0.485], [0.505 0.505 0.49 0.485], [0.005 0.010 0.49 0.485], [0.505 0.010 0.49 0.485]};

%% a 最优路线（透明度：蒙特卡洛一致率；圆圈：可保留装机）
try
    ax = axes(f, 'Position', P{1});
    pS = ones(height(T), 1);
    if isfield(R, 'mc') && isfield(R.mc, 'prov')
        nmM = nf_key(tcol(R.mc.prov, 'name', {}));  ps = tcol(R.mc.prov, 'pSame');
        for i = 1:numel(nmT); k = find(strcmp(nmM, nmT{i}), 1); if ~isempty(k); pS(i) = ps(k); end; end
    end
    rgb = nan(height(T), 3);
    for i = 1:height(T)
        j = find(strcmp(c.routes, win(i)), 1);
        if ~isempty(j); rgb(i,:) = c.routeCol(j,:); end
    end
    nf_provmap(ax, Dt, [], [], [0 1], struct('rgb', rgb, 'alpha', 0.30 + 0.70*pS, 'noCb', true));
    cent = nf_centroids(Dt.geo, nmT);
    gw = tcol(T, 'retroGW');  rmax = 1.7;  ref = 40;
    for i = 1:height(T)
        if gw(i) > 0 && all(isfinite(cent(i,:))); nf_circle(ax, cent(i,:), rmax*sqrt(gw(i)/ref), st.ink); end
    end
    % 框外下方（与 c、d 色条同一位置）：路线配色两列三行，右侧圆圈参照
    on = find(ismember(c.routes, cellstr(win)));            % 图例只列出至少在一个省份胜出的路线
    if isempty(on); on = 1:numel(c.routes); end
    for q = 1:numel(on)
        i = on(q);  x = 73.0 + 30.0*floor((q - 1)/3);  y = 15.6 - 2.2*mod(q - 1, 3);
        patch(ax, x + [0 1.7 1.7 0], y + [-0.6 -0.6 0.6 0.6], c.routeCol(i,:), 'EdgeColor', 'none');
        text(ax, x + 2.3, y, c.routeShort{i}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 10.5, 'VerticalAlignment', 'middle');
    end
    nf_circle(ax, [127.0 12.2], rmax, st.ink);  nf_circle(ax, [127.0 12.2 - rmax/2], rmax/2, st.ink);
    text(ax, 129.5, 13.2, '40 GW', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11, 'VerticalAlignment', 'middle');
    text(ax, 129.5, 11.2, '10 GW', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11, 'VerticalAlignment', 'middle');
    ylim(ax, [10.2 54]);
    nf_letter(f, [P{1}(1) + 0.005, P{1}(2) + P{1}(4)], 'a');
catch err
    nf_tw('5a', err);
end

%% b 铁份额与可保留资产的倾斜尖峰地图
try
    sh = nan(height(T), 1);
    if isfield(R, 'Tport') && isfield(R.Tport, 'base'); sh = tcol(R.Tport.base, 'shareFe'); end
    av = tcol(T, 'assetBn');
    nf_natspikes(f, P{2}, Dt, sh, av, provEnglish(tcol(T, 'short', tcol(T, 'name', {}))));
    nf_letter(f, [P{2}(1) + 0.005, P{2}(2) + P{2}(4)], 'b');
catch err
    nf_tw('5b', err);
end

%% c、d 铁循环相对氢与绿氨的成本差
cm = st.cmDiv;                                 % 负值（铁循环更低）为赭色，正值为青蓝
try
    v = nf_finite(tcol(T, 'feMinusH2'));
    L = nf_lim(v);
    ax = axes(f, 'Position', P{3});
    nf_provmap(ax, Dt, v, cm, [-L L], struct('cbLabel', 'Iron minus hydrogen LCOS (CNY kWh^{-1})', 'cbTicks', [-L 0 L]));
    nf_letter(f, [P{3}(1) + 0.005, P{3}(2) + P{3}(4)], 'c');
catch err
    nf_tw('5c', err);
end
try
    v = nf_finite(tcol(T, 'feMinusNH3'));
    if nnz(isfinite(v)) < 3                                  % 列缺失时由各路线平准化成本重算：最优铁路线 − 绿氨
        try
            fe = [nf_finite(tcol(T, 'FeL')), nf_finite(tcol(T, 'FeX')), nf_finite(tcol(T, 'FeT'))];
            v = min(fe, [], 2, 'omitnan') - nf_finite(tcol(T, 'NH3L'));
        catch
            v = nan(height(T), 1);
        end
    end
    fprintf('          图 5d：铁减绿氨成本差有效 %d 省（NH3L 有效 %d 省）\n', nnz(isfinite(v)), nnz(isfinite(nf_finite(tcol(T, 'NH3L', nan(height(T), 1))))));
    ax = axes(f, 'Position', P{4});
    if nnz(isfinite(v)) >= 3
        L = nf_lim(v);
        nf_provmap(ax, Dt, v, cm, [-L L], struct('cbLabel', 'Iron minus ammonia LCOS (CNY kWh^{-1})', 'cbTicks', [-L 0 L]));
    else
        % 定稿结果未计算绿氨路线（feMinusNH3 全为空）：改画最优路线相对次优路线的成本领先幅度
        fprintf('          图 5d：绿氨单一路线在各省均不可行，改画最优路线成本领先幅度 margin\n');
        v = nf_finite(tcol(T, 'margin'));
        a = sort(v(isfinite(v)));  hi = 1;
        if ~isempty(a); hi = a(max(1, round(0.95*numel(a)))); end
        if ~(hi > 0); hi = 1; end
        nf_provmap(ax, Dt, v, nf_seq(), [0 hi], struct('cbLabel', 'Cost lead of optimal route (CNY kWh^{-1})'));
    end
    nf_letter(f, [P{4}(1) + 0.005, P{4}(2) + P{4}(4)], 'd');
catch err
    nf_tw('5d', err);
end
ap_savefig(Dt.C, f, 'Fig5');
end

%% ---------------------------------------------------------------------------
function v = nf_finite(v)
v = double(v);  v(~isfinite(v)) = NaN;
end

function L = nf_lim(v)
a = sort(abs(v(isfinite(v))));
if isempty(a); L = 1; return; end
L = a(max(1, round(0.95*numel(a))));
L = max(L, eps);
s = 10^floor(log10(L));  L = ceil(L/s*2)/2*s;          % 取整到 0.5 个数量级
end

function cent = nf_centroids(geo, nmT)
cent = nan(numel(nmT), 2);
gk = nf_key(geo.names);
for i = 1:numel(nmT)
    k = find(strcmp(gk, nmT{i}), 1);
    if isempty(k); continue; end
    best = 0;
    for q = 1:numel(geo.polys{k})
        P = geo.polys{k}{q};  if max(P(:,2)) < 18; continue; end
        x = P(:,1);  y = P(:,2);  x2 = circshift(x, -1);  y2 = circshift(y, -1);
        a = x.*y2 - x2.*y;  A = sum(a)/2;
        if abs(A) > best
            best = abs(A);  cent(i,:) = [sum((x + x2).*a) sum((y + y2).*a)]/(6*A);
        end
    end
end
end

function nf_circle(ax, p, r, col)
t = linspace(0, 2*pi, 80);
plot(ax, p(1) + r*cos(t)/cosd(35), p(2) + r*sin(t), '-', 'Color', col, 'LineWidth', 0.8);
end

function nf_natspikes(f, rect, Dt, sh, av, pname)
% 全国倾斜尖峰地图：斜切压扁的省份底图（按铁份额着色）+ 可保留资产价值针 + 西南角的色条与针图例
st = Dt.st;  geo = Dt.geo;  T = Dt.R.T;
ax = axes(f, 'Position', rect);  hold(ax, 'on');  axis(ax, 'off');  axis(ax, 'equal');
sk = tand(14);  sy = 0.55;  cl = cosd(35);
Tf = @(P) [(P(:,1) - 73)*cl - sk*(P(:,2) - 18), sy*(P(:,2) - 18)];
cm = st.cmOrg;
gk = nf_key(geo.names);  nmT = nf_key(tcol(T, 'name', {}));
fc = repmat([0.93 0.92 0.90], numel(geo.polys), 1);
for i = 1:numel(nmT)
    k = find(strcmp(gk, nmT{i}), 1);
    if ~isempty(k) && isfinite(sh(i)); fc(k,:) = cm(1 + round(255*min(max(sh(i), 0), 1)), :); end
end
for pass = 1:2
    for i = 1:numel(geo.polys)
        for q = 1:numel(geo.polys{i})
            P = geo.polys{i}{q};  if max(P(:,2)) < 18; continue; end
            V = Tf(P);
            if pass == 1; patch(ax, V(:,1) + 0.5, V(:,2) - 0.6, [0.80 0.85 0.90], 'EdgeColor', 'none');
            else; patch(ax, V(:,1), V(:,2), fc(i,:), 'EdgeColor', [0.80 0.76 0.70], 'LineWidth', 0.35); end
        end
    end
end
cent = nf_centroids(geo, nmT);
C = Tf(cent);
Hs = 11/max([av(:); eps]);
for i = 1:size(C, 1)
    if ~all(isfinite(C(i,:))); continue; end
    if av(i) > 0
        patch(ax, [C(i,1) - 0.42, C(i,1) + 0.42, C(i,1)], [C(i,2), C(i,2), C(i,2) + Hs*av(i)], st.navy, ...
              'EdgeColor', [0.10 0.10 0.12], 'LineWidth', 0.5);
    end
    plot(ax, C(i,1), C(i,2), 'o', 'MarkerSize', 2.5, 'MarkerFaceColor', st.ink, 'MarkerEdgeColor', 'none');
end
[~, o] = sort(av, 'descend');  o = o(isfinite(av(o)) & av(o) > 0);  o = o(1:min(5, numel(o)));
used = [];
for r = 1:numel(o)
    i = o(r);  if ~all(isfinite(C(i,:))); continue; end
    top = C(i,2) + Hs*av(i);  yt = top + 0.4;               % 逐行避让，标注互不重叠
    while any(abs(yt - used) < 1.6); yt = yt + 1.6; end
    used(end+1) = yt; %#ok<AGROW>
    plot(ax, [C(i,1) C(i,1) + 0.6], [top yt], '-', 'Color', [0.55 0.55 0.57], 'LineWidth', 0.4);
    text(ax, C(i,1) + 0.6, yt, pname{i}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 10.5, ...
         'Color', st.ink, 'VerticalAlignment', 'bottom');
end
% 西南角：铁份额色条与针图例（坐标轴内，随图缩放）
x0 = -4;  x1 = 14;  y0 = -3.2;  h = 0.7;
for j = 1:64
    patch(ax, x0 + (x1 - x0)*[(j-1) j j (j-1)]/64, y0 + [0 0 h h], cm(1 + round(255*(j - 0.5)/64), :), 'EdgeColor', 'none');
end
plot(ax, [x0 x1], [y0 y0], '-', 'Color', [0.45 0.45 0.45], 'LineWidth', 0.8);
gr = [0.45 0.45 0.45];
text(ax, x0, y0 - 0.4, '0', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11, 'Color', gr, 'VerticalAlignment', 'top');
text(ax, x1, y0 - 0.4, '100', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11, 'Color', gr, 'VerticalAlignment', 'top', 'HorizontalAlignment', 'right');
text(ax, x0, y0 - 2.6, 'Iron share of discharge (%)', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 12, 'VerticalAlignment', 'top');
patch(ax, 30 + [0 0.9 0.45], y0 - 0.3 + [0 0 1.8], st.navy, 'EdgeColor', 'none');
text(ax, 31.3, y0 + 0.5, 'Retained coal assets', 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11.5, 'VerticalAlignment', 'middle');
xlim(ax, [-6 52]);  ylim(ax, [-7.5 max([30, used + 1.5])]);
end

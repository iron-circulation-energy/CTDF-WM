function nf_fig_corridor(Dt)
%NF_FIG_CORRIDOR 图 2：浩吉铁路—长江走廊
%  a 中国地形晕渲，省份按国家评估基准情景的最优路线半透明着色，标出浩吉铁路、长江与走廊范围，海面嵌南海诸岛附图
%  a 右侧：走廊放大图（地形晕渲、铁粉南下与铁锈北返的双线、还原站、枢纽与改造电厂，电厂面积按装机）
%  b 走廊三维地形块（竖针站点、铁路与长江贴地绘制），右侧两张小热图为 14 天干旱中各电厂铁裕度（CTDF-WM 与随机 MPC）
p = Dt.p;  c = Dt.col;  st = Dt.st;  geo = Dt.geo;
S = nf_sites(p);
W = [106.6 117.6 27.4 40.6];                                  % 走廊窗口（经度、纬度）
f = figure('Color', 'w', 'Units', 'centimeters', 'Position', [1 1 18.3 16.4], 'PaperUnits', 'centimeters', ...
           'PaperSize', [18.3 16.4], 'Renderer', 'opengl', 'InvertHardcopy', 'off', 'UserData', 'raster');

%% a 中国地形晕渲与最优路线
try
    ax = axes(f, 'Position', [0.06 0.51 0.58 0.48]);  hold(ax, 'on');
    if ~isempty(Dt.dem)
        [la, lo, z] = nf_crop(Dt.dem, [72 136 15.5 55], 2);
        image(ax, lo, la, nf_shade(z, c.land, 5000, 0.06, c.sea));
    else
        set(ax, 'Color', c.sea);
    end
    [fillC, winR] = nf_route_fill(Dt, geo, c);
    nf_basemap(ax, geo, fillC, 0.42, [1 1 1], 0.35);
    plot(ax, S.river(:,1), S.river(:,2), '-', 'Color', c.river, 'LineWidth', 1.4);
    plot(ax, S.rail(:,1), S.rail(:,2), '-', 'Color', c.rail, 'LineWidth', 1.4);
    rectangle(ax, 'Position', [W(1) W(3) W(2)-W(1) W(4)-W(3)], 'EdgeColor', c.mpc, 'LineWidth', 1.0);
    nf_inset(ax, geo, [126.3 134.8 16.6 27.6], c);
    nf_geoax(ax, [73 135 16 54], [80 100 120], [20 30 40 50]);
    nf_letter(f, [0.004 0.995], 'a');
catch err
    nf_tw('2a', err);
end

%% a 下方：路线配色图例（两行三列）
try
    nf_route_key(f, [0.06 0.415 0.92 0.055], nf_route_only(c, winR));
catch err
    nf_tw('2a 图例', err);
end

%% a 右侧：走廊放大图
try
    az = axes(f, 'Position', [0.665 0.51 0.325 0.48]);  hold(az, 'on');
    if ~isempty(Dt.dem)
        [la, lo, z] = nf_crop(Dt.dem, W, 1);
        image(az, lo, la, nf_shade(z, c.land, 3000, 0.10, c.sea));
    end
    nf_basemap(az, geo, [], 1, [1 1 1], 0.5);
    plot(az, S.river(:,1), S.river(:,2), '-', 'Color', c.river, 'LineWidth', 2.0);
    nf_twin(az, S.rail, 0.11, c.plant, c.station, 2.2);         % 铁粉南下（赭）与铁锈北返（青）
    nf_marks(az, S, c, 1.0);
    nf_geoax(az, W, [108 112 116], [30 34 38]);
    set(az, 'XColor', c.mpc, 'YColor', c.mpc, 'LineWidth', 1.0);
catch err
    nf_tw('2a 放大图', err);
end

%% b 三维地形块
try
    if ~isempty(Dt.dem)
        [la, lo, z] = nf_crop(Dt.dem, W, 4);
        nf_block(f, [-0.06 -0.02 0.98 0.46], la, lo, z, S, c, st);
    end
    nf_letter(f, [0.004 0.405], 'b');
catch err
    nf_tw('2b', err);
end

%% b 右侧：干旱期间各电厂铁裕度小热图
try
    [M1, M2, xd] = nf_drought_margin(Dt);
    if ~isempty(M1)
        L = max(abs([M1(:); M2(:)])) + eps;  cl = [-L L];          % 与图 4a 同一发散色带（赭为缺铁、青为富余）
        nf_card(f, [0.715 0.265 0.265 0.11], xd, M1, st.cmDiv, cl, 'C', c.ctdf, false);
        nf_card(f, [0.715 0.125 0.265 0.11], xd, M2, st.cmDiv, cl, 'M', c.mpc, true);
        axc = axes(f, 'Position', [0.715 0.075 0.265 0.012], 'Visible', 'off');
        colormap(axc, st.cmDiv);  caxis(axc, cl);
        cb = colorbar(axc, 'southoutside');  cb.Position = [0.715 0.075 0.265 0.011];
        cb.FontName = st.font;  cb.FontSize = 10.5;  cb.FontWeight = 'bold';  cb.TickDirection = 'out';
        cb.Label.String = 'Plant iron margin (kt)';  cb.Label.FontSize = 11.5;  cb.Label.FontWeight = 'bold';
    end
catch err
    nf_tw('2b 小热图', err);
end

%% 图例
try
    axL = axes(f, 'Position', [0.01 0.255 0.42 0.13], 'Visible', 'off');  hold(axL, 'on');
    axis(axL, [0 1 0 1]);
    it = {'h', c.station, 'Reduction station'; 's', c.hub, 'Rail–water hub'; 'o', c.plant, 'Retrofitted plant'; ...
          '-', c.plant, 'Iron powder'; '-', c.station, 'Rust'; '-', c.river, 'Yangtze River'; ...
          'C', c.ctdf, 'CTDF-WM'; 'M', c.mpc, 'Stochastic MPC'};
    x = 0.0;
    for i = 1:size(it, 1)
        x = 0.5*(i > 4);  y = 0.88 - 0.25*mod(i - 1, 4);
        if strcmp(it{i,1}, '-')
            plot(axL, x + [0 0.06], [y y], '-', 'Color', it{i,2}, 'LineWidth', 2.4);
        elseif any(strcmp(it{i,1}, {'C','M'}))
            plot(axL, x + 0.03, y, 'o', 'MarkerSize', 11, 'MarkerFaceColor', it{i,2}, 'MarkerEdgeColor', 'w');
            text(axL, x + 0.03, y, it{i,1}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 9, 'Color', 'w', ...
                 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
        else
            plot(axL, x + 0.03, y, it{i,1}, 'MarkerSize', 8, 'MarkerFaceColor', it{i,2}, 'MarkerEdgeColor', 'w');
        end
        text(axL, x + 0.075, y, it{i,3}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 12, 'VerticalAlignment', 'middle');
    end
catch err
    nf_tw('2 图例', err);
end
ap_savefig(Dt.C, f, 'Fig2');
end

%% ---------------------------------------------------------------------------
function [fillC, win] = nf_route_fill(Dt, geo, c)
% 各省基准情景最优路线的颜色（与标准地图省份顺序对应）
fillC = nan(numel(geo.polys), 3);  win = strings(numel(geo.polys), 1);
if isempty(Dt.R); return; end
T = Dt.R.T;
nm = nf_key(tcol(T, 'name', {}));
w = string(tcol(T, 'winner', {}));
for i = 1:numel(geo.names)
    k = find(strcmp(nm, nf_key(geo.names{i})), 1);
    if isempty(k); continue; end
    j = find(strcmp(c.routes, w(k)), 1);
    if isempty(j); continue; end
    fillC(i,:) = c.routeCol(j,:);  win(i) = w(k);
end
end

function c = nf_route_only(c, win)
% 图例只列出至少在一个省份胜出的路线
k = ismember(c.routes, cellstr(win(win ~= "")));
if any(k); c.routes = c.routes(k);  c.routeCol = c.routeCol(k,:);  c.routeShort = c.routeShort(k); end
end

function nf_route_key(f, rect, c)
% 主图与放大图下方的路线配色图例（两行三列）
st = ap_style();
ax = axes(f, 'Position', rect, 'Visible', 'off');  hold(ax, 'on');  axis(ax, [0 1 0 1]);
for i = 1:numel(c.routes)
    r = floor((i - 1)/3);  q = mod(i - 1, 3);
    x = 0.0 + 0.30*q;  y = 0.75 - 0.5*r;
    patch(ax, x + [0 0.025 0.025 0], y + [-0.17 -0.17 0.17 0.17], c.routeCol(i,:), 'EdgeColor', 'none', 'FaceAlpha', 0.8);
    text(ax, x + 0.032, y, c.routeShort{i}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11, 'VerticalAlignment', 'middle');
end
end

function nf_twin(ax, P, off, c1, c2, lw)
% 沿铁路的双线：一侧为铁粉南下，另一侧为铁锈北返，末端各加箭头
d = [diff(P(:,1)) diff(P(:,2))];  d = [d; d(end,:)];
nrm = [-d(:,2) d(:,1)]./max(sqrt(sum(d.^2, 2)), eps);
A = P + off*nrm;  B = P - off*nrm;
plot(ax, A(:,1), A(:,2), '-', 'Color', c1, 'LineWidth', lw);
plot(ax, B(:,1), B(:,2), '-', 'Color', c2, 'LineWidth', lw);
nf_head(ax, A(end-1,:), A(end,:), c1, 0.32);
nf_head(ax, B(2,:), B(1,:), c2, 0.32);
end

function nf_head(ax, a, b, col, s)
u = (b - a)/max(norm(b - a), eps);  n = [-u(2) u(1)];
P = [b; b - s*u + 0.45*s*n; b - s*u - 0.45*s*n];
patch(ax, P(:,1), P(:,2), col, 'EdgeColor', 'none');
end

function nf_block(f, rect, la, lo, z, S, c, st)
% 走廊三维地形块：晕渲地表、南侧与东侧切面（自东南方向观察）、贴地的铁路与长江、竖针站点
ax = axes(f, 'Position', rect, 'Color', 'none');  hold(ax, 'on');
z = max(z, 0);  [Lo, La] = meshgrid(lo, la);  ve = 0.0016;  Zs = z*ve;
rgb = nf_shade(z, c.land, max(z(:))*1.05, 0.08, c.sea);
surf(ax, Lo, La, Zs, rgb, 'EdgeColor', 'none', 'FaceColor', 'interp', 'FaceLighting', 'none');
base = min(Zs(:)) - 0.08*(max(Zs(:)) - min(Zs(:)) + 1);
side = [0.549 0.482 0.400];
fill3(ax, [Lo(1,:) fliplr(Lo(1,:))], [La(1,:) fliplr(La(1,:))], [Zs(1,:) base*ones(1, size(Zs,2))], side, 'EdgeColor', 'none');
fill3(ax, [Lo(:,end)' fliplr(Lo(:,end)')], [La(:,end)' fliplr(La(:,end)')], [Zs(:,end)' base*ones(1, size(Zs,1))], side*0.85, 'EdgeColor', 'none');
zat = @(x, y) interp2(Lo, La, Zs, min(max(x, lo(1)), lo(end)), min(max(y, la(1)), la(end)), 'linear');
H = 0.55*(max(Zs(:)) - base);
lift = 0.02*H;
% 贴地的长江与铁路（铁路画为铁粉、铁锈两条细线）
in = @(P) P(:,1) >= lo(1) & P(:,1) <= lo(end) & P(:,2) >= la(1) & P(:,2) <= la(end);
Q = S.river(in(S.river), :);  Q = nf_dense(Q, 60);
plot3(ax, Q(:,1), Q(:,2), zat(Q(:,1), Q(:,2)) + lift, '-', 'Color', c.river, 'LineWidth', 2.2);
Q = nf_dense(S.rail, 80);
d = [diff(Q(:,1)) diff(Q(:,2))];  d = [d; d(end,:)];  nrm = [-d(:,2) d(:,1)]./max(sqrt(sum(d.^2, 2)), eps);
A = Q + 0.09*nrm;  B = Q - 0.09*nrm;
plot3(ax, A(:,1), A(:,2), zat(A(:,1), A(:,2)) + lift, '-', 'Color', c.plant, 'LineWidth', 2.2);
plot3(ax, B(:,1), B(:,2), zat(B(:,1), B(:,2)) + lift, '-', 'Color', c.station, 'LineWidth', 2.2);
% 竖针站点
mk = {'R', 'h', c.station, 13, 1.00; 'H', 's', c.hub, 9, 0.70; 'P', 'o', c.plant, 9, 0.85};
for q = 1:size(mk, 1)
    id = find(S.type == mk{q,1});
    for i = id(:)'
        z0 = zat(S.lon(i), S.lat(i));  h = H*mk{q,5};
        ms = mk{q,4};  if mk{q,1} == 'P' && isfinite(S.MW(i)); ms = 7 + 4*(S.MW(i)/1000); end
        plot3(ax, [S.lon(i) S.lon(i)], [S.lat(i) S.lat(i)], [z0 z0 + h], '-', 'Color', mk{q,3}, 'LineWidth', 1.3);
        plot3(ax, S.lon(i), S.lat(i), z0 + h, mk{q,2}, 'MarkerSize', ms, 'MarkerFaceColor', mk{q,3}, ...
              'MarkerEdgeColor', 'w', 'LineWidth', 0.7);
    end
end
axis(ax, 'off');  view(ax, 62, 28);  set(ax, 'Projection', 'orthographic', 'Clipping', 'off');
pbaspect(ax, [cosd(34)*(lo(end) - lo(1))/(la(end) - la(1)) 1 0.22]);
xlim(ax, [lo(1) lo(end)]);  ylim(ax, [la(1) la(end)]);  zlim(ax, [base max(Zs(:)) + 1.1*H]);
end

function Q = nf_dense(P, n)
% 折线按弧长加密，便于贴地绘制
if size(P, 1) < 2; Q = P; return; end
s = [0; cumsum(sqrt(sum(diff(P).^2, 2)))];
[s, u] = unique(s);  P = P(u, :);
t = linspace(0, s(end), n)';
Q = [interp1(s, P(:,1), t) interp1(s, P(:,2), t)];
end

function [M1, M2, xd] = nf_drought_margin(Dt)
% 14 天干旱代表回合中各电厂铁裕度（千吨），横轴为距干旱开始的天数（−10 至 30 天）
M1 = [];  M2 = [];  xd = -10:30;
if ~isfield(Dt.res, 'e3') || ~isfield(Dt.res.e3, 'traces'); return; end
tr = Dt.res.e3.traces;
fnd = @(m) find(strcmp({tr.method}, m) & strcmpi({tr.scenario}, 'drought'), 1);
k1 = fnd('M1');  k2 = fnd('M2');
if isempty(k1) || isempty(k2); return; end
M1 = nf_margin_mat(tr(k1), xd);  M2 = nf_margin_mat(tr(k2), xd);
end

function M = nf_margin_mat(tr, xd)
t = tr.trace;  st0 = t.warmup + 1;
if isfield(tr.ext, 'start'); st0 = tr.ext.start; end
x = (1:size(t.muFe, 2)) - st0;
M = nan(size(t.muFe, 1), numel(xd));
for i = 1:size(t.muFe, 1)
    M(i,:) = interp1(x, t.muFe(i,:)/1e3, xd, 'linear', NaN);
end
end

function nf_card(f, rect, xd, M, cm, cl, badge, bc, showX)
% 小热图卡片：行为电厂、列为距干旱开始的天数，左上角圆形徽标对应方法
st = ap_style();
ax = axes(f, 'Position', rect);
imagesc(ax, xd, 1:size(M,1), M);  colormap(ax, cm);  caxis(ax, cl);
set(ax, 'YDir', 'normal', 'YTick', [], 'XTick', [0 14 28], 'Box', 'on', 'LineWidth', 0.6, 'TickDir', 'out', ...
    'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 10.5, 'XColor', [0.33 0.33 0.33], 'YColor', [0.33 0.33 0.33]);
if ~showX; set(ax, 'XTickLabel', {}); end                         % 上方卡片不写刻度，避免压住下方徽标
hold(ax, 'on');
plot(ax, [0 0], [0.5 size(M,1) + 0.5], '--', 'Color', 'w', 'LineWidth', 0.9);
plot(ax, [14 14], [0.5 size(M,1) + 0.5], '--', 'Color', 'w', 'LineWidth', 0.9);
annotation(f, 'ellipse', [rect(1) - 0.012, rect(2) + rect(4) - 0.012, 0.024, 0.024], 'FaceColor', bc, 'Color', 'w', 'LineWidth', 0.6);
annotation(f, 'textbox', [rect(1) - 0.012, rect(2) + rect(4) - 0.012, 0.024, 0.024], 'String', badge, 'FontName', st.font, ...
    'FontWeight', 'bold', 'FontSize', 10.5, 'Color', 'w', 'EdgeColor', 'none', 'Margin', 0, ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
end

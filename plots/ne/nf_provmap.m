function nf_provmap(ax, Dt, val, cmap, cl, o)
%NF_PROVMAP 分省设色地图，画风与补充图 N01、N02 一致：白色省界、青绿分级设色、
%  省名灰字标注（可选）、框外左下横向色条（灰色刻度）、框内右下南海诸岛附图（附图下注名称与审图号）
%  val：与 Dt.R.T 行对应的数值（NaN 或 Inf 为不适用，浅灰）；cmap、cl：色带与范围（cmap 为空时用青绿序列色）
%  o.rgb    ：与 Dt.R.T 行对应的 RGB（分类图，忽略 val）；o.alpha：透明度
%  o.labels ：true 标注全部省份英文名，或给出英文名元胞只标注其中省份；o.cbLabel：色条标题（只写量名）；o.cbTicks：色条刻度；o.noCb：不画色条
if nargin < 6; o = struct(); end
if isempty(cmap); cmap = nf_seq(); end
st = Dt.st;  geo = Dt.geo;  c = Dt.col;  T = Dt.R.T;
gk = nf_key(geo.names);
nm = nf_key(tcol(T, 'name', {}));
hold(ax, 'on');  axis(ax, 'off');
noData = [0.92 0.92 0.92];
fill = repmat(noData, numel(geo.polys), 1);
al = ones(numel(geo.polys), 1);
n = size(cmap, 1);
for i = 1:numel(nm)
    k = find(strcmp(gk, nm{i}), 1);
    if isempty(k); continue; end
    if isfield(o, 'rgb')
        if all(isfinite(o.rgb(i,:))); fill(k,:) = o.rgb(i,:); end
    elseif isfinite(val(i))
        q = 1 + round((n - 1)*min(max((val(i) - cl(1))/max(cl(2) - cl(1), eps), 0), 1));
        fill(k,:) = cmap(q,:);
    end
    if isfield(o, 'alpha') && isfinite(o.alpha(i)); al(k) = o.alpha(i); end
end
W = [73.0 135.5 17.5 54.0];
nf_basemap(ax, geo, repmat(noData, numel(geo.polys), 1), 1, [1 1 1], 0.45);
nf_basemap(ax, geo, fill, al, [1 1 1], 0.55);
% 南海诸岛附图：框内右下角，附图下方注名称，框外注审图号
nf_inset(ax, geo, [127.9 134.9 21.2 30.3], c, true);
text(ax, 131.4, 18.0, {'South China', 'Sea Islands'}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 7.5, ...
     'Color', [0.35 0.35 0.37], 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
text(ax, W(2), 17.2, 'GS(2024)0650', 'FontName', st.font, 'FontSize', 6.5, 'Color', [0.55 0.56 0.58], ...
     'HorizontalAlignment', 'right', 'VerticalAlignment', 'top');
if isfield(o, 'labels') && ~isempty(o.labels) && ~(islogical(o.labels) && ~o.labels)
    cent = nf_cent(geo, nm);
    en = provEnglish(tcol(T, 'short', tcol(T, 'name', {})));
    for i = 1:numel(nm)
        if ~all(isfinite(cent(i,:))); continue; end
        if iscell(o.labels) && ~any(strcmp(o.labels, en{i})); continue; end
        tc = [0.25 0.25 0.25];                                   % 深色省份上用白字
        if ~isfield(o, 'rgb') && isfinite(val(i)) && (val(i) - cl(1))/max(cl(2) - cl(1), eps) > 0.6; tc = [1 1 1]; end
        text(ax, cent(i,1), cent(i,2), en{i}, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 9, ...
             'Color', tc, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
    end
end
yl = [17.5 54.0];
if ~isfield(o, 'noCb') || ~o.noCb
    % 框外左下横向色条：色带上沿为黑色细线，刻度与数字为灰色，标题在下
    x0 = 73.0;  x1 = 96.0;  y0 = 15.6;  h = 1.3;
    m = 96;
    for j = 1:m
        cc = cmap(1 + round((n - 1)*(j - 0.5)/m), :);
        patch(ax, x0 + (x1 - x0)*[(j-1) j j (j-1)]/m, y0 + [0 0 h h], cc, 'EdgeColor', 'none');
    end
    plot(ax, [x0 x1], [y0 y0], '-', 'Color', [0.45 0.45 0.45], 'LineWidth', 0.8);
    if isfield(o, 'cbTicks'); tk = o.cbTicks; else; tk = nf_nice(cl); end
    for v = tk(:)'
        xv = x0 + (x1 - x0)*(v - cl(1))/max(cl(2) - cl(1), eps);
        plot(ax, [xv xv], y0 - [0 0.45], '-', 'Color', [0.45 0.45 0.45], 'LineWidth', 0.6);
        text(ax, xv, y0 - 0.7, nf_num(v), 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 11, ...
             'Color', [0.45 0.45 0.45], 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top');
    end
    if isfield(o, 'cbLabel')
        text(ax, x0 + 0.5, y0 - 2.9, o.cbLabel, 'FontName', st.font, 'FontWeight', 'bold', 'FontSize', 12, ...
             'Color', st.ink, 'VerticalAlignment', 'top');
    end
    yl(1) = 10.2;
end
axis(ax, [72.0 136.5 yl]);  daspect(ax, [1/cosd(35) 1 1]);
end

function tk = nf_nice(cl)
% 约 4 个整齐刻度（1、2、2.5、5 × 10^k 步长），落在色条范围内
r = cl(2) - cl(1);  if r <= 0; tk = cl(1); return; end
e = 10^floor(log10(r/3));  b = [1 2 2.5 5 10]*e;
d = b(find(r./b <= 4, 1));  if isempty(d); d = b(end); end
tk = ceil(cl(1)/d - 1e-9)*d : d : cl(2) + 1e-9;
end

function s = nf_num(v)
if abs(v - round(v)) < 1e-9; s = sprintf('%d', round(v)); else; s = sprintf('%.2g', v); end
end

function cent = nf_cent(geo, nm)
cent = nan(numel(nm), 2);  gk = nf_key(geo.names);
for i = 1:numel(nm)
    k = find(strcmp(gk, nm{i}), 1);  if isempty(k); continue; end
    best = 0;
    for q = 1:numel(geo.polys{k})
        P = geo.polys{k}{q};  if max(P(:,2)) < 18; continue; end
        x = P(:,1);  y = P(:,2);  x2 = circshift(x, -1);  y2 = circshift(y, -1);
        a = x.*y2 - x2.*y;  A = sum(a)/2;
        if abs(A) > best; best = abs(A); cent(i,:) = [sum((x + x2).*a) sum((y + y2).*a)]/(6*A); end
    end
end
end

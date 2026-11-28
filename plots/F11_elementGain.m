function F11_elementGain(e5, S, outBase, target)
%F11_ELEMENTGAIN Figure 4b: gains and significance from CTDF-WM components (volcano plot; vertical color bands show each component's mean gain; E5).
%   Each point is a component × metric: horizontal axis is gain (control − CTDF-WM)/|control| (clipped to [−60%, 100%]); the control differs only in that component;
%   vertical axis is −log10 P, with P from a paired t-test (operating metrics pF, ShedMWh, Cost paired by year × seed × scenario in e5.episodes;
%   prediction metrics ConsErrT, NegFrac, W1 paired by seed in e5.raw; with insufficient samples, P is NaN and the point lies on the horizontal axis).
%   Dashed lines mark P = 0.05 and 10% gain; the light-red upper-right region denotes significant gains; point size ∝ gain; the red ring marks the component with the largest supply-risk gain;
%   vertical color bands show each component's mean gain across all available metrics. CTDF-WM metric values appear in the caption; mark NA if a metric is unavailable for CTDF-WM or its control.
if nargin < 4
    target = [];
end
% Per-state prediction records (final γ): average over seeds first, then pair by state; the four controls make exactly the same decisions as CTDF-WM, so compare prediction metrics only
PR = e5.predictionRaw;
gm = max(PR.gamma);
PR = PR(abs(PR.gamma - gm) < 1e-12, :);
nmAll = {'full', 'noNull', 'noTerminal', 'gauss', 'noCurr'};
enName = containers.Map(nmAll, {'CTDF-WM', 'Velocity projection', 'Terminal projection', 'Dirichlet source', ...
    'Horizon curriculum'});
mt = {'ConsErrT', 'Mass error'; 'NegFrac', 'Negative samples'; 'W1', 'W_1 distance'; ...
    'ValueErr', 'Value error'; 'RiskErr', 'Risk error'};
mt = mt(ismember(mt(:, 1), PR.Properties.VariableNames), :);
meth = cellstr(PR.Method);
st = PR.state;
us = unique(st);
names = nmAll(ismember(nmAll, meth));
if ~any(strcmp(names, 'full'))
    return;
end
rows = setdiff(names, {'full'}, 'stable');
nr = numel(rows);
nc = size(mt, 1);
A = struct();                                            % A.(metric)(method, state)
for b = 1:nc
    M = nan(numel(names), numel(us));
    v = PR.(mt{b, 1});
    for a = 1:numel(names)
        for q = 1:numel(us)
            sel = strcmp(meth, names{a}) & st == us(q) & isfinite(v);
            if any(sel), M(a, q) = mean(v(sel)); end
        end
    end
    A.(mt{b, 1}) = M;
end
iF = find(strcmp(names, 'full'), 1);
G = nan(nr, nc);
Pv = nan(nr, nc);
for b = 1:nc
    M = A.(mt{b, 1});
    b0 = mean(M(iF, :), 'omitnan');
    for a = 1:nr
        ia = find(strcmp(names, rows{a}), 1);
        v = mean(M(ia, :), 'omitnan');
        if isfinite(v) && isfinite(b0) && abs(v) > eps
            G(a, b) = max(-0.6, min(1, (v - b0) / abs(v)));
        end
        d = M(ia, :) - M(iF, :);
        d = d(isfinite(d));
        if numel(d) >= 2 && std(d) > 0
            t = mean(d) / (std(d) / sqrt(numel(d)));
            df = numel(d) - 1;
            Pv(a, b) = betainc(df / (df + t ^ 2), df / 2, 0.5);
        end
    end
end
rowLab = cellfun(@(n) enName(n), rows, 'UniformOutput', false);
pal = [S.hero; S.slate; S.teal; S.sand; S.sky; S.mute];
mk = {'o', 's', '^', 'd', 'v', 'p'};                     % Shape distinguishes metrics; color distinguishes components
Y = -log10(Pv);
Y(~isfinite(Y)) = 0;
ycap = 20;                                               % Conservation metrics have extremely small P values; cap the vertical axis at 20 and mark capped points with hollow symbols
capped = Y > ycap;
Y = min(Y, ycap);
ymax = ycap * 1.08;
thr = -log10(0.05);
[fig, P, isPanel] = panelHost(S, 6.4, 4.8, target);
ax = axes(fig, 'Position', P([0.13, 0.14, 0.84, 0.80]));
hold(ax, 'on');
patch(ax, [-0.65, 1.05, 1.05, -0.65], [0, 0, thr, thr], [0.95, 0.955, 0.96], 'EdgeColor', 'none');
patch(ax, [0, 1.05, 1.05, 0], [thr, thr, ymax, ymax], [0.985, 0.925, 0.905], 'EdgeColor', 'none');
plot(ax, [-0.65, 1.05], [thr, thr], '--', 'Color', S.ink, 'LineWidth', 0.7);
plot(ax, [0, 0], [0, ymax], '-', 'Color', S.axis, 'LineWidth', 0.6);
for a = 1:nr
    c = pal(1 + mod(a - 1, size(pal, 1)), :);
    for b = 1:nc
        if ~isfinite(G(a, b))
            continue;
        end
        m = mk{1 + mod(b - 1, numel(mk))};
        if Y(a, b) > thr
            fc = c;
            if capped(a, b), fc = 'w'; end
            scatter(ax, G(a, b), Y(a, b), 60, c, m, 'filled', 'MarkerFaceColor', fc, 'MarkerEdgeColor', c, 'LineWidth', 1.2);
        else
            scatter(ax, G(a, b), Y(a, b), 34, [0.70, 0.74, 0.78], m, 'filled', 'MarkerEdgeColor', 'w', 'LineWidth', 0.4);
        end
    end
end
xlim(ax, [-0.65, 1.05]);
ylim(ax, [0, ymax]);
styleAxes(ax, S);
set(ax, 'XTick', -0.5:0.25:1, 'XTickLabel', arrayfun(@(v) sprintf('%.0f%%', 100 * v), -0.5:0.25:1, 'UniformOutput', false), ...
    'YTick', 0:5:20, 'YTickLabel', {'0', '5', '10', '15', '\geq20'});
xlabel(ax, lab(S, '要素带来的提升', 'Improvement from the element'));
ylabel(ax, '-log_{10} P');
text(ax, -0.62, thr, 'P = 0.05', 'HorizontalAlignment', 'left', 'VerticalAlignment', 'bottom', ...
    'FontSize', S.fs - 1.5, 'Color', S.ink);
% Legend: components (colors) at upper left, metrics (shapes) below
items = struct('kind', {}, 'color', {}, 'label', {}, 'alpha', {}, 'lw', {});
for a = 1:nr
    items(end + 1) = struct('kind', 'dot', 'color', pal(1 + mod(a - 1, size(pal, 1)), :), 'label', rowLab{a}, ...
        'alpha', 1, 'lw', 1); %#ok<AGROW>
end
drawLegendBox(fig, P([0.15, 0.70, 0.36, 0.22]), items, S, 1, S.fs - 1.6);
al = axes(fig, 'Position', P([0.15, 0.42, 0.36, 0.26]), 'Visible', 'off');
hold(al, 'on');
xlim(al, [0, 1]);
shown = find(any(isfinite(G), 1));                      % List only metrics with numeric values
ylim(al, [0.5, max(numel(shown), 1) + 0.5]);
set(al, 'YDir', 'reverse');
for r = 1:numel(shown)
    b = shown(r);
    plot(al, 0.06, r, mk{1 + mod(b - 1, numel(mk))}, 'MarkerSize', 6, 'MarkerFaceColor', [0.45, 0.45, 0.45], ...
        'MarkerEdgeColor', [0.45, 0.45, 0.45]);
    text(al, 0.14, r, mt{b, 2}, 'FontSize', S.fs - 1.6, 'Color', S.ink, 'VerticalAlignment', 'middle');
end
finishFigure(fig, S, outBase, isPanel, sprintf('Paired over %d states at \\gamma = %.2f; grey: P \\geq 0.05; open: P < 10^{-20}', ...
    numel(us), gm));
end

function p = pairedP(T, key, a, b, f, by)
%PAIREDP Two-sided paired t-test P value (no Statistics Toolbox dependency): align column f for groups key = a and key = b using the by columns.
p = NaN;
if isempty(T)
    return;
end
k = tcol(T, key, {});
v = tcol(T, f);
if isempty(k) || isempty(v)
    return;
end
ia = find(strcmp(k, a));
ib = find(strcmp(k, b));
if isempty(ia) || isempty(ib)
    return;
end
keyOf = @(i) strjoin(cellfun(@(c) toStr(tcol(T, c, {}), i), by, 'UniformOutput', false), '|');
ka = arrayfun(keyOf, ia, 'UniformOutput', false);
kb = arrayfun(keyOf, ib, 'UniformOutput', false);
[~, xa, xb] = intersect(ka, kb, 'stable');
d = v(ib(xb)) - v(ia(xa));
d = d(isfinite(d));
n = numel(d);
if n < 2 || std(d) == 0
    return;
end
t = mean(d) / (std(d) / sqrt(n));
df = n - 1;
p = betainc(df / (df + t ^ 2), df / 2, 0.5);
end

function s = toStr(c, i)
if isempty(c)
    s = '';
elseif iscell(c)
    s = char(string(c{i}));
else
    s = sprintf('%g', c(i));
end
end

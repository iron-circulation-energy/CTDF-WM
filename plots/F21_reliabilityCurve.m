function F21_reliabilityCurve(e2, S, outBase, target)
%F21_RELIABILITYCURVE Figure 2c: event supply-interruption probability versus circulating mass (E2).
%   Method means and 95% interval bands (proposed method ochre, fixed policy gray), with dark-blue dashed geometric-tail estimates;
%   background: c < M_crit is the insufficient-buffer region (light ochre), c ≥ M_crit^ε is the risk-calibrated region (light cyan); the light-gray vertical band is the proposed method's bootstrap 95% transition-location interval;
%   dotted lines mark mean-turnover reference M_LL, critical circulating mass M_crit, and risk-calibrated mass M_crit^ε.
%   Highlight: a double arrow at c ≈ M_crit marks the ratio of the methods' interruption probabilities (k-fold lower).
if nargin < 4
    target = [];
end
Sm = e2.summary;
th = e2.capacity;
Mc = th.M_crit;
floorP = 1e-4;
smM = tcol(Sm, 'method', {});
smC = tcol(Sm, 'c');
mu = tcol(Sm, 'eventF_mean');
lo = tcol(Sm, 'eventF_lo', mu);
hi = tcol(Sm, 'eventF_hi', mu);
meths = unique(smM, 'stable');
order = [S.methodOrder, setdiff(meths(:)', S.methodOrder)];
meths = order(ismember(order, meths));
main = 'M1';
if ~any(strcmp(meths, main))
    main = meths{1};
end
% Mass-dependent component q = (P − P_inf)/(1 − P_inf), directly comparable with the geometric tail (see eventFloor for P_inf)
Pinf = eventFloor(e2, main);
toQ = @(v) (v - Pinf) / (1 - Pinf);
mu = toQ(mu);
lo = toQ(lo);
hi = toQ(hi);
xl = [min(smC), max(smC)] / Mc;
xl = xl + [-0.03, 0.03] * max(diff(xl), eps);
yl = [floorP, 3];

[fig, P, isPanel] = panelHost(S, 5.2, 3.8, target);
ax = axes(fig, 'Position', P([0.15, 0.18, 0.82, 0.60]));
hold(ax, 'on');
set(ax, 'YScale', 'log');
% Background regions
patch(ax, [xl(1), 1, 1, xl(1)], yl([1, 1, 2, 2]), 0.07 * S.hero + 0.93, 'EdgeColor', 'none');
if isfinite(th.M_eps)
    xe = th.M_eps / Mc;
    patch(ax, [xe, xl(2), xl(2), xe], yl([1, 1, 2, 2]), 0.08 * S.teal + 0.92, 'EdgeColor', 'none');
end
% Bootstrap interval for transition location
kn = [];
if isfield(e2, 'knee') && ~isempty(e2.knee)
    kn = e2.knee(strcmp({e2.knee.method}, main));
end
if ~isempty(kn) && all(isfinite(kn(1).twoSegCI)) && diff(kn(1).twoSegCI) / Mc < 0.4 * diff(xl)
    xb = kn(1).twoSegCI / Mc;
    patch(ax, [xb(1), xb(2), xb(2), xb(1)], yl([1, 1, 2, 2]), [0.84, 0.84, 0.84], 'EdgeColor', 'none', 'FaceAlpha', 0.55);
end
% Method curves
curves = struct('m', {}, 'x', {}, 'y', {});
for k = numel(meths):-1:1
    r = strcmp(smM, meths{k});
    [x, o] = sort(smC(r) / Mc);
    y = max(mu(r), floorP);
    l = max(lo(r), floorP);
    h = max(hi(r), floorP);
    y = y(o);
    col = S.methodColor(meths{k});
    % The lower bounds of q's weather-year intervals are clipped below P_inf; omit the bands (intervals are in the supplementary table)
    lw = 1.1;
    ms = 3.2;
    if strcmp(meths{k}, main)
        lw = 1.8;
        ms = 4;
    end
    plot(ax, x, y, '-', 'Color', col, 'LineWidth', lw);
    plot(ax, x, y, 'o', 'MarkerSize', ms, 'MarkerFaceColor', col, 'MarkerEdgeColor', 'w', 'LineWidth', 0.5);
    curves(end + 1) = struct('m', meths{k}, 'x', x(:)', 'y', y(:)'); %#ok<AGROW>
end
if isfield(th, 'cFine') && isfield(th, 'PF')
    plot(ax, th.cFine / Mc, max(th.PF, floorP), '--', 'Color', S.slate, 'LineWidth', 1.0);
end
% Reference masses
refs = {th.M_LL / Mc, 'M_{LL}'; 1, 'M_{crit}'; th.M_eps / Mc, 'M_{crit}^{\epsilon}'};
lastX = -inf;
side = 'center';
for k = 1:size(refs, 1)
    xv = refs{k, 1};
    if isfinite(xv) && xv > xl(1) && xv < xl(2)
        plot(ax, [xv, xv], yl, ':', 'Color', [0.45, 0.45, 0.45], 'LineWidth', 0.8);
        side = 'center';
        if xv - lastX < 0.08 * diff(xl)
            side = 'left';                       % Too close to the previous reference line: shift the label right
        end
        text(ax, xv, yl(2), refs{k, 2}, 'HorizontalAlignment', side, 'VerticalAlignment', 'bottom', ...
            'FontSize', S.fs - 0.5, 'Color', S.ink);
        if strcmp(side, 'left')
            set(findobj(ax, 'Type', 'text', 'String', refs{k - 1, 2}), 'HorizontalAlignment', 'right');
        end
        lastX = xv;
    end
end
% Highlight: ratio of the two methods' interruption probabilities at c ≈ M_crit
iM = find(strcmp({curves.m}, main), 1);
iR = find(strcmp({curves.m}, 'M0'), 1);
if ~isempty(iM) && ~isempty(iR)
    xm = curves(iM).x;
    [~, j] = min(abs(xm - 1));
    yR = interp1(curves(iR).x, curves(iR).y, xm(j), 'linear', NaN);
    yM = curves(iM).y(j);
    if false && isfinite(yR) && yR > 1.5 * yM                        % Both methods agree here; omit the ratio label
        xa = xm(j);
        plot(ax, [xa, xa], [yM * 1.25, yR / 1.25], '-', 'Color', S.ink, 'LineWidth', 0.8);
        plot(ax, xa, yM * 1.25, 'v', 'MarkerSize', 3.5, 'MarkerFaceColor', S.ink, 'MarkerEdgeColor', 'none');
        plot(ax, xa, yR / 1.25, '^', 'MarkerSize', 3.5, 'MarkerFaceColor', S.ink, 'MarkerEdgeColor', 'none');
        badge(ax, xa + 0.035 * diff(xl), sqrt(yM * yR), sprintf(lab(S, '低 %.0f 倍', '%.0f× lower'), yR / yM), S, S.hero, ...
            'HorizontalAlignment', 'left');
    end
end
xlim(ax, xl);
ylim(ax, yl);
xlabel(ax, lab(S, '循环铁质量 c/M_{crit}', 'Circulating mass, c/M_{crit}'));
ylabel(ax, lab(S, '质量相关的事件断供概率 q', 'Mass-attributable starvation, q'));
text(ax, 0.98, 0.93, sprintf('q = (P - P_\\infty)/(1 - P_\\infty),  P_\\infty = %.2f', Pinf), 'Units', 'normalized', ...
    'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', 'FontSize', S.fs - 1.2, 'Color', S.ink);
styleAxes(ax, S, true, false);
set(ax, 'YTick', 10 .^ (-4:0), 'YTickLabel', {'10^{-4}', '10^{-3}', '10^{-2}', '10^{-1}', '1'}, 'YMinorTick', 'off');
text(ax, 0.02, 0.04, lab(S, '缓冲不足', 'Under-buffered'), 'Units', 'normalized', 'FontSize', S.fs - 1, ...
    'Color', 0.7 * S.hero, 'VerticalAlignment', 'bottom');
text(ax, 0.98, 0.04, lab(S, '风险校准', 'Risk-calibrated'), 'Units', 'normalized', 'FontSize', S.fs - 1, ...
    'Color', 0.7 * S.teal, 'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'right');
items = struct('kind', {}, 'color', {}, 'label', {}, 'alpha', {}, 'lw', {});
for k = 1:numel(meths)
    items(end + 1) = struct('kind', 'line', 'color', S.methodColor(meths{k}), 'label', S.methodLabel(meths{k}), ...
        'alpha', 0.2, 'lw', 1.6); %#ok<AGROW>
end
items(end + 1) = struct('kind', 'dash', 'color', S.slate, 'label', lab(S, '几何尾计算值', 'Geometric tail'), 'alpha', 1, 'lw', 1.0);
items(end + 1) = struct('kind', 'patch', 'color', [0.84, 0.84, 0.84], 'label', lab(S, '转折 95% 区间', 'Transition, 95% CI'), ...
    'alpha', 0.8, 'lw', 1);
drawLegendBox(fig, P([0.15, 0.87, 0.84, 0.12]), items, S, 2, S.fs - 1.2);
finishFigure(fig, S, outBase, isPanel, '');
end

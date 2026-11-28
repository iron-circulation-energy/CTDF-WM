function F12_sensSurface(e6, S, outBase, target, acct)
%F12_SENSSURFACE Figure 5b: retained asset value over actual round-trip-efficiency multiplier × freight-rate multiplier (triangular-mesh diverging heatmap + contours + break-even boundary; E6).
%   The efficiency multiplier is each plant–station pair's actual round-trip efficiency relative to baseline; discharge and charging each receive its square root (see applyVariant).
%   Bilinearly interpolate the E6 grid (heatN × heatN) into 13 × 13 cells, split each diagonally into two triangles, and color by RV at each triangle's centroid
%   (zero at the central color, dark teal for positive values, ochre for negative); fine dotted lines are labeled contours, and a thick dark-red line marks the RV = 0 break-even boundary;
%   a star marks baseline parameters; a badge gives the area fraction with RV > 0. Retain the old function name (3D surface) to keep calls unchanged.
if nargin < 4
    target = [];
end
gR = e6.heat.roundtrip(:)';
gT = e6.heat.transport(:)';
RV = e6.heat.RV / 1e8;
comp = false;
if nargin >= 5 && ~isempty(acct) && isfield(acct, 'summary') && isfield(acct.summary, 'RV_all2030RailPolicy')
    % Comprehensive accounting: add components to baseline RV; the marginal railway-cost component scales with the freight-rate multiplier, while other components remain at baseline values
    It = acct.items;
    iRail = strcmp(It.category, '运输口径');
    dRail = sum(It.dRV(iRail)) / 1e8;
    dOther = (acct.summary.RV_all2030RailPolicy - acct.summary.RV_base) / 1e8 - dRail;
    [TTg, ~] = meshgrid(e6.heat.transport(:)', e6.heat.roundtrip(:)');
    RV = RV + dOther + TTg * dRail;
    comp = true;
end
if numel(gR) < 2 || numel(gT) < 2
    return;
end
[TT, RR] = meshgrid(gT, gR);
f = @(t, r) interp2(TT, RR, RV, t, r, 'linear');
nc = 13;
te = linspace(gT(1), gT(end), nc + 1);
re = linspace(gR(1), gR(end), nc + 1);
amax = max(abs(RV(:)));
if ~(amax > 0)
    amax = 1;
end
cm = flipud(S.div);
[fig, P, isPanel] = panelHost(S, 5.6, 4.6, target);
ax = axes(fig, 'Position', P([0.14, 0.30, 0.80, 0.62]));
hold(ax, 'on');
vals = [];
for i = 1:nc
    for j = 1:nc
        x0 = te(i); x1 = te(i + 1); y0 = re(j); y1 = re(j + 1);
        tri = {[x0, y0; x1, y0; x0, y1], [x1, y0; x1, y1; x0, y1]};
        for t = 1:2
            c = mean(tri{t}, 1);
            v = f(c(1), c(2));
            vals(end + 1) = v; %#ok<AGROW>
            patch(ax, tri{t}(:, 1), tri{t}(:, 2), mapColors(cm, 0.5 + 0.5 * v / amax), 'EdgeColor', 'w', 'LineWidth', 0.5);
        end
    end
end
[Tf, Rf] = meshgrid(linspace(gT(1), gT(end), 200), linspace(gR(1), gR(end), 200));
Vf = f(Tf, Rf);
lev = setdiff(round(linspace(-amax, amax, 7), 1, 'significant'), 0);
if numel(lev) >= 1
    [Cm, hc] = contour(ax, Tf, Rf, Vf, lev, ':', 'LineColor', [0.35, 0.35, 0.35], 'LineWidth', 0.5);
    clabel(Cm, hc, 'FontSize', S.fs - 2, 'Color', [0.35, 0.35, 0.35]);
end
if min(Vf(:)) < 0 && max(Vf(:)) > 0
    contour(ax, Tf, Rf, Vf, [0, 0], '-', 'LineColor', [0.48, 0.12, 0.12], 'LineWidth', 1.8);
    text(ax, 0.97, 0.06, 'RV = 0', 'Units', 'normalized', 'HorizontalAlignment', 'right', 'FontSize', S.fs - 0.5, ...
        'FontWeight', 'bold', 'Color', [0.48, 0.12, 0.12]);
end
if gT(1) <= 1 && gT(end) >= 1 && gR(1) <= 1 && gR(end) >= 1
    plot(ax, 1, 1, 'p', 'MarkerSize', 12, 'MarkerFaceColor', S.ink, 'MarkerEdgeColor', 'w');
    text(ax, 1.02, 1.006, lab(S, '基准', 'Base'), 'FontSize', S.fs - 0.5, 'Color', S.ink);
end
xlim(ax, gT([1, end]));
ylim(ax, gR([1, end]));
styleAxes(ax, S);
xlabel(ax, lab(S, '运价倍数', 'Freight rate (\times base)'));
ylabel(ax, lab(S, '实际往返效率倍数', 'Round-trip efficiency (\times base)'));
badge(ax, 0.83, 0.92, sprintf(lab(S, 'RV > 0 占 %.0f%%', 'RV > 0 in %.0f%%'), 100 * mean(vals > 0)), S, S.hero, 'Units', 'normalized');
tv = round(linspace(-amax, amax, 5), 1, 'significant');
cbl = 'Retained value RV (10^8 CNY)';
if comp
    cbl = 'Retained value RV, comprehensive account (10^8 CNY)';
end
drawColorbar(fig, P([0.14, 0.06, 0.60, 0.025]), mapColors(cm, linspace(0, 1, 256)), [-amax, amax], tv, [], cbl, S, 'h');
finishFigure(fig, S, outBase, isPanel, '');
end

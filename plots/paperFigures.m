function files = paperFigures(res, p, outDir, nat)
%PAPERFIGURES Main Figures 2–6: combine single-figure functions into a–d panels, 180 mm wide, with bold lowercase panel letters (8 pt).
%   Figure 2: a F25 design map, b F05, c F21, d F22; Figure 3: a F09, b F13, c F23, d F08; Figure 4: a F10, b F11, c F19;
%   Figure 5: a F17, b F12, c F24, d F26; Figure 6: a N03, b N04, c N06, d N09. Legacy panel-style descriptions follow.
%   files = paperFigures(res, p, outDir, nat)
%   res   Output of runExperiments (fields capacity, e1–e6, etc.); p is parameters; outDir is the output directory;
%   nat   Optional, struct('R', national assessment results, 'N', national inputs); if omitted, Figure 6 panels are labeled pending generation.
%   Draw panels independently: if a panel's data are missing or plotting fails, show a message in that panel and output the others normally.
%   Panels and single-figure functions (template mapping):
%     Figure 2  b F05 two-sample ridgelines (monthly ridges: filled vs outlined); c F21 reliability curves + region shading + multiplier labels;
%           d F22 event plane (buffer × duration) + interruption probability on a right-hand logarithmic axis
%     Figure 3  a F09 low-wind/solar event strips (remaining-buffer background + white-backed inventory curves + red outlines + safety-day bars);
%           b F13 hexbin density + median/quantile lines + marginal distributions; c F23 horizontal rainclouds (half violin + rounded box + episode points)
%     Figure 4  a F10 grouped boxplots + jittered points + significance letters; b F11 volcano plot (gain × −log10 P) + vertical bands of mean component gains
%     Figure 5  a F17 ternary heatmap + glow bubbles (area ∝ retained value) + gradient flow arcs + component rings; b F12 triangular diverging heatmap + break-even boundary
%     Figure 6  a N03 pathway map + UHV flow lines (FeT routes colored) + inset + scale bar and north arrow;
%           b N04 provincial LCOS × autonomy-day scatter + pathway-family density contours + marginal densities; c N06 scenario × province heatmap + top lines + right-side bars
if nargin < 4
    nat = [];
end
if ~exist(outDir, 'dir')
    mkdir(outDir);
end
S = plotStyle(p);
S.fs = 7;
S.note = '';
W = 180 / 25.4;
files = {};
g = @(name) getRes(res, name);

dp = designPoint();

fig = styledFigure(S, W, 6.0);
panel(fig, S, 'a', [0.00, 0.52, 0.47, 0.48], @(t) F25_designMap(dp.T, p, S, '', dp.bMin, dp.bSel, t));
panel(fig, S, 'b', [0.00, 0.00, 0.47, 0.50], @(t) F05_criticalRidges(g('e2'), S, '', t));
panel(fig, S, 'c', [0.52, 0.52, 0.48, 0.48], @(t) F21_reliabilityCurve(g('e2'), S, '', t));
panel(fig, S, 'd', [0.52, 0.00, 0.48, 0.50], @(t) F22_eventTail(g('capacity'), S, '', t));
files{end + 1} = saveOut(fig, fullfile(outDir, 'Fig2'));

fig = styledFigure(S, W, 5.8);
panel(fig, S, 'a', [0.00, 0.34, 0.54, 0.66], @(t) F09_droughtWaterfall(g('e3'), p, S, '', t));
panel(fig, S, 'b', [0.57, 0.52, 0.43, 0.48], @(t) F13_policyHexbin(g('e3'), S, '', t));
panel(fig, S, 'c', [0.57, 0.00, 0.43, 0.50], @(t) F23_stressBox(g('e3'), S, '', t));
panel(fig, S, 'd', [0.00, 0.00, 0.54, 0.32], @(t) F08_dailyCostBox(g('e3'), S, '', t));
files{end + 1} = saveOut(fig, fullfile(outDir, 'Fig3'));

fig = styledFigure(S, W, 3.4);
panel(fig, S, 'a', [0.00, 0.00, 0.36, 1.00], @(t) F10_horizonBubbles(g('e4'), S, '', t));
panel(fig, S, 'b', [0.37, 0.00, 0.38, 1.00], @(t) F11_elementGain(g('e5'), S, '', t));
panel(fig, S, 'c', [0.77, 0.00, 0.23, 1.00], @(t) F19_scaling(g('e7'), S, '', t));
files{end + 1} = saveOut(fig, fullfile(outDir, 'Fig4'));

fig = styledFigure(S, W, 6.2);
% Figure 5: a annualized cost-difference decomposition from baseline to comprehensive accounting; b retained value across freight rate × round-trip efficiency (comprehensive accounting); c retained value versus circulating mass
panel(fig, S, 'a', [0.00, 0.00, 0.52, 1.00], @(t) F26_accountWaterfall(g('e1'), S, '', t));
panel(fig, S, 'b', [0.55, 0.50, 0.45, 0.50], @(t) F12_sensSurface(g('e6'), S, '', t, acctOf(res)));
panel(fig, S, 'c', [0.55, 0.00, 0.45, 0.47], @(t) F24_reliabilityValue(g('e1'), S, '', t));
files{end + 1} = saveOut(fig, fullfile(outDir, 'Fig5'));

fig = styledFigure(S, W, 9.4);
if isempty(nat)
    nat = struct('R', [], 'N', []);
end
panel(fig, S, 'a', [0.00, 0.56, 0.62, 0.44], @(t) N03_routeMap(nat.R, nat.N, S, '', t));
panel(fig, S, 'b', [0.64, 0.58, 0.36, 0.42], @(t) N04_lcosCurves(nat.R, S, '', t));
panel(fig, S, 'c', [0.00, 0.00, 0.58, 0.54], @(t) N06_scenarioWinners(nat.R, S, '', t));
panel(fig, S, 'd', [0.60, 0.00, 0.40, 0.54], @(t) N09_portfolioMix(nat.R, S, '', t));
files{end + 1} = saveOut(fig, fullfile(outDir, 'Fig6'));
end

function dp = designPoint()
% Design-scan results (config/design_point.mat, written by designSelect): table and row indices of the pure cost minimum and selected design point
dp = struct('T', [], 'bMin', [], 'bSel', []);
f = fullfile(fileparts(which('params_paper')), 'design_point.mat');
if ~isfile(f)
    return;
end
L = load(f);
if ~isfield(L, 'T')
    return;
end
T = L.T;
dp.T = T;
d = L.design;
dp.bSel = find(T.mult == d.pMult & abs(T.cKt * 1e3 - d.cNominal) < 1, 1);
if isfield(d, 'minCostMult')
    dp.bMin = find(T.mult == d.minCostMult & abs(T.cKt * 1e3 - d.minCostC) < 1, 1);
else
    [~, dp.bMin] = min(T.totalAnnual);
end
end

function A = acctOf(res)
A = [];
if isfield(res, 'e1') && isfield(res.e1, 'acct')
    A = res.e1.acct;
end
end

function v = getRes(res, name)
if ~isfield(res, name) || isempty(res.(name))
    error('paperFigures:missing', 'Result %s is not available yet.', name);
end
v = res.(name);
end

function panel(fig, S, letter, pos, fn)
% Draw and letter a panel within pos; display a message on error
try
    fn(struct('fig', fig, 'pos', pos));
catch err
    where = '';
    if ~isempty(err.stack)
        where = sprintf(' (%s, line %d)', err.stack(1).name, err.stack(1).line);
    end
    warning('paperFigures:panel', 'Panel %s: %s%s', letter, err.message, where);
    ax = axes(fig, 'Position', pos, 'Visible', 'off');
    text(ax, 0.5, 0.5, lab(S, '面板待生成', 'Panel pending'), 'HorizontalAlignment', 'center', ...
        'Color', S.tick, 'FontName', S.font, 'FontSize', S.fs);
end
% Panel letters: draw on invisible axes spanning the full figure (consistent across versions)
ov = axes(fig, 'Position', [0, 0, 1, 1], 'Visible', 'off', 'HitTest', 'off');
xlim(ov, [0, 1]);
ylim(ov, [0, 1]);
text(ov, pos(1) + 0.004, pos(2) + pos(4) - 0.004, letter, 'FontWeight', 'bold', 'FontSize', 8, 'FontName', S.font, ...
    'HorizontalAlignment', 'left', 'VerticalAlignment', 'top', 'Color', S.ink);
end

function f = saveOut(fig, base)
saveFigure(fig, base);
f = [base, '.pdf'];
end

function D = designScan(pMults, cMasses, merge)
%DESIGNSCAN Select a design point before retraining (predefined rules using only fixed candidate policies and validation years, without training).
%   D = designScan()                 Reduction-power multipliers 0.75, 1, 1.25, 1.5 (relative to baseline station powers) × circulating mass 1.0—3.0 Mt
%   D = designScan(pMults, cMasses)  Custom grid
%   D = designScan(pMults, cMasses, merge)  Merge earlier scan results and select over all combinations (merge is a timestamp or designScan.csv path,
%                                    optionally a cell array; current results take precedence for duplicate combinations). Used to extend the grid when the design point lies on its boundary.
%   Rule: evaluate all fixed candidate policies for each combination on validation years (normal conditions), taking the operating cost of the policy with the lowest validation cost;
%         annualized total cost = operating cost (annualized) + charging-side capital annuity and O&M (electrolyzers, reduction plants, storage bins) + circulating-iron financing cost (c·iron powder unit price·r),
%         then select the combination with the lowest annualized total cost and save it to config/design_point.mat (read by params_paper).
%   Rerun after changing parameters (e.g., κ); a boundary design point triggers a warning to expand the grid and rerun. About 0.5—1.5 h.
%   Output Figure F25 (Supplementary Figure 20): annualized total cost and load shedding over charging power × circulating mass, with the design point outlined in red.
setupPaths();
if nargin < 1 || isempty(pMults)
    pMults = [0.75, 1, 1.25, 1.5];
end
if nargin < 2 || isempty(cMasses)
    cMasses = [1.0, 1.5, 2.0, 2.5, 3.0] * 1e6;
end
p = params_paper();
% Restore baseline reduction power (undo scaling if params_paper already applied the old design point)
p.station.pRedMax = p.station.pRedMax / p.design.pMult;
p.design.pMult = 1;
p = deriveParams(p);
C = buildCase(p);
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
outDir = fullfile(p.exp.resultsRoot, 'designScan', stamp);
if ~exist(outDir, 'dir'), mkdir(outDir); end
fprintf('Design scan: reduction-power multipliers %s × circulating mass %s Mt, kappa = %.2f, validation years %s.\n', mat2str(pMults), ...
    mat2str(cMasses / 1e6), p.station.kappa(1), mat2str(p.weather.val));
dg = runDiagSizing(C, p.weather.val, p.exp.seeds(1), pMults, fullfile(outDir, 'episodes'), cMasses);
T = dg.table;
r = p.retire.discount;
crf = r / (1 - (1 + r) ^ (-p.station.life));
yr = 365 / p.exp.evalDays;
kW = 1e3;
n = height(T);
T.opAnnual = T.bestCost * yr;
T.chargeCapexAnnual = zeros(n, 1);
T.ironCapitalAnnual = T.cKt * 1e3 * p.iron.price * r;
for k = 1:n
    pv = p;
    pv.station.pRedMax = T.mult(k) * p.station.pRedMax;
    pv = deriveParams(pv);
    eRed = pv.iron.hFe * pv.station.kappa(:) ./ pv.station.etaEl(:) + pv.station.epsAux(:);
    elShare = (pv.station.kappa(:) ./ pv.station.etaEl(:)) * pv.iron.hFe ./ eRed;
    capEl = pv.station.capexElPerKw * sum(pv.station.pRedMax(:) .* elShare) * kW;
    capRed = pv.station.capexRedPerKwFe * sum(pv.station.rhoMax(:) * pv.iron.hFe / 24) * kW;
    capInv = [pv.plant.capFe(:); pv.plant.capOx(:); pv.station.capFe(:); pv.station.capOx(:); pv.hub.capFe(:); pv.hub.capOx(:)];
    capSilo = pv.retire.siloCapexPerT * sum(capInv);
    T.chargeCapexAnnual(k) = (capEl + capRed + capSilo) * (crf + pv.retire.opexFrac);
end
T.totalAnnual = T.opAnnual + T.chargeCapexAnnual + T.ironCapitalAnnual;
if nargin >= 3 && ~isempty(merge)
    if ~iscell(merge), merge = {merge}; end
    for q = 1:numel(merge)
        fq = merge{q};
        if ~endsWith(fq, '.csv')
            fq = fullfile(p.exp.resultsRoot, 'designScan', fq, 'designScan.csv');
        end
        T0 = readtable(fq);
        T0 = T0(:, T.Properties.VariableNames);
        keep = ~ismember([T0.mult, T0.cKt], [T.mult, T.cKt], 'rows');
        T = [T; T0(keep, :)]; %#ok<AGROW>
        fprintf('Merged %s: %d combinations.\n', fq, nnz(keep));
    end
    T = sortrows(T, {'mult', 'cKt'});
    pMults = unique(T.mult)';
    cMasses = unique(T.cKt)' * 1e3;
end
[~, b] = min(T.totalAnnual);
design = struct('pMult', T.mult(b), 'cNominal', T.cKt(b) * 1e3, 'kappa', p.station.kappa(1), ...
    'rule', 'validation years, fixed candidates, min operating + annualised charging capex + iron capital', ...
    'stamp', stamp, 'totalAnnual', T.totalAnnual(b));
writetable(T, fullfile(outDir, 'designScan.csv'), 'Encoding', 'UTF-8');
f = fullfile(fileparts(mfilename('fullpath')), 'config', 'design_point.mat');
save(f, 'design', 'T');
disp(T(:, {'mult', 'cKt', 'pRedMW', 'bestShedMWh', 'bestCurRate', 'opAnnual', 'chargeCapexAnnual', 'ironCapitalAnnual', 'totalAnnual'}));
fprintf('Selected design: reduction power ×%g (%.0f MW), circulating mass %.2f Mt; annualized total cost %.4g CNY. Written to %s.\n', design.pMult, ...
    T.pRedMW(b), design.cNominal / 1e6, design.totalAnnual, f);
if T.mult(b) == min(pMults) || T.mult(b) == max(pMults) || T.cKt(b) * 1e3 == min(cMasses) || T.cKt(b) * 1e3 == max(cMasses)
    warning('designScan:edge', 'The selected design lies on the scan-grid boundary; extend the grid in that direction and rerun designScan.');
end
D = struct('design', design, 'table', T, 'dir', outDir);
try
    S = plotStyle(p);
    setappdata(groot, 'CTDF_keepFigures', true);       % Keep the design figure visible after saving
    F25_designMap(T, p, S, fullfile(outDir, 'F25_designMap'));
    setappdata(groot, 'CTDF_keepFigures', false);
catch err
    setappdata(groot, 'CTDF_keepFigures', false);
    warning('designScan:fig', 'Could not draw the design figure: %s', err.message);
end
end

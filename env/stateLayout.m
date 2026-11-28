function L = stateLayout(topo, idx)
%STATELAYOUT Layout of the raw state vector s = [x; ξ; aux; z].
%   x   (n dimensions) Material state, ordered by buildStateIndex, in t (iron equivalent);
%   ξ   (22+nE+nR dimensions) Exogenous state: current daily wind/solar and load energy (normalized), one-hot weather regime, AR residuals, day-of-year sine/cosine,
%        carbon price, hydrogen price, daily derived quantities (must0, may0, absorb0, peakMust0, peakMay0), and
%        required energy sums E3, EH and absorbable energy sums A3, AH over the first 3 and H days (MWh), plus observed current-day route/reduction availability;
%        excludes future outage schedules. The normal weather kernel does not automatically account for unknown outage processes in stress tests.
%   aux (nInv + nE + nP dimensions) Carrier quality indices (each inventory component and route) and previous day's final-hour output;
%   z   Previous day's physical cost drivers (MWh, t), explicitly price-weighted by physicalQuantityCost.
%   info.z still retains seven monetary cost categories, of length L.nCost; z in the model state does not store price-weighted results.

L.n = idx.n;
L.xiNames = {'EW', 'ES', 'EL', 'reg1', 'reg2', 'reg3', 'eW', 'eS', 'eL', 'sinDoy', 'cosDoy', ...
    'carbon', 'h2', 'must0', 'may0', 'absorb0', 'peakMust0', 'peakMay0', 'E3', 'EH', 'A3', 'AH'};
baseXi = numel(L.xiNames);
L.xiNames = [L.xiNames, arrayfun(@(k)sprintf('lineAvail%d',k),1:topo.nE,'UniformOutput',false), ...
    arrayfun(@(k)sprintf('reductionAvail%d',k),1:topo.nR,'UniformOutput',false)];
L.nXi = numel(L.xiNames);
L.nAux = idx.nInv + topo.nE + topo.nP;
L.costNames = {'op', 'logistics', 'holding', 'makeup', 'curtail', 'shed', 'overflow'};
L.nCost = numel(L.costNames);
L.z.plantMWh = 1:topo.nP;
L.z.backupMWh = topo.nP + 1;
L.z.ammoniaMWh = topo.nP + 2;
L.z.shipmentTonnes = topo.nP + 2 + (1:topo.nE);
k = topo.nP + topo.nE + 2;
L.z.holdingTonnes = k + 1;
L.z.makeupTonnes = k + 2;
L.z.curtailMWh = k + 3;
L.z.shortageMWh = k + 4;
L.z.overflowTonnes = k + 5;
L.zNames = [arrayfun(@(i) sprintf('plantMWh%d', i), 1:topo.nP, 'UniformOutput', false), ...
    {'backupMWh', 'ammoniaMWh'}, ...
    arrayfun(@(i) sprintf('shipmentTonnes%d', i), 1:topo.nE, 'UniformOutput', false), ...
    {'holdingTonnes', 'makeupTonnes', 'curtailMWh', 'shortageMWh', 'overflowTonnes'}];
L.nZ = numel(L.zNames);
L.D = L.n + L.nXi + L.nAux + L.nZ;
L.iX = (1:L.n)';
L.iXi = L.n + (1:L.nXi)';
L.iAux = L.n + L.nXi + (1:L.nAux)';
L.iZ = L.n + L.nXi + L.nAux + (1:L.nZ)';
L.iOther = (L.n + 1:L.D)';
L.xi = struct();
for m = 1:L.nXi
    L.xi.(L.xiNames{m}) = L.iXi(m);
end
L.xi.Fcap = L.iXi(baseXi + (1:topo.nE));
L.xi.rhoAvail = L.iXi(baseXi + topo.nE + (1:topo.nR));
L.aux.gInv = L.iAux(1:idx.nInv);
L.aux.gLine = L.iAux(idx.nInv + (1:topo.nE));
L.aux.pLast = L.iAux(idx.nInv + topo.nE + (1:topo.nP));
end

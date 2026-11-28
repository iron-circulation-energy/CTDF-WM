function idx = buildStateIndex(topo)
%BUILDSTATEINDEX Component indices of material state vector x.
%   x order: I^Fe_i, I^Ox_i (plants), S^Fe_j, S^Ox_j (reduction stations), H^Fe_h, H^Ox_h (hubs),
%   in-transit pipeline slots q_{e,1..τ_e} for each route (q_{e,1} arrives first the next day), virtual reserve V.
%   All in tonnes of iron equivalent.

nP = topo.nP; nR = topo.nR; nH = topo.nH; nE = topo.nE;
idx.IFe = (1:nP)';
idx.IOx = nP + (1:nP)';
idx.SFe = 2 * nP + (1:nR)';
idx.SOx = 2 * nP + nR + (1:nR)';
idx.HFe = 2 * nP + 2 * nR + (1:nH)';
idx.HOx = 2 * nP + 2 * nR + nH + (1:nH)';
off = 2 * nP + 2 * nR + 2 * nH;
idx.nInv = off;                       % Number of inventory components (excluding pipelines and reserves)
idx.q = cell(nE, 1);
for e = 1:nE
    idx.q{e} = off + (1:topo.tau(e))';
    off = off + topo.tau(e);
end
idx.V = off + 1;
idx.n = off + 1;

% Node—material mapping to inventory components: nodeInv(g, 1) is iron inventory; nodeInv(g, 2) is rust inventory.
nodeInv = zeros(topo.nNodes, 2);
nodeInv(topo.R, 1) = idx.SFe;
nodeInv(topo.R, 2) = idx.SOx;
nodeInv(topo.P, 1) = idx.IFe;
nodeInv(topo.P, 2) = idx.IOx;
nodeInv(topo.H, 1) = idx.HFe;
nodeInv(topo.H, 2) = idx.HOx;
idx.nodeInv = nodeInv;

idx.lineSrc = zeros(nE, 1);
idx.lineTgt = zeros(nE, 1);
idx.qFirst = zeros(nE, 1);
idx.qLast = zeros(nE, 1);
for e = 1:nE
    idx.lineSrc(e) = nodeInv(topo.from(e), topo.mat(e));
    idx.lineTgt(e) = nodeInv(topo.to(e), topo.mat(e));
    idx.qFirst(e) = idx.q{e}(1);
    idx.qLast(e) = idx.q{e}(end);
end

% Material type of each component: 1 = Fe, 2 = Ox, 0 = virtual reserve
idx.matOf = zeros(idx.n, 1);
idx.matOf([idx.IFe; idx.SFe; idx.HFe]) = 1;
idx.matOf([idx.IOx; idx.SOx; idx.HOx]) = 2;
for e = 1:nE
    idx.matOf(idx.q{e}) = topo.mat(e);
end
idx.ironMask = (idx.matOf == 1);       % Iron (including iron in transit), for state of charge
idx.pipeMask = false(idx.n, 1);
idx.pipeMask(idx.nInv + 1:idx.V - 1) = true;
idx.invList = (1:idx.nInv)';
end

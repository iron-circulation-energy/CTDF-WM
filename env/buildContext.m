function ctx = buildContext(p, topo, idx, Tl, stats)
%BUILDCONTEXT Collect static information shared by the environment, policies, MPC, and world model.
%   Includes state layout L, plant and reduction-station shares, nominal efficiencies, node inbound/outbound route lists, inventory capacities,
%   affine coefficients for iron and rust margins (Eq. (16)), state-of-charge masks, inner-dispatch templates, and regional mappings.
%   stats may be empty (before data collection); runExperiments later writes it to ctx.stats.

if nargin < 5
    stats = [];
end
ctx.p = p;
ctx.topo = topo;
ctx.idx = idx;
ctx.Tl = Tl;
ctx.H = Tl.H;
ctx.stats = stats;
ctx.L = stateLayout(topo, idx);
ctx.Cref = 1;                                    % Reward scaling, set from the dataset's mean daily cost
ctx.shareP = p.plant.pmax(:) / sum(p.plant.pmax);
ctx.shareR = p.station.pRedMax(:) / sum(p.station.pRedMax);
ctx.etaNom = p.plant.etaSt(:);
ctx.eRedNom = p.iron.hFe * p.station.kappa(:) ./ p.station.etaEl(:) + p.station.epsAux(:);

nN = topo.nNodes;
ctx.inFe = cell(nN, 1);
ctx.outFe = cell(nN, 1);
ctx.inOx = cell(nN, 1);
ctx.outOx = cell(nN, 1);
for g = 1:nN
    ctx.inFe{g} = find(topo.to == g & topo.mat == 1)';
    ctx.outFe{g} = find(topo.from == g & topo.mat == 1)';
    ctx.inOx{g} = find(topo.to == g & topo.mat == 2)';
    ctx.outOx{g} = find(topo.from == g & topo.mat == 2)';
end

ctx.capInv = [p.plant.capFe(:); p.plant.capOx(:); p.station.capFe(:); p.station.capOx(:); ...
    p.hub.capFe(:); p.hub.capOx(:)];
ctx.capacityMap = buildCapacityMap(idx);
ctx.safeFe = p.plant.safetyFe(:);
ctx.safeOx = p.station.safetyOx(:);
ctx.ironMask = (idx.matOf == 1);

% Freight rates (CNY/t iron equivalent): rust is charged by actual mass.
ctx.lineCostPerT = zeros(topo.nE, 1);
for e = 1:topo.nE
    if topo.mode(e) == 1
        unit = p.transport.railCost;
    else
        unit = p.transport.waterCost;
    end
    massFactor = 1;
    if topo.mat(e) == 2
        massFactor = p.iron.oxMassRatio;
    end
    ctx.lineCostPerT(e) = unit * topo.L(e) * massFactor;
end

% Affine margin coefficients: μ = G·s + g0 (s is the raw state vector)
L = ctx.L;
H = ctx.H;
GFe = zeros(topo.nP, L.D);
gFe0 = zeros(topo.nP, 1);
for i = 1:topo.nP
    g = topo.P(i);
    GFe(i, idx.IFe(i)) = 1;
    for e = ctx.inFe{g}
        cells = idx.q{e}(1:min(H, topo.tau(e)));
        GFe(i, cells) = 1;
    end
    GFe(i, L.xi.EH) = -ctx.shareP(i) / (ctx.etaNom(i) * p.iron.hFe);
    gFe0(i) = -ctx.safeFe(i);
end
GOx = zeros(topo.nR, L.D);
gOx0 = zeros(topo.nR, 1);
for j = 1:topo.nR
    g = topo.R(j);
    GOx(j, idx.SOx(j)) = 1;
    for e = ctx.inOx{g}
        cells = idx.q{e}(1:min(H, topo.tau(e)));
        GOx(j, cells) = 1;
    end
    GOx(j, L.xi.AH) = -ctx.shareR(j) / ctx.eRedNom(j);
    gOx0(j) = -ctx.safeOx(j);
end
ctx.margin.GFe = sparse(GFe);
ctx.margin.gFe0 = gFe0;
ctx.margin.GOx = sparse(GOx);
ctx.margin.gOx0 = gOx0;
ctx.margin.kind = 'dispatched_pipeline';
ctx.margin.H = H;

% Regional mappings and inner-dispatch templates
ctx.grid = buildPTDF(p, topo);
ctx.lpT = buildInnerLPTemplate(p, ctx.grid);
end

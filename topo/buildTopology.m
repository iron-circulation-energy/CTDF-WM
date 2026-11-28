function topo = buildTopology(p)
%BUILDTOPOLOGY Build topology from p.net and check validity and connectivity.
%   Fixed global node order: reduction stations R (1..nR), plants P (nR+1..nR+nP), then hubs H.
%   Route fields: from, to (global node indices), mat (1=Fe, 2=Ox), mode (1=rail, 2=water),
%   tau (integer days), L (km), Fcap (t/d).
%
%   Valid directions: forward iron routes R→H, H→P, R→P; reverse oxide routes P→H, H→R, P→R.

N = p.net.nodes;
Lc = p.net.lines;
types = N(:, 2);
order = [find(strcmp(types, 'R')); find(strcmp(types, 'P')); find(strcmp(types, 'H'))];
if numel(order) ~= size(N, 1)
    error('buildTopology:type', 'Node types must be R, P or H.');
end
N = N(order, :);
topo.nodeNames = N(:, 1);
topo.nodeType = N(:, 2);
topo.nodeRegion = N(:, 3);
topo.nR = sum(strcmp(topo.nodeType, 'R'));
topo.nP = sum(strcmp(topo.nodeType, 'P'));
topo.nH = sum(strcmp(topo.nodeType, 'H'));
topo.nNodes = size(N, 1);
topo.R = (1:topo.nR)';
topo.P = topo.nR + (1:topo.nP)';
topo.H = topo.nR + topo.nP + (1:topo.nH)';

% Plant, reduction-station, and hub parameter order must match the topology
if ~isequal(topo.nodeNames(topo.P), p.plant.names(:))
    error('buildTopology:plantOrder', 'p.plant.names does not match the plant-node order in the network.');
end
if ~isequal(topo.nodeNames(topo.R), p.station.names(:))
    error('buildTopology:stationOrder', 'p.station.names does not match the reduction-station-node order in the network.');
end
if ~isequal(topo.nodeNames(topo.H), p.hub.names(:))
    error('buildTopology:hubOrder', 'p.hub.names does not match the hub-node order in the network.');
end

nE = size(Lc, 1);
topo.nE = nE;
topo.from = zeros(nE, 1);
topo.to = zeros(nE, 1);
topo.mat = zeros(nE, 1);
topo.mode = zeros(nE, 1);
topo.tau = zeros(nE, 1);
topo.L = zeros(nE, 1);
topo.Fcap = zeros(nE, 1);
for e = 1:nE
    f = find(strcmp(topo.nodeNames, Lc{e, 1}));
    t = find(strcmp(topo.nodeNames, Lc{e, 2}));
    if isempty(f) || isempty(t)
        error('buildTopology:node', 'An endpoint of link %d does not exist.', e);
    end
    topo.from(e) = f;
    topo.to(e) = t;
    switch Lc{e, 3}
        case 'Fe'
            topo.mat(e) = 1;
        case 'Ox'
            topo.mat(e) = 2;
        otherwise
            error('buildTopology:mat', 'The material type for link %d must be Fe or Ox.', e);
    end
    switch Lc{e, 4}
        case 'rail'
            topo.mode(e) = 1;
        case 'water'
            topo.mode(e) = 2;
        otherwise
            error('buildTopology:mode', 'The transport mode for link %d must be rail or water.', e);
    end
    tau = Lc{e, 5};
    if tau < 1 || tau ~= round(tau)
        error('buildTopology:tau', 'The delay for link %d must be a positive integer number of days.', e);
    end
    topo.tau(e) = tau;
    topo.L(e) = Lc{e, 6};
    topo.Fcap(e) = Lc{e, 7};
end

% Check direction validity
ft = topo.nodeType(topo.from);
tt = topo.nodeType(topo.to);
for e = 1:nE
    pair = [ft{e}, tt{e}];
    if topo.mat(e) == 1
        ok = any(strcmp(pair, {'RH', 'HP', 'RP'}));
    else
        ok = any(strcmp(pair, {'PH', 'HR', 'PR'}));
    end
    if ~ok
        error('buildTopology:direction', 'Link %d (%s→%s) has a direction inconsistent with its material type.', ...
            e, topo.nodeNames{topo.from(e)}, topo.nodeNames{topo.to(e)});
    end
end

% Connectivity check: all nodes must belong to one connected component
G = graph(topo.from, topo.to, ones(nE, 1), topo.nNodes);
comp = conncomp(G);
if numel(unique(comp)) ~= 1
    error('buildTopology:connect', 'The network is disconnected, contrary to the joint multi-plant configuration.');
end

% Every plant needs at least one incoming iron route and one outgoing oxide route; every reduction station needs at least one incoming oxide route
for i = 1:topo.nP
    g = topo.P(i);
    if ~any(topo.to == g & topo.mat == 1) || ~any(topo.from == g & topo.mat == 2)
        error('buildTopology:plantLines', 'Plant %s lacks an incoming iron link or an outgoing rust link.', topo.nodeNames{g});
    end
end
for j = 1:topo.nR
    g = topo.R(j);
    if ~any(topo.to == g & topo.mat == 2) || ~any(topo.from == g & topo.mat == 1)
        error('buildTopology:stationLines', 'Reduction station %s lacks an incoming rust link or an outgoing iron link.', topo.nodeNames{g});
    end
end
end

function grid = buildPTDF(p, topo)
%BUILDPTDF Regional mapping and DC power-transfer distribution factors (enabled when p.grid.useDCPF is true; single region by default).
%   Regional lines [origin, destination, x, Fmax]; incidence matrix A (Lz×Z), B = Aᵀ·diag(1/x)·A,
%   PTDF(:, non-slack nodes) = diag(1/x)·A(:, non-slack nodes)·B(non-slack, non-slack)^(−1); the slack-node column is zero.
%   Map plants and stations to p.grid.zones using column 3 of p.net.nodes (region name).

g = struct();
if ~p.grid.useDCPF
    g.Z = 1;
    g.plantZone = ones(topo.nP, 1);
    g.stationZone = ones(topo.nR, 1);
    g.reShare = 1;
    g.loadShare = 1;
    g.bkShare = 1;
    g.PTDF = zeros(0, 1);
    g.Fmax = zeros(0, 1);
    grid = g;
    return;
end
zones = p.grid.zones;
Z = numel(zones);
g.Z = Z;
g.plantZone = zeros(topo.nP, 1);
for i = 1:topo.nP
    z = find(strcmp(zones, topo.nodeRegion{topo.P(i)}));
    if isempty(z)
        error('buildPTDF:zone', 'Plant %s belongs to zone %s, which is not in p.grid.zones.', topo.nodeNames{topo.P(i)}, topo.nodeRegion{topo.P(i)});
    end
    g.plantZone(i) = z;
end
g.stationZone = zeros(topo.nR, 1);
for j = 1:topo.nR
    z = find(strcmp(zones, topo.nodeRegion{topo.R(j)}));
    if isempty(z)
        error('buildPTDF:zone', 'Reduction station %s belongs to zone %s, which is not in p.grid.zones.', topo.nodeNames{topo.R(j)}, topo.nodeRegion{topo.R(j)});
    end
    g.stationZone(j) = z;
end
g.reShare = p.grid.reShare(:) / sum(p.grid.reShare);
g.loadShare = p.grid.loadShare(:) / sum(p.grid.loadShare);
g.bkShare = p.grid.backupShare(:) / sum(p.grid.backupShare);
if numel(g.reShare) ~= Z || numel(g.loadShare) ~= Z || numel(g.bkShare) ~= Z
    error('buildPTDF:share', 'The zone-share vector length must equal the number of zones.');
end
Lz = size(p.grid.lines, 1);
A = zeros(Lz, Z);
for l = 1:Lz
    A(l, p.grid.lines(l, 1)) = 1;
    A(l, p.grid.lines(l, 2)) = -1;
end
bf = diag(1 ./ p.grid.lines(:, 3));
Bbus = A' * bf * A;
ns = setdiff(1:Z, p.grid.slack);
PT = zeros(Lz, Z);
if ~isempty(ns) && Lz > 0
    PT(:, ns) = (bf * A(:, ns)) / Bbus(ns, ns);
end
g.PTDF = PT;
g.Fmax = p.grid.lines(:, 4);
grid = g;
end

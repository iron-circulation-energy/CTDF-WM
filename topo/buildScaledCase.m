function ps = buildScaledCase(p, nPl)
%BUILDSCALEDCASE E7 scaling case: increase the number of retrofitted plants to nPl.
%   Retain the original reduction stations, hubs, and station—hub routes; connect plants P1..P_nPl to hubs in sequence (rail, forward iron routes H→P,
%   return rust routes P→H, delays cycling through 1~3 d, lengths 300 + 50·mod(k−1, 10) km); cyclically copy plant parameters from the original case.
%   Scale wind/solar capacity, load, backup capacity, reduction power, station—hub transport capacity, and hub capacity by the total plant-capacity ratio,
%   preserving relative resource scales (PLACEHOLDER generation rules, for timing only).
%   Output ps: new parameter struct (deriveParams already called).

if isempty(p.hub.names)
    error('buildScaledCase:hub', 'The scaled case requires at least one hub in the original case.');
end
nP0 = numel(p.plant.pmax);
cyc = @(v) v(1 + mod((1:nPl)' - 1, nP0));
ps = p;
names = arrayfun(@(k) sprintf('P%d', k), (1:nPl)', 'UniformOutput', false);
fs = sum(cyc(p.plant.pmax)) / sum(p.plant.pmax);
% Nodes
nodes = p.net.nodes;
keep = ~strcmp(nodes(:, 2), 'P');
plantRegion = nodes(strcmp(nodes(:, 2), 'P'), 3);
newP = [names, repmat({'P'}, nPl, 1), plantRegion(1 + mod((1:nPl)' - 1, nP0))];
ps.net.nodes = [nodes(keep, :); newP];
% Routes: retain station—hub routes and add hub—plant routes.
lines = p.net.lines;
typeOf = containers.Map(nodes(:, 1), nodes(:, 2));
keepL = false(size(lines, 1), 1);
for e = 1:size(lines, 1)
    keepL(e) = ~strcmp(typeOf(lines{e, 1}), 'P') && ~strcmp(typeOf(lines{e, 2}), 'P');
end
base = lines(keepL, :);
for e = 1:size(base, 1)
    base{e, 7} = base{e, 7} * fs;
end
hubs = p.hub.names(:);
nH = numel(hubs);
add = cell(2 * nPl, 7);
for k = 1:nPl
    h = hubs{1 + mod(k - 1, nH)};
    tau = 1 + mod(k - 1, 3);
    Lk = 300 + 50 * mod(k - 1, 10);
    add(2 * k - 1, :) = {h, names{k}, 'Fe', 'rail', tau, Lk, 6.0e4};
    add(2 * k, :) = {names{k}, h, 'Ox', 'rail', tau, Lk, 6.0e4};
end
ps.net.lines = [base; add];
% Plant parameters
fld = {'pmax', 'pmin', 'ramp', 'etaSt', 'loss', 'betaMax', 'cop', 'remainLife', 'bookValueFrac'};
for m = 1:numel(fld)
    ps.plant.(fld{m}) = cyc(p.plant.(fld{m})(:));
end
ps.plant.names = names;
% Scale resources proportionally.
ps.re.capW = p.re.capW * fs;
ps.re.capS = p.re.capS * fs;
ps.load.mean = p.load.mean * fs;
ps.backup.pmax = p.backup.pmax * fs;
ps.station.pRedMax = p.station.pRedMax * fs;
ps.hub.capFe = p.hub.capFe * fs;
ps.hub.capOx = p.hub.capOx * fs;
ps.retire.selected = 1:nPl;
ps = deriveParams(ps);
end

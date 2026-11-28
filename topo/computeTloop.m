function Tl = computeTloop(topo, p)
%COMPUTETLOOP Implemented closed-loop transport delay and margin-forecast horizon H.
%   The current daily environment allows conversion and dispatch on the arrival day, with no additional process queues.
%   Thus the operational definition is T_loop,i = τ^Fe_i + τ^Ox_i; it excludes residence caused by queuing or waiting policies.
%   Nonzero process lags in p.loop are stored only in Tl.reference as assumed references; the environment executes route delays.
%   Network-wide T_loop is the throughput-weighted average using plant capacity shares (hMode='mean') or the maximum (hMode='max');
%   H = ceil(T_loop)。
%
%   output fields: perPlant (nP×1, d), tauFe, tauOx (nP×1, d), mean, max, H, share (nP×1).

nP = topo.nP;
INF = 1e9;
% Hub-arrival delay: shortest delay from any reduction station to hub h along iron routes
dHubFe = INF * ones(topo.nNodes, 1);
for e = 1:topo.nE
    if topo.mat(e) == 1 && strcmp(topo.nodeType{topo.from(e)}, 'R') && strcmp(topo.nodeType{topo.to(e)}, 'H')
        dHubFe(topo.to(e)) = min(dHubFe(topo.to(e)), topo.tau(e));
    end
end
% Return delay from hub to reduction station
dHubOx = INF * ones(topo.nNodes, 1);
for e = 1:topo.nE
    if topo.mat(e) == 2 && strcmp(topo.nodeType{topo.from(e)}, 'H') && strcmp(topo.nodeType{topo.to(e)}, 'R')
        dHubOx(topo.from(e)) = min(dHubOx(topo.from(e)), topo.tau(e));
    end
end

tauFe = INF * ones(nP, 1);
tauOx = INF * ones(nP, 1);
for i = 1:nP
    g = topo.P(i);
    for e = 1:topo.nE
        if topo.mat(e) == 1 && topo.to(e) == g
            src = topo.from(e);
            if strcmp(topo.nodeType{src}, 'R')
                tauFe(i) = min(tauFe(i), topo.tau(e));
            else
                tauFe(i) = min(tauFe(i), dHubFe(src) + topo.tau(e));
            end
        end
        if topo.mat(e) == 2 && topo.from(e) == g
            dst = topo.to(e);
            if strcmp(topo.nodeType{dst}, 'R')
                tauOx(i) = min(tauOx(i), topo.tau(e));
            else
                tauOx(i) = min(tauOx(i), topo.tau(e) + dHubOx(dst));
            end
        end
    end
end
if any(tauFe >= INF) || any(tauOx >= INF)
    error('computeTloop:path', 'At least one plant cannot form a closed loop with a reduction station.');
end

share = p.plant.pmax(:) / sum(p.plant.pmax);
process = [p.loop.dwellPlant, p.loop.dwellStation, p.loop.tRed];
validateattributes(process, {'numeric'}, {'numel',3,'finite','nonnegative','integer'});
Tl.tauFe = tauFe;
Tl.tauOx = tauOx;
Tl.perPlant = tauFe + tauOx;
Tl.mean = sum(share .* Tl.perPlant);
Tl.max = max(Tl.perPlant);
Tl.share = share;
Tl.processApplied = false;
Tl.processDays = [0, 0, 0];
Tl.reference.processDays = process;
Tl.reference.perPlant = Tl.perPlant + sum(process);
Tl.reference.mean = sum(share .* Tl.reference.perPlant);
Tl.reference.max = max(Tl.reference.perPlant);
Tl.scope = 'Minimum transport cycle; within-day conversion; no additional process queues or policy waiting.';
if any(process > 0)
    warning('computeTloop:referenceOnly', ...
        'Nonzero process delays are reference-only: the daily environment does not execute additional process queues.');
end
switch lower(p.loop.hMode)
    case 'mean'
        Tl.H = ceil(Tl.mean - 1e-9);
    case 'max'
        Tl.H = ceil(Tl.max - 1e-9);
    otherwise
        error('computeTloop:hMode', 'hMode must be mean or max.');
end
Tl.H = max(Tl.H, 1);
end

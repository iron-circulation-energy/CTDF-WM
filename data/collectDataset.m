function ds = collectDataset(ctx, W, lib, years, cNominal, seed, partDir)
%COLLECTDATASET Collect transition data {(s_k, w, s_{k+1})} using behavior policies in specified weather years.
%   Each episode: sample a weather year and starting day, total circulating iron mass c ~ cNominal·U(cRange) (when cNominal is scalar),
%   or c ~ U(cNominal(1), cNominal(2)) (when cNominal is a 1×2 absolute interval, covering the E2 c grid),
%   initial state of charge ~ U(socRange),
%   random material initialization (initMaterial 'random'), then run the behavior policy for episodeLen days.
%   Storage: concatenate episode state trajectories into ds.S (D×M, single), with transitions indexed by (from, to) to avoid duplicating s′.
%   Transitions with pert = true (behavior-perturbation days) violate a = π_w(s) and are used only as state sources during training.
%   Use parfor when p.data.useParfor is true and available, with independent episode streams (seed seed·7 + episode index) for reproducibility.
%   Resume support: run episodes in blocks (p.data.blockEpisodes each, parfor within blocks). If optional partDir is supplied, save each completed block's
%   episode outputs to partDir/part_<block index>.mat; reruns load and skip existing blocks (recompute blocks with mismatched keys or corrupt files).
%   Each episode's random stream depends only on its index, so blocking and the resume block do not change outputs.
%
%   Output ds: S, from, to, id ((nP+nR+1)×T), c (1×M, circulating iron mass for each state), pert (1×T),
%            year, day (1×T), ep (1×T), cost (1×T, CNY/day), info (collection settings).

if nargin < 7
    partDir = '';
end
p = ctx.p;
L = p.data.episodeLen;
nEp = ceil(p.data.nTransitions / L);
D = ctx.L.D;
nA = lib.nAgents;
Scell = cell(nEp, 1);
idCell = cell(nEp, 1);
pertCell = cell(nEp, 1);
costCell = cell(nEp, 1);
metaCell = cell(nEp, 1);
useP = p.data.useParfor && ~isempty(ver('parallel')) && license('test', 'Distrib_Computing_Toolbox');
blk = nEp;
if isfield(p.data, 'blockEpisodes') && ~isempty(p.data.blockEpisodes)
    blk = max(1, round(p.data.blockEpisodes));
end
usePart = ~isempty(partDir);
if usePart && ~exist(partDir, 'dir')
    mkdir(partDir);
end
for b = 1:ceil(nEp / blk)
    e1 = (b - 1) * blk + 1;
    e2 = min(nEp, b * blk);
    key = struct('schemaVersion', 2, 'seed', seed, 'episodes', [e1, e2], 'nEp', nEp, 'L', L, ...
        'years', years, 'cNominal', cNominal, 'p', p, 'lib', lib, 'layout', ctx.L, 'weather', W(years));
    fPart = '';
    if usePart
        fPart = fullfile(partDir, sprintf('part_%04d.mat', b));
        P = loadPart(fPart, key);
        if ~isempty(P)                   % Block already completed: load directly
            Scell(e1:e2) = P.S;
            idCell(e1:e2) = P.id;
            pertCell(e1:e2) = P.pert;
            costCell(e1:e2) = P.cost;
            metaCell(e1:e2) = P.meta;
            continue;
        end
    end
    if useP
        parfor ep = e1:e2
            [Scell{ep}, idCell{ep}, pertCell{ep}, costCell{ep}, metaCell{ep}] = ...
                runOneEpisode(ep, ctx, W, lib, years, cNominal, seed, L, D, nA);
        end
    else
        for ep = e1:e2
            [Scell{ep}, idCell{ep}, pertCell{ep}, costCell{ep}, metaCell{ep}] = ...
                runOneEpisode(ep, ctx, W, lib, years, cNominal, seed, L, D, nA);
        end
    end
    if usePart                           % Save at block level (outside the parfor body)
        savePart(fPart, struct('key', key, 'S', {Scell(e1:e2)}, 'id', {idCell(e1:e2)}, ...
            'pert', {pertCell(e1:e2)}, 'cost', {costCell(e1:e2)}, 'meta', {metaCell(e1:e2)}));
    end
end
M = nEp * (L + 1);
ds.S = zeros(D, M, 'single');
ds.c = zeros(1, M);
T = nEp * L;
ds.from = zeros(1, T);
ds.to = zeros(1, T);
ds.id = zeros(nA, T);
ds.pert = false(1, T);
ds.year = zeros(1, T);
ds.day = zeros(1, T);
ds.ep = zeros(1, T);
ds.cost = zeros(1, T);
for ep = 1:nEp
    base = (ep - 1) * (L + 1);
    ds.S(:, base + (1:L + 1)) = single(Scell{ep});
    ds.c(base + (1:L + 1)) = metaCell{ep}.c;
    tb = (ep - 1) * L;
    ds.from(tb + (1:L)) = base + (1:L);
    ds.to(tb + (1:L)) = base + (2:L + 1);
    ds.id(:, tb + (1:L)) = idCell{ep};
    ds.pert(tb + (1:L)) = pertCell{ep};
    ds.year(tb + (1:L)) = metaCell{ep}.year;
    ds.day(tb + (1:L)) = metaCell{ep}.d0 + (0:L - 1);
    ds.ep(tb + (1:L)) = ep;
    ds.cost(tb + (1:L)) = costCell{ep};
    Scell{ep} = [];                     % Release trajectory storage as the final dataset is assembled.
    idCell{ep} = []; pertCell{ep} = []; costCell{ep} = [];
end
ds.info = struct('nEp', nEp, 'episodeLen', L, 'years', years, 'cNominal', cNominal, 'seed', seed, ...
    'nUnperturbed', nnz(~ds.pert), 'policyCoverage', accumarray(ds.id(:), 1, [lib.nOpt, 1])');
end

function [S, ids, pert, cost, meta] = runOneEpisode(ep, ctx, W, lib, years, cNominal, seed, L, D, nA)
p = ctx.p;
rs = RandStream('twister', 'Seed', seed * 7 + ep);
y = years(randi(rs, numel(years)));
starts = validWeatherStarts(W(y), p, L + 1, years);
if isempty(starts)
    error('collectDataset:window', 'Year %d has no complete episode within the requested split.', y);
end
d0 = starts(randi(rs, numel(starts)));
seg = buildSegment(W(y), d0, L, p);
if numel(cNominal) == 2
    c = cNominal(1) + diff(cNominal) * rand(rs);
else
    c = cNominal * (p.data.cRange(1) + diff(p.data.cRange) * rand(rs));
end
soc = p.data.socRange(1) + diff(p.data.socRange) * rand(rs);
env = IronRustEnv(ctx);
env.reset(seed * 7 + ep, c, soc, struct('seg', seg, 'initMode', 'random'));
S = zeros(D, L + 1, 'single');
ids = zeros(nA, L);
pert = false(1, L);
cost = zeros(1, L);
bs = struct();
S(:, 1) = env.stateVector();
for t = 1:L
    obs = env.getObs();
    [a, pt, bs] = behaviorPolicy(obs, bs, lib, ctx, rs);
    info = env.step(a);
    S(:, t + 1) = env.stateVector();
    ids(:, t) = bs.id;
    pert(t) = pt;
    cost(t) = info.cost;
end
meta = struct('c', c, 'year', y, 'd0', d0);
end

function P = loadPart(f, key)
% Read a completed block; return empty if missing, unreadable, or its key mismatches (seed, episode range, episode length, years, c range)
P = [];
if ~isfile(f)
    return;
end
try
    S = load(f);
    if isfield(S, 'key') && isequaln(S.key, key)
        P = S;
    end
catch
    P = [];
end
end

function savePart(f, P)
% Atomic block save: write a temporary file in the same directory, then rename to replace the target
[fd, nm] = fileparts(f);
tmp = fullfile(fd, [nm, '.tmp.mat']);
save(tmp, '-struct', 'P', '-v7.3');
movefile(tmp, f, 'f');
end

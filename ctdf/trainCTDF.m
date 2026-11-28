function model = trainCTDF(ds, norm, ctx, lib, cfg, opts)
%TRAINCTDF Train a conservation-constrained temporal-difference flow world model (CTDF-WM).
%   Training samples are unperturbed transitions (s, w, s′) (a = π_w(s)); learn m^{π_w}(·|s) conditioned on policy embedding w.
%   Each step: sample a batch and t ~ U(0,1) per sample;
%     First term: X_0 ~ m_0, X_t = (1−t)·X_0 + t·S′, target S′ − X_0;
%     Second term: X_0′ ~ m_0; X̂_t is obtained by integrating the target network from X_0′ to t under (s′, w), using midpoint steps of t/nOde;
%             the target is the target network's projected velocity at (X̂_t, s′, w, t); evaluate the online network at (X̂_t, s, w, t);
%   AdamW (decoupled weight decay) + gradient clipping; update the target network by EMA (coefficient cfg.ema).
%   γ curriculum: if cfg.useGammaCurriculum is true, train cfg.gammaStages sequentially with warm starts; otherwise train only the final γ,
%   with the same total number of steps (single-component comparison E5).
%   Learning diagnostics (Supplementary Figure 10): every diagEvery steps, split the batch into nMicro microbatches, compute their gradients, and estimate gradient variance as Tr Cov;
%   at each stage end, compute sliced W1 between model samples and ground-truth successor measures on validation states (optional opts.gtVal).
%   Empirical distribution-contraction check: save target-network snapshots every snapEvery steps in the final stage (at most maxSnaps).
%   Resumable training (nonempty opts.ckptFile): save a checkpoint every cfg.ckptEvery cumulative steps iter and at each γ-stage end, containing the online network
%   (moved to CPU), target network, Adam first/second moments, cumulative steps, last completed stage index stageIdx and within-stage step index stepIdx,
%   stage-end-processing flag stageDone, both random-stream states, diagnostics, snapshots, stage results, and a key (tag, seed, training settings, available transition count,
%   γ stages and steps per stage). Write a temporary file in the same directory, then rename it (atomic write). If an existing checkpoint has a matching key, restore all state and resume from the next step
%   (bitwise identical to uninterrupted training on CPU); if the key mismatches or the file is unreadable, warn, delete the old checkpoint, and restart training. Delete the checkpoint after normal completion.
%
%   opts fields: seed, tag, gtVal (optional; see groundTruthSM), verbose, gammaStages (can override cfg),
%             ckptFile (optional checkpoint path; no checkpoint is saved by default).
%   Output model: ema (numeric parameters for sampling), net (dlarray online parameters), meta, cfg, norm, gammaFinal,
%              stage (γ and EMA snapshot for each stage), snaps, diag.

if nargin < 6
    opts = struct();
end
seed = getOpt(opts, 'seed', ctx.p.seed);
tag = getOpt(opts, 'tag', 'CTDF-WM');
verbose = getOpt(opts, 'verbose', true);
stages = getOpt(opts, 'gammaStages', cfg.gammaStages);
ckptFile = getOpt(opts, 'ckptFile', '');
rs = RandStream('twister', 'Seed', seed);
rsEval = RandStream('twister', 'Seed', seed + 7919);   % Diagnostics use an independent random stream without disturbing training draws (comparable single-component ablations)

n = norm.n;
D = norm.D;
cfg.nMat = n;
B = cfg.batch;
[net, meta] = buildVelocityNet(D, lib.dimEmb, cfg, seed);
useGPU = decideGPU(cfg.useGPU);
if useGPU
    net = dlupdate(@gpuArray, net);
end
ema = paramsToNumeric(net);

elig = find(~ds.pert);
if isempty(elig)
    error('trainCTDF:data', 'No unperturbed transitions are available for training.');
end
Wemb = single(embeddingsFromIds(lib, ds.id(:, elig)));
cFrom = ds.c(ds.from(elig));

if cfg.useGammaCurriculum
    stageList = stages;
    stepsList = cfg.stepsPerStage * ones(1, numel(stages));
else
    stageList = stages(end);
    stepsList = cfg.stepsPerStage * numel(stages);
end
if any(stageList > 0) && 1 / (1 - stageList(end)) < ctx.Tl.mean
    warning('trainCTDF:horizon', 'The final effective horizon %.1f d is shorter than the closed-loop turnaround time %.1f d.', 1 / (1 - stageList(end)), ctx.Tl.mean);
end

avgG = [];
avgSq = [];
iter = 0;
dgn.loss = [];
dgn.l1 = [];
dgn.l2 = [];
dgn.gnorm = [];
dgn.gradVar = zeros(0, 3);          % [stage, step, Tr Cov]
dgn.stageGamma = stageList;
dgn.horizonW1 = nan(numel(stageList), 1);
snaps = {};
stage = struct('gamma', {}, 'ema', {});
prec = cfg.precision;

% ---------------- Resume training: read checkpoint ----------------
% The checkpoint records the latest completed stageIdx and its within-stage stepIdx; stageDone indicates whether stage-end processing (stage
% snapshot and stage-end W1) has run: if true, start at step 1 of stage stageIdx + 1; otherwise resume at step stepIdx + 1 of stage stageIdx
% (if stepIdx equals the stage length, the inner loop is empty and only the pending stage-end processing runs, once).
useCk = ~isempty(ckptFile);
ckEvery = getOpt(cfg, 'ckptEvery', inf);
stepCk = useCk && isfinite(ckEvery) && ckEvery >= 1;
key = struct('tag', tag, 'seed', seed, 'cfg', trainingCfg(cfg), 'nElig', numel(elig), 'stageList', stageList, ...
    'stepsList', stepsList);
if useCk
    key.schemaVersion = 2;
    key.dataset = datasetSignature(ds);
    key.normalizer = norm;
    key.library = lib;
end
s0 = 1;                 % Stage at which to start (resume) training
it0 = 0;                % Number of completed steps in this stage
if useCk && isfile(ckptFile)
    ck = readCkpt(ckptFile, key, tag);
    if ~isempty(ck)
        net = ck.net;
        avgG = ck.avgG;
        avgSq = ck.avgSq;
        if useGPU
            net = dlupdate(@gpuArray, net);
            if ~isempty(avgG)
                avgG = dlupdate(@gpuArray, avgG);
                avgSq = dlupdate(@gpuArray, avgSq);
            end
        end
        ema = paramsToDevice(ck.ema, useGPU, cfg.precision);
        iter = ck.iter;
        rs.State = ck.rsState;
        rsEval.State = ck.rsEvalState;
        dgn = ck.dgn;
        snaps = ck.snaps;
        stage = ck.stage;
        if ck.stageDone
            s0 = ck.stageIdx + 1;
        else
            s0 = ck.stageIdx;
            it0 = ck.stepIdx;
        end
        if verbose
            fprintf('[%s] Resumed from checkpoint (%s): %d steps completed in total.\n', tag, ckptFile, iter);
        end
    end
end

for sIdx = s0:numel(stageList)
    gamma = stageList(sIdx);
    itStart = 1;
    if sIdx == s0
        itStart = it0 + 1;              % Resume: skip steps already completed before the checkpoint
    end
    for it = itStart:stepsList(sIdx)
        iter = iter + 1;
        pos = randi(rs, numel(elig), 1, B);
        bi = elig(pos);
        c = cFrom(pos);
        S0 = double(ds.S(:, ds.from(bi)));
        S1 = double(ds.S(:, ds.to(bi)));
        Xs = toModel(S0, c, norm);
        X1 = toModel(S1, c, norm);
        lc = log(c / norm.cRef);
        condS = [Xs; lc];
        condSp = [X1; lc];
        wE = double(Wemb(:, pos));
        t = rand(rs, 1, B);
        X0a = double(sampleSource(meta, n, norm.matScale, B, cfg, rs));
        Xt1 = (1 - t) .* X0a + t .* X1;
        u1 = X1 - X0a;
        Xt1D = toDev(Xt1, useGPU, prec);
        u1D = toDev(u1, useGPU, prec);
        condSD = toDev(condS, useGPU, prec);
        wED = toDev(wE, useGPU, prec);
        tD = toDev(t, useGPU, prec);
        if gamma > 0
            X0b = sampleSource(meta, n, norm.matScale, B, cfg, rs);
            condSpD = toDev(condSp, useGPU, prec);
            Xhat = odeMidpoint(ema, toDev(X0b, useGPU, prec), condSpD, wED, tD, cfg.nOde, meta, cfg);
            u2 = velocityForward(ema, Xhat, condSpD, wED, tD, meta);
            if cfg.useNullSpaceProj
                u2 = nullSpaceProj(u2, n);
            end
        else
            Xhat = Xt1D;
            u2 = zeros(size(Xt1), 'like', Xhat);
        end
        [loss, grads, l1, l2] = dlfeval(@td2Loss, net, Xt1D, u1D, Xhat, u2, condSD, wED, tD, gamma, meta, cfg);
        [net, avgG, avgSq, gn] = adamwStep(net, grads, avgG, avgSq, iter, cfg.lr, cfg, meta);
        ema = emaUpdate(ema, net, cfg.ema);
        metrics = double(gather([extractdata(loss), extractdata(l1), extractdata(l2)]));
        dgn.loss(end + 1) = metrics(1);
        dgn.l1(end + 1) = metrics(2);
        dgn.l2(end + 1) = metrics(3);
        dgn.gnorm(end + 1) = gn;

        % Gradient-variance diagnostics
        if mod(it, cfg.diagEvery) == 0 || it == stepsList(sIdx)
            mB = floor(B / cfg.nMicro);
            s1 = 0;
            s2 = 0;
            for mm = 1:cfg.nMicro
                cols = (mm - 1) * mB + (1:mB);
                [~, gm] = dlfeval(@td2Loss, net, Xt1D(:, cols), u1D(:, cols), Xhat(:, cols), u2(:, cols), ...
                    condSD(:, cols), wED(:, cols), tD(cols), gamma, meta, cfg);
                gv = flattenGrads(gm);
                s1 = s1 + gv;
                s2 = s2 + sum(gv .^ 2);
            end
            gbar = s1 / cfg.nMicro;
            trCov = s2 / cfg.nMicro - sum(gbar .^ 2);        % Trace of microbatch-gradient covariance (Welford-equivalent form)
            dgn.gradVar(end + 1, :) = [sIdx, it, double(gather(trCov))];
        end
        % Distribution-contraction snapshots (final stage)
        if sIdx == numel(stageList) && mod(it, cfg.snapEvery) == 0
            snaps{end + 1} = paramsToCPU(ema); %#ok<AGROW>
            if numel(snaps) > cfg.maxSnaps
                snaps(1) = [];
            end
        end
        if verbose && (it == 1 || mod(it, max(1, floor(stepsList(sIdx) / 5))) == 0)
            fprintf('[%s] gamma=%.2f, step %d/%d, loss %.4e (one-step term %.4e, bootstrap term %.4e)\n', tag, gamma, it, ...
                stepsList(sIdx), dgn.loss(end), dgn.l1(end), dgn.l2(end));
        end
        % Resume support: save checkpoint after all state updates for this step (including diagnostics and snapshots)
        if stepCk && mod(iter, ckEvery) == 0
            saveCkpt(ckptFile, key, net, ema, avgG, avgSq, iter, sIdx, it, false, rs, rsEval, dgn, snaps, stage);
        end
    end
    stage(sIdx).gamma = gamma;
    stage(sIdx).ema = paramsToCPU(ema);
    % Stage-end prediction error (relative to ground-truth successor measures)
    if isfield(opts, 'gtVal') && ~isempty(opts.gtVal)
        gv = opts.gtVal;
        gi = find(abs(gv.gammas - gamma) < 1e-9, 1);
        if ~isempty(gi)
            tmpModel = struct('ema', ema, 'meta', meta, 'cfg', cfg, 'norm', norm, 'gammaFinal', gamma, 'useGPU', useGPU);
            dgn.horizonW1(sIdx) = evalAgainstGT(tmpModel, gv, gi, rsEval, ctx);
        end
    end
    % Resume support: save checkpoint at stage end (stageDone = true; resume at the next stage without repeating this stage's end processing)
    if useCk
        saveCkpt(ckptFile, key, net, ema, avgG, avgSq, iter, sIdx, stepsList(sIdx), true, rs, rsEval, dgn, snaps, stage);
    end
end

model.net = dlupdate(@gather, net);          % Move online-network parameters to CPU so cached models can be loaded on machines without a GPU
model.ema = paramsToCPU(ema);
model.meta = meta;
model.cfg = cfg;
model.norm = norm;
model.gammaFinal = stageList(end);
model.stage = stage;
model.snaps = snaps;
model.diag = dgn;
model.useGPU = useGPU;
model.tag = tag;
% Normal training completion: delete checkpoint (and any temporary files left by interruption)
if useCk
    deleteIfExists(ckptFile);
    deleteIfExists(ckptTmpName(ckptFile));
end
end

% ---------------- Local functions ----------------
function v = getOpt(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function tf = decideGPU(flag)
if ischar(flag) || isstring(flag)
    tf = strcmpi(flag, 'auto') && canUseGPU();
else
    tf = logical(flag) && canUseGPU();
end
end

function A = toDev(A, useGPU, prec)
if isa(A, 'dlarray')
    return;
end
A = cast(A, prec);
if useGPU && ~isa(A, 'gpuArray')
    A = gpuArray(A);
end
end

function P = paramsToNumeric(net)
fn = fieldnames(net);
P = struct();
for m = 1:numel(fn)
    P.(fn{m}) = extractdata(net.(fn{m}));
end
end

function P = paramsToDevice(P, useGPU, prec)
if ~useGPU
    return;
end
fn = fieldnames(P);
for m = 1:numel(fn)
    P.(fn{m}) = gpuArray(cast(P.(fn{m}), prec));
end
end

function P = paramsToCPU(P)
P = structfun(@gather, P, 'UniformOutput', false);
end

function ema = emaUpdate(ema, net, tau)
fn = fieldnames(ema);
for m = 1:numel(fn)
    ema.(fn{m}) = (1 - tau) * ema.(fn{m}) + tau * extractdata(net.(fn{m}));
end
end

function g = flattenGrads(grads)
fn = fieldnames(grads);
parts = cell(numel(fn), 1);
for m = 1:numel(fn)
    v = extractdata(grads.(fn{m}));
    parts{m} = double(v(:));
end
g = vertcat(parts{:});
end

function w1 = evalAgainstGT(model, gv, gi, rs, ctx)
nS = size(gv.S0, 2);
vals = zeros(nS, 1);
for m = 1:nS
    gt = gv.samples{gi}(:, :, m);
    K = size(gt, 2);
    smp = sampleGHM(model, gv.S0(:, m), gv.c0(m), gv.emb0(:, m), K, rs);
    Xg = toModel(gt, gv.c0(m), model.norm);
    Xm = toModel(smp, gv.c0(m), model.norm);
    vals(m) = wasserstein1(Xm, Xg, struct('method', 'sliced', 'nDirs', ctx.p.exp.slicedDirs, 'seed', m));
end
w1 = mean(vals);
end

function c = trainingCfg(cfg)
% Training settings in checkpoint key: omit fields that do not affect training numerics (checkpoint interval, decision settings, and device selection; consistent with the model-cache fingerprint)
c = rmfield(cfg, intersect(fieldnames(cfg), {'ckptEvery', 'lambda', 'lambdaGrid', 'K', 'gpiMode', 'varthetaDays', ...
    'useGPU'}));
end

function ck = readCkpt(f, key, tag)
% Read checkpoint; if its key mismatches (changed training settings, data, seed, or stages) or the file is unreadable, warn, delete the old file, and return empty (train from scratch)
ck = [];
try
    L = load(f, 'ck');
    if isequaln(L.ck.key, key)
        ck = L.ck;
        return;
    end
    warning('trainCTDF:ckpt', '[%s] Checkpoint %s does not match the current training settings; deleting it and restarting training.', tag, f);
catch
    warning('trainCTDF:ckpt', '[%s] Checkpoint %s cannot be read (corrupt file or incompatible format); deleting it and restarting training.', tag, f);
end
delete(f);
end

function saveCkpt(f, key, net, ema, avgG, avgSq, iter, sIdx, it, stageDone, rs, rsEval, dgn, snaps, stage)
% Atomic checkpoint write: save to a temporary file in the same directory, then rename to replace the target (interruption cannot leave a corrupt checkpoint)
ck.key = key;
ck.net = dlupdate(@gather, net);          % Move online network to CPU
ck.ema = paramsToCPU(ema);
ck.avgG = avgG;
ck.avgSq = avgSq;
if ~isempty(avgG)
    ck.avgG = dlupdate(@gather, avgG);
    ck.avgSq = dlupdate(@gather, avgSq);
end
ck.iter = iter;
ck.stageIdx = sIdx;                       % Latest completed stage index
ck.stepIdx = it;                          % Latest completed step index within that stage
ck.stageDone = stageDone;                 % Whether stage-end processing has completed
ck.rsState = rs.State;
ck.rsEvalState = rsEval.State;
ck.dgn = dgn;
ck.snaps = snaps;
ck.stage = stage;
fd = fileparts(f);
if ~isempty(fd) && ~exist(fd, 'dir')
    mkdir(fd);
end
tmp = ckptTmpName(f);
save(tmp, 'ck', '-v7.3');
movefile(tmp, f, 'f');
end

function t = ckptTmpName(f)
[fd, nm] = fileparts(f);
t = fullfile(fd, [nm, '.tmp.mat']);
end

function deleteIfExists(f)
if isfile(f)
    delete(f);
end
end

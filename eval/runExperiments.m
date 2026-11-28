function results = runExperiments(p, opts)
%RUNEXPERIMENTS Experiment coordinator: capacity checks, data collection, model training, E1—E7, supplementary tables, and all regional figures.
%   results = runExperiments(p) runs all experiments; opts fields:
%     only       Cell array listing experiment blocks to run; default is all:
%                'train' (dataset, reference distribution, all learned models, λ and MPC tuning), 'capacity' (conservation, critical circulating mass, and event risk),
%                'E1'—'E7', 'checks' (conservation and model-property checks), 'figW' (weather-data figures F02—F04),
%                'fig02' (state-vector schematic F20), 'fig03' (test-year SOC and node margins F06);
%     skipTests  If true, skip unit tests (default: run tests/ first and require all to pass);
%     stamp      Timestamp (default: current time), shared by all experiment directories in the same run;
%     verbose    Training progress output (default true);
%     cache      'use' (default), 'refresh', 'off': caching mode for datasets, ground-truth samples, and models (see "Model cache").
%                A given set of model-affecting parameters requires collection and training only once; subsequent runs read the cache automatically.
%     resume     Resume an interrupted run (default false). true: continue the most recent run under results/common/ (lexicographically greatest timestamp directory
%                in yyyyMMdd_HHmmss format); alternatively, supply a timestamp string to continue that run. Current parameters must exactly match
%                p in that run's common/<timestamp>/config.mat (isequaln), or an error requests a new run because parameters have changed
%                (model caches are still reused automatically). Resuming retains the original timestamp directories: read M0 selection, λ tuning, and MPC settings from
%                M0.mat, lambda.mat, mpc.mat in common/<timestamp>/ (saved in every mode); if capacity checks or experiment blocks already have results.mat, read
%                and skip them (no recomputation or replotting); E1/E2/E3/E5 read completed evaluation episodes from their episodes/ directories, and E6 reads
%                completed variants from variants/. Dataset chunks, per-state ground-truth replay results, and training checkpoints are stored in the cache directory; when cache is
%                'use', all modes automatically resume from interruptions (see collectDataset, groundTruthSM, trainCTDF).
%   Result directories: p.exp.resultsRoot/<experiment>/<timestamp>/, each containing config.mat (full parameters, seeds, and dependency directories), results.mat,
%   log.txt, ver.txt, and corresponding figures/tables. Shared data (weather years, dataset chunks, models, ground-truth samples) are saved in common/<timestamp>/.
%   Leakage prevention: statistics, normalization, behavior data, λ and MPC tuning use training/validation years only; test years are reserved for final reporting.

if nargin < 2
    opts = struct();
end
allExp = {'train', 'capacity', 'E1', 'E2', 'E3', 'E4', 'E5', 'E6', 'E7', 'checks', 'figW', 'fig02', 'fig03', 'diagGPI', 'diagGPI2', 'diagGPI3', 'diagGPI4', 'diagShed', 'diagMPC', 'diagMass', 'diagSizing'};
only = getf(opts, 'only', getf(p.exp,'only',allExp));
if isstring(only), only=cellstr(only); end
if ~iscellstr(only) || any(~ismember(lower(string(only)),lower(string(allExp)))) || ...
        numel(unique(lower(string(only))))~=numel(only)
    error('runExperiments:only','only must contain distinct supported experiment names: %s.',strjoin(allExp,', '));
end
protocol=[];
if isfield(p,'protocol')
    protocol=paperProtocolPreflight(p,[],struct('mode','prepared','throwOnError',true));
end
runSource = sourceFingerprint(fileparts(fileparts(mfilename('fullpath'))),p);
runtimeInfo = configureRuntime(p);
want = @(name) any(strcmpi(only, name));
verbose = getf(opts, 'verbose', true);
root = p.exp.resultsRoot;
% Resuming: determine the timestamp and verify parameters before newRunDir overwrites config.mat.
resume = getf(opts, 'resume', false);
if isstring(resume)
    resume = char(resume);
end
if ischar(resume)
    stamp = resume;
    resume = true;
elseif resume
    stamp = latestStamp(fullfile(root, 'common'));
else
    stamp = getf(opts, 'stamp', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss')));
end
resume = logical(resume);
evalOnlyChange = false;
if ~resume, assertFreshRunDirectory(root,stamp); end
if resume
    checkResume(fullfile(root, 'common', stamp, 'config.mat'), p, stamp);
    sf=fullfile(root,'common',stamp,'source_fingerprint.mat');
    if ~isfile(sf), error('runExperiments:sourceChanged','Legacy run has no source fingerprint; start a new run.'); end
    old=load(sf,'runSource');
    if ~isequaln(old.runSource,runSource)
        if trainingSourceMatches(old.runSource,runSource)
            evalOnlyChange=true;   % Only evaluation, accounting, or plotting code changed: training-related code and data are unchanged, so resuming is allowed.
        else
            error('runExperiments:sourceChanged','Training-relevant code or data changed; start a new run.');
        end
    end
end
if ~getf(opts, 'skipTests', false)
    tr = runtests(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'tests'));
    if any([tr.Failed]) || any([tr.Incomplete])
        error('runExperiments:tests', 'Unit tests did not all pass (%d failures); stopping the run.', nnz([tr.Failed]));
    end
end
seeds = p.exp.seeds(:)';
yrTrain = p.weather.train;
yrVal = p.weather.val;
yrTest = p.weather.test;
S = plotStyle(p);
results = struct('stamp', stamp,'requestedExperiments',{only},'runtime',runtimeInfo);

% ================= Shared setup =================
R0 = newRunDir(root, 'common', stamp, p, struct('seeds', seeds));
save(fullfile(R0.dir,'source_fingerprint.mat'),'runSource');
if resume
    logMsg(R0.fid, 'Resuming run %s (parameters match the original run; completed results are loaded directly).', stamp);
    if evalOnlyChange
        logMsg(R0.fid, ['Resume note: evaluation, accounting or plotting code changed; training code, data and model parameters are unchanged. ', ...
            'Previously trained models are reused; unfinished experiment blocks use the updated code.']);
    end
end
tAll = tic;
C = buildCase(p);
if ~isempty(protocol)
    protocol=paperProtocolPreflight(p,C.W,struct('mode','prepared','throwOnError',true));
    results.protocol=protocol;
    save(fullfile(R0.dir,'paper_protocol.mat'),'protocol');
    writetable(protocol.checks,fullfile(R0.dir,'paper_preflight.csv'),'Encoding','UTF-8');
    writetable(protocol.budget,fullfile(R0.dir,'paper_planned_budget.csv'),'Encoding','UTF-8');
end
ctx = C.ctx;
cm = C.cm;
logMsg(R0.fid, 'Case %s: %d plants, %d reduction stations, %d hubs, %d links; material dimension n = %d, state dimension D = %d.', p.caseName, ...
    C.topo.nP, C.topo.nR, C.topo.nH, C.topo.nE, C.idx.n, ctx.L.D);
logMsg(R0.fid, 'T_loop = %.2f d（H = %d）；Φ̄ = %.1f t/d，δ^D = %.1f，δ^U = %.1f，D_max = %d，U_max = %d，q̂ = %.3f。', ...
    C.Tl.mean, C.Tl.H, C.stats.Phi, C.stats.deltaD, C.stats.deltaU, C.stats.Dmax, C.stats.Umax, C.stats.qhat);
logMsg(R0.fid, 'M_LL = %.0f t, M_crit = %.0f t, M_0 = %.0f t, M_crit(epsilon=%.2f) = %.0f t, nominal c = %.0f t.', ...
    cm.M_LL, cm.M_crit, cm.M_0, cm.eps, cm.M_eps, C.cNominal);
W = C.W; %#ok<NASGU>
save(fullfile(R0.dir, 'case.mat'), 'W', 'cm', '-v7.3');
lib = policyLibrary(p, C.topo, C.stats, p.seed);
results.case = struct('Tl', C.Tl, 'stats', rmfield(C.stats, 'bootRaw'), 'cm', rmfield(cm, {'PF', 'Meps'}), ...
    'cNominal', C.cNominal);

% ================= Capacity checks (mass conservation, critical circulating mass, event risk) =================
th = struct('massBalance', [], 'criticalMass', [], 'eventRisk', []);
if want('capacity') || want('checks')
    [done, thDone] = loadDone(resume, root, 'capacity', stamp, 'th', R0.fid);
    if done
        th = thDone;
    else
        Rt = newRunDir(root, 'capacity', stamp, p, struct('common', R0.dir));
        t0 = tic;
        th.massBalance = checkMassBalance(ctx, C.W, yrTrain, C.cNominal, p.exp.verifyDays, p.seed + 11);
        logMsg(Rt.fid, 'Mass conservation: %d days, max|1ᵀx − c|/c = %.2e, SOC identity error = %.2e (make-up iron term %.2e), passed = %d.', ...
            th.massBalance.nDays, th.massBalance.maxConsRel, th.massBalance.maxSocErr, th.massBalance.maxMakeupTerm, th.massBalance.pass);
        th.criticalMass = checkCriticalMass(ctx, C.stats, cm);
        th.exactOperator = checkExactOperator();
        logMsg(Rt.fid, 'Critical circulating mass: M_crit = %.0f t; (a) passed = %d; (b) passed = %d; maximum conservation error %.2e t.', ...
            th.criticalMass.Mcrit, th.criticalMass.summary.aPass, th.criticalMass.summary.bPass, th.criticalMass.summary.maxConsErr);
        th.eventRisk = checkEventRisk(ctx, C.stats, cm, p.exp.riskEvents, p.seed + 13);
        logMsg(Rt.fid, 'Event risk: fitted slope %.3e, geometric-tail slope %.3e, fraction of matching thresholds %.2f.', th.eventRisk.slopeFit, ...
            th.eventRisk.slopeTheory, th.eventRisk.thresholdMatch);
        th.criticalMassNet = checkCriticalMassNetwork(ctx, C.W, yrVal, cm, lib);
        logMsg(Rt.fid, 'Full-network environment checks completed (%s). Elapsed %.1f s.', th.criticalMassNet.note, toc(t0));
        save(fullfile(Rt.dir, 'results.mat'), 'th');
        writetable(th.criticalMass.table, fullfile(Rt.dir, 'critical_mass.csv'), 'Encoding', 'UTF-8');
        writetable(th.criticalMass.recovery,fullfile(Rt.dir,'critical_mass_recovery.csv'),'Encoding','UTF-8');
        writetable(th.exactOperator.table,fullfile(Rt.dir,'exact_operator_checks.csv'),'Encoding','UTF-8');
        writetable(th.eventRisk.table, fullfile(Rt.dir, 'event_risk.csv'), 'Encoding', 'UTF-8');
        writetable(th.criticalMassNet.table, fullfile(Rt.dir, 'critical_mass_network.csv'), 'Encoding', 'UTF-8');
        fclose(Rt.fid);
    end
    results.capacity = th;
end

% ================= Dependency checks =================
learned = {'M1','M3','M4'};
requestedMethods = {};
if want('E3'), requestedMethods=[requestedMethods,p.exp.e3Methods]; end
if want('E2'), requestedMethods=[requestedMethods,p.exp.e2Methods]; end
if want('E2') && isfield(p.exp,'e2Extra') && ~isempty(p.exp.e2Extra), requestedMethods=[requestedMethods,{p.exp.e2Extra.name}]; end
if want('E1') || want('fig03'), requestedMethods=[requestedMethods,{p.exp.e1Method}]; end
if want('E4'), requestedMethods=[requestedMethods,learned]; end
if want('E5') || want('checks'), requestedMethods=[requestedMethods,{'M1'}]; end
if want('diagGPI') || want('diagGPI2') || want('diagGPI3') || want('diagGPI4'), requestedMethods=[requestedMethods,{'M1'}]; end
if want('train'), requestedMethods=[requestedMethods,learned,p.exp.e3Methods]; end
needModels=intersect(learned,requestedMethods,'stable');
% Lambda is selected on M1 validation trajectories for all learned comparisons.
if ~isempty(needModels), needModels=union({'M1'},needModels,'stable'); end
needM1=~isempty(needModels);
needMPC=any(strcmp(requestedMethods,'M2')) || any(strcmp(requestedMethods,'M2o')) || want('diagMPC');
needGT=want('E4') || want('E5') || want('checks') || want('train');
needData=needM1;
needAbl=want('E5') || want('train');
ablSeeds=intersect(seeds,getf(p.exp,'elementSeeds',seeds),'stable');

% ================= M0 reference policy (validation years) =================
% Save selection to common/<timestamp>/M0.mat; read directly when resuming.
t0 = tic;
fRef = fullfile(R0.dir, 'M0.mat');
if resume && isfile(fRef)
    L = load(fRef, 'ref');
    ref = L.ref;
    logMsg(R0.fid, 'M0 reference policy: %s (resumed from M0.mat).', ref.name);
else
    ref = referencePolicy(ctx, C.W, lib, yrVal, C.cNominal, seeds(1));
    saveAtomic(fRef, struct('ref', ref));
    logMsg(R0.fid, 'M0 reference policy: %s (lowest mean validation cost), elapsed %.1f s.', ref.name, toc(t0));
end
w0 = ref.w;
writetable(ref.table, fullfile(R0.dir, 'M0_selection.csv'), 'Encoding', 'UTF-8');
results.M0 = ref;

% ================= Model cache =================
% Datasets, successor-measure ground truth, and trained models depend only on "model-affecting parameters" (physical, cost, weather, forecast, statistics, policy library, data and training
% settings, seeds, and ground-truth settings; see modelFingerprint). Save fingerprint.mat in results/cache/<timestamp>/; on later runs,
% read a cache with an exactly matching fingerprint directly; changing any relevant parameter automatically creates a new cache and repeats collection and training.
% opts.cache: 'use' (default, read/write cache), 'refresh' (ignore existing contents, recompute and overwrite), 'off' (do not use a cache directory).
% Intermediate files for resuming training/runs (data chunks data/parts_*, per-state ground truth gt_parts_*, training checkpoints ckpt/) also reside in the cache directory,
% and are read only in 'use' mode; 'refresh'/'off' first delete old intermediate files, then recompute. Chunk and per-state files are deleted after completion.
cacheMode = lower(getf(opts, 'cache', 'use'));
canRead = strcmp(cacheMode, 'use');
if strcmp(cacheMode, 'off')
    store = R0.dir;
else
    [store, hit] = locateCache(fullfile(root, 'cache'), modelFingerprint(p), stamp);
    if hit
        msg = 'found a cache with a matching fingerprint';
    else
        msg = 'created a new cache';
    end
    logMsg(R0.fid, 'Model-cache directory: %s (%s, mode %s).', store, msg, cacheMode);
end
results.cacheDir = store;

% ================= Data collection =================
ds = [];
nrm = [];
if needData
    t0 = tic;
    dataDir = fullfile(store, 'data');
    if canRead && isfile(fullfile(dataDir, 'train_index.mat')) && isfile(fullfile(dataDir, 'val_index.mat'))
        ds = loadChunked(dataDir, 'train');
        dsVal = loadChunked(dataDir, 'val');
        src = 'loaded from cache';
    else
        cRangeAbs = [p.data.cCover(1) * 0.5 * cm.M_LL, p.data.cCover(2) * 2 * cm.M_crit];
        if isfield(p.data, 'cRangeAbs') && numel(p.data.cRangeAbs) == 2
            cRangeAbs = p.data.cRangeAbs;               % Explicit mass-sampling interval at the design point, covering the E2 grid and mass scan
        end
        partTrain = fullfile(dataDir, 'parts_train');      % Resuming: save episode outputs by chunk, then delete after writing the data cache.
        partVal = fullfile(dataDir, 'parts_val');
        if ~canRead
            removeDir(partTrain);                          % 'refresh'/'off': do not use old chunk files.
            removeDir(partVal);
        end
        ds = collectDataset(ctx, C.W, lib, yrTrain, cRangeAbs, p.seed + 1, partTrain);
        pv = ctx.p;
        pv.data.nTransitions = max(pv.data.episodeLen, round(p.data.valFrac * p.data.nTransitions));
        ctxV = ctx;
        ctxV.p = pv;
        dsVal = collectDataset(ctxV, C.W, lib, yrVal, cRangeAbs, p.seed + 2, partVal);
        saveChunked(ds, dataDir, 'train', p.data.chunkCols);
        saveChunked(dsVal, dataDir, 'val', p.data.chunkCols);
        removeDir(partTrain);
        removeDir(partVal);
        src = 'newly collected';
    end
    ctx.Cref = mean(ds.cost(~ds.pert));
    C.ctx = ctx;
    nrm = buildNormalizer(ds, ctx);
    cr = ds.info.cNominal;
    logMsg(R0.fid, 'Dataset (%s): %d training transitions (%d unperturbed), %d validation transitions; c sampling range %s t; C_ref = %.4g CNY/day; elapsed %.1f s.', ...
        src, numel(ds.from), ds.info.nUnperturbed, numel(dsVal.from), mat2str(round(cr)), ctx.Cref, toc(t0));
    covT = array2table(ds.info.policyCoverage, 'VariableNames', lib.names);
    writetable(covT, fullfile(R0.dir, 'policy_coverage.csv'), 'Encoding', 'UTF-8');
end

% ================= Test states and successor-measure ground truth =================
gtTest = [];
gtVal = [];
if needGT
    t0 = tic;
    gtFile = fullfile(store, 'groundTruth.mat');
    if canRead && isfile(gtFile)
        L = load(gtFile, 'gtTest', 'gtVal');
        gtTest = L.gtTest;
        gtVal = L.gtVal;
        src = 'loaded from cache';
    else
        gam = p.ctdf.gammaStages;
        gtPartTest = fullfile(store, 'gt_parts_test');     % Resuming: save ground-truth samples per state, then delete after saving groundTruth.mat.
        gtPartVal = fullfile(store, 'gt_parts_val');
        if ~canRead
            removeDir(gtPartTest);                         % 'refresh'/'off': do not use old per-state files.
            removeDir(gtPartVal);
        end
        stTest = sampleStates(ctx, C.W, lib, yrTest, p.exp.gtStates, w0, C.cNominal, p.seed + 3);
        gtTest = groundTruthSM(ctx, lib, stTest, gam, struct('R', p.exp.gtR, 'Tcap', p.exp.gtTcap, ...
            'nSamples', p.exp.gtSamples, 'seed', p.seed + 4, 'partDir', gtPartTest));
        stVal = sampleStates(ctx, C.W, lib, yrVal, p.exp.gtValStates, w0, C.cNominal, p.seed + 5);
        gtVal = groundTruthSM(ctx, lib, stVal, gam, struct('R', p.exp.gtR, 'Tcap', p.exp.gtTcap, ...
            'nSamples', p.exp.gtSamples, 'seed', p.seed + 6, 'partDir', gtPartVal));
        saveAtomic(gtFile, struct('gtTest', gtTest, 'gtVal', gtVal), '-v7.3');
        removeDir(gtPartTest);
        removeDir(gtPartVal);
        src = 'newly generated';
    end
    logMsg(R0.fid, 'Successor-measure ground truth (%s): %d test states, %d validation states, %d rollouts × %d days per state; truncation probability %s; initial-state reconstruction error %.2e; elapsed %.1f s.', ...
        src, size(gtTest.S0, 2), size(gtVal.S0, 2), p.exp.gtR, p.exp.gtTcap, mat2str(gtTest.truncMass, 3), ...
        max([gtTest.initErr, gtVal.initErr]), toc(t0));
    results.reference=struct('type',gtTest.referenceType,'kernelScope',gtTest.kernelScope, ...
        'independentPaths',gtTest.independentContinuationCount,'samplesPerState',gtTest.sampleCountPerState, ...
        'samplesShareContinuations',true,'Tcap',gtTest.Tcap,'gammas',gtTest.gammas, ...
        'riskTailBound',gtTest.riskTruncationBound,'riskFunctional',gtTest.riskFunctional, ...
        'pathRiskMean',{gtTest.pathRiskMean},'pathRiskInfiniteHorizonCI',{gtTest.pathRiskInfiniteHorizonCI});
end

% ================= Model training (all seeds; read cached models directly) =================
% Resume training: save each completed model immediately to models_seed<seed>.mat; checkpoints for models in training are ckpt/<model_name>_seed<seed>.mat
% (see trainCTDF). After interruption, reruns continue from checkpoints; checkpoints are automatically deleted after training completes.
models = struct();
for nm={'M1','M3','M4','noNull','gauss','noCurr'}, models.(nm{1})=cell(1,numel(seeds)); end
trainTime = struct('M1', nan(1, numel(seeds)), 'M3', nan(1, numel(seeds)), 'M4', nan(1, numel(seeds)));
if needM1
    need = needModels;
    ckDir = fullfile(store, 'ckpt');
    if ~exist(ckDir, 'dir')
        mkdir(ckDir);
    end
    for si = 1:numel(seeds)
        s = seeds(si);
        need=needModels;
        if needAbl && ismember(s,ablSeeds), need=[need,{'noNull','gauss','noCurr'}]; end
        fM = fullfile(store, sprintf('models_seed%d.mat', s));
        mdl = struct();
        if canRead && isfile(fM)
            L = load(fM, 'mdl');
            mdl = L.mdl;
        end
        loaded = intersect(need, fieldnames(mdl), 'stable');
        for k = 1:numel(need)
            nm = need{k};
            if ~isfield(mdl, nm)
                t0 = tic;
                ckFile = fullfile(ckDir, sprintf('%s_seed%d.mat', nm, s));
                if ~canRead && isfile(ckFile)
                    delete(ckFile);                        % 'refresh'/'off': do not use old checkpoints.
                end
                mdl.(nm) = trainNamed(nm, ds, nrm, ctx, lib, p.ctdf, s, gtVal, verbose, ckFile);
                if isfield(trainTime, nm)
                    trainTime.(nm)(si) = toc(t0);
                end
                saveAtomic(fM, struct('mdl', mdl), '-v7.3');   % Save immediately after training each model (atomic write).
            end
            models.(nm){si} = refreshDecisionCfg(mdl.(nm), p.ctdf);
        end
        logMsg(R0.fid, 'Seed %d: cached models [%s]; newly trained [%s]; training time: M1 %.1f s, M3 %.1f s, M4 %.1f s.', s, ...
            strjoin(loaded, ' '), strjoin(setdiff(need, loaded, 'stable'), ' '), trainTime.M1(si), trainTime.M3(si), ...
            trainTime.M4(si));
    end
    results.trainTime = trainTime;
end
sIdx = @(s) find(seeds == s, 1);

% ================= Decision-rule selection and λ tuning (validation years, M1 seed 1) =================
% Prespecified rule (p.protocol.decisionBoundary): estimate all candidate values with common random numbers;
%   1) On validation years × {normal, drought}, evaluate decision modes {distributed, centralized, centralized + training-year value calibration} × holding periods p.ctdf.holdGrid at λ = 0
%      (0 means H = ⌈T_loop⌉);
%   2) If the minimum distributed validation cost does not exceed (1 + p.ctdf.distTol) times the minimum across all configurations, select distributed (consistent with distinct real-world agents);
%      otherwise select the configuration with minimum validation cost;
%   3) Tune λ using p.ctdf.lambdaGrid for the selected configuration. Save results to common/<timestamp>/decision.mat and read directly on resumption;
%      do not subsequently change them based on test-year results. Value calibration uses training years only (TruthStore fixed-policy episodes are cached in common/<timestamp>/calib_truth).
lam = p.ctdf.lambda;
dec = struct('mode', p.ctdf.gpiMode, 'hold', 1, 'lambda', lam, 'truth', [], 'w0', w0, ...
    'reg', containers.Map('KeyType', 'char', 'ValueType', 'any'), 'safeZ', 0, 'baseId', ref.id);
if needM1
    t0 = tic;
    dec.truth = TruthStore(ctx, C.W, lib, yrTrain, seeds(1), fullfile(R0.dir, 'calib_truth'));
    fDec = fullfile(R0.dir, 'decision.mat');
    if resume && isfile(fDec)
        L = load(fDec, 'decSaved');
        dec.mode = L.decSaved.mode;
        dec.hold = L.decSaved.hold;
        dec.lambda = L.decSaved.lambda;
        decTable = L.decSaved.table;
        lamTable = L.decSaved.lamTable;
        if isfield(L.decSaved, 'safeZ'), dec.safeZ = L.decSaved.safeZ; end
        if isfield(L.decSaved, 'zTable') && strncmpi(dec.mode, 'central', 7)
            % Select z conservatively from saved z-grid validation results (without reevaluating validation episodes).
            zT = L.decSaved.zTable;
            zNew = pickSafeZ(zT.safeZ, zT.score, getf(p.ctdf, 'safeZTol', 0.005));
            if zNew ~= dec.safeZ
                logMsg(R0.fid, 'Safe-improvement threshold reselected conservatively (largest z within %.1f%% of the best validation criterion): criterion %s, z changed from %g to %g.', ...
                    100 * getf(p.ctdf, 'safeZTol', 0.005), mat2str(zT.score', 4), dec.safeZ, zNew);
                dec.safeZ = zNew;
            end
        end
        logMsg(R0.fid, 'Decision rule (resumed from decision.mat): %s, hold %d days, lambda = %.3g, safe-improvement threshold z = %g.', dec.mode, ...
            dec.hold, dec.lambda, dec.safeZ);
    else
        specsV = makeEvalSpecs(p, yrVal, seeds(1), {'normal', 'drought'}, C.cNominal);
        epDec = fullfile(R0.dir, 'decision_episodes');
        modes = getf(p.ctdf, 'decisionModes', {p.ctdf.gpiMode});
        holds = getf(p.ctdf, 'holdGrid', 1);
        holds(holds <= 0) = C.Tl.H;
        holds = unique(holds, 'stable');
        % Selection criterion p.ctdf.selectCriterion: 'mean' (mean validation-episode cost) or 'worstRegime' (maximum scenario-mean cost ratio relative to M0,
        % i.e., match or improve upon the fixed policy in the worse of normal and drought conditions; robust selection, fixed before testing).
        crit = getf(p.ctdf, 'selectCriterion', 'mean');
        [~, T0v] = evalEpisodes(ctx, C.W, specsV, makeController('fixed', 'M0', w0), [], epDec);
        regs = unique(T0v.scenario, 'stable');
        base0 = cellfun(@(r) mean(T0v.cost(strcmp(T0v.scenario, r))), regs);
        scoreOf = @(T) decisionScore(T, regs, base0, crit);
        logMsg(R0.fid, 'Decision-rule selection criterion %s; M0 validation cost %s CNY (%s).', crit, mat2str(base0', 4), strjoin(regs', '、'));
        rowsD = {};
        for mi = 1:numel(modes)
            for hd = holds(:)'
                dk = dec;
                dk.mode = modes{mi};
                dk.hold = hd;
                dk.lambda = 0;
                ctrl = makeDecisionController(dk, sprintf('dec_%s_h%d_l0', modes{mi}, hd), models.M1{1}, lib, ...
                    struct('K', p.ctdf.K, 'key', 'M1_s1'));
                [~, T] = evalEpisodes(ctx, C.W, specsV, ctrl, [], epDec);
                rowsD(end + 1, :) = {modes{mi}, hd, mean(T.cost), mean(T.shedMWh), mean(T.eventF, 'omitnan'), ...
                    mean(T.decTime), scoreOf(T)}; %#ok<AGROW>
                logMsg(R0.fid, 'Decision-rule candidate: %s, hold %d days, lambda = 0: validation cost %.4g CNY, unserved energy %.4g MWh, event starvation %.3f, decision time %.2f s/day, criterion %.4f.', ...
                    modes{mi}, hd, rowsD{end, 3}, rowsD{end, 4}, rowsD{end, 5}, rowsD{end, 6}, rowsD{end, 7});
            end
        end
        decTable = cell2table(rowsD, 'VariableNames', {'mode', 'hold', 'cost', 'shedMWh', 'eventF', 'decTime', 'score'});
        [best, ib] = min(decTable.score);
        isDist = strcmpi(decTable.mode, 'distributed');
        pick = ib;
        if any(isDist)
            [bd, idd] = min(decTable.score(isDist));
            if bd <= (1 + getf(p.ctdf, 'distTol', 0)) * best
                fd = find(isDist);
                pick = fd(idd);
            end
        end
        dec.mode = decTable.mode{pick};
        dec.hold = decTable.hold(pick);
        grid = p.ctdf.lambdaGrid;
        vc = nan(size(grid));
        vs = nan(size(grid));
        for g = 1:numel(grid)
            if grid(g) == 0
                vc(g) = decTable.cost(pick);
                vs(g) = decTable.score(pick);
                continue;
            end
            dk = dec;
            dk.lambda = grid(g);
            ctrl = makeDecisionController(dk, sprintf('dec_%s_h%d_l%g', dec.mode, dec.hold, grid(g)), models.M1{1}, lib, ...
                struct('K', p.ctdf.K, 'key', 'M1_s1'));
            [~, T] = evalEpisodes(ctx, C.W, specsV, ctrl, [], epDec);
            vc(g) = mean(T.cost);
            vs(g) = scoreOf(T);
        end
        [~, bl] = min(vs);
        dec.lambda = grid(bl);
        lamTable = table(grid(:), vc(:), vs(:), 'VariableNames', {'lambda', 'cost', 'score'});
        % Safe-improvement threshold z (anchored to M0, centralized mode only): z = 0 is the configuration evaluated above; compare other values on the same validation episodes.
        zGrid = getf(p.ctdf, 'safeZGrid', 0);
        zc = nan(size(zGrid));
        zs = nan(size(zGrid));
        for g = 1:numel(zGrid)
            if zGrid(g) == 0 || ~strncmpi(dec.mode, 'central', 7)
                zc(g) = vc(bl);
                zs(g) = vs(bl);
                continue;
            end
            dk = dec;
            dk.safeZ = zGrid(g);
            ctrl = makeDecisionController(dk, sprintf('dec_%s_h%d_l%g_z%g', dec.mode, dec.hold, dec.lambda, zGrid(g)), ...
                models.M1{1}, lib, struct('K', p.ctdf.K, 'key', 'M1_s1'));
            [~, T] = evalEpisodes(ctx, C.W, specsV, ctrl, [], epDec);
            zc(g) = mean(T.cost);
            zs(g) = scoreOf(T);
        end
        % Conservative selection: choose the largest z whose validation criterion is within (1 + safeZTol) of the optimum (same idea as the design-point one-standard-error rule, favoring the fixed-policy anchor).
        dec.safeZ = pickSafeZ(zGrid, zs, getf(p.ctdf, 'safeZTol', 0.005));
        zTable = table(zGrid(:), zc(:), zs(:), 'VariableNames', {'safeZ', 'cost', 'score'});
        logMsg(R0.fid, 'Safe-improvement threshold: z grid %s, validation costs %s, criteria %s, selected z = %g.', mat2str(zGrid), mat2str(zc, 4), ...
            mat2str(zs, 4), dec.safeZ);
        decSaved = struct('mode', dec.mode, 'hold', dec.hold, 'lambda', dec.lambda, 'table', decTable, 'lamTable', lamTable, ...
            'safeZ', dec.safeZ, 'zTable', zTable);
        saveAtomic(fDec, struct('decSaved', decSaved));
        writetable(decTable, fullfile(R0.dir, 'decision_selection.csv'), 'Encoding', 'UTF-8');
        logMsg(R0.fid, 'Selected decision rule: %s, hold %d days; lambda grid %s, validation costs %s, criteria %s, selected lambda = %.3g; elapsed %.1f s.', ...
            dec.mode, dec.hold, mat2str(grid), mat2str(vc, 4), mat2str(vs, 4), dec.lambda, toc(t0));
    end
    lam = dec.lambda;
    results.decision = struct('mode', dec.mode, 'hold', dec.hold, 'lambda', dec.lambda, 'table', decTable, 'lamTable', lamTable, ...
        'safeZ', dec.safeZ);
    results.lambda = struct('grid', lamTable.lambda', 'valCost', lamTable.cost', 'lambda', lam);
end
C.decision = dec;

% ================= M2 stochastic MPC (validation tuning) =================
% Save MPC settings (including tuning results) to common/<timestamp>/mpc.mat; read directly on resumption (MPC tuning does not use per-episode caches).
mpc = [];
if needMPC
    fMpc = fullfile(R0.dir, 'mpc.mat');
    if resume && isfile(fMpc)
        L = load(fMpc, 'mpc');
        mpc = L.mpc;
        logMsg(R0.fid, 'M2 stochastic MPC settings (resumed from mpc.mat): S = %d, H_MPC = %d d.', mpc.S, mpc.Hm);
    else
        mpc = mpcSetup(ctx, C.W, yrTrain);
        if p.mpc.tune
            t0 = tic;
            best = inf;
            specs = makeEvalSpecs(p, yrVal, seeds(1), {'normal'}, C.cNominal);
            ivGrid = getf(p.mpc, 'tuneIronValue', getf(p.mpc, 'ironValueMult', 1));
            netGrid = getf(p.mpc, 'tuneTerminalNet', getf(p.mpc, 'terminalNet', false));
            for sS = p.mpc.tuneS
                for hf = p.mpc.tuneHorizon
                    for iv = ivGrid(:)'
                        for tn = logical(netGrid(:)')
                            mc = mpcSetup(ctx, C.W, yrTrain, struct('S', sS, 'horizonFactor', hf, 'ironValueMult', iv, ...
                                'terminalNet', tn));
                            [~, T] = evalEpisodes(ctx, C.W, specs, makeController('mpc', 'M2', mc));
                            logMsg(R0.fid, ['M2 validation-tuning candidate: S = %d, H_MPC = %d d, inventory-value multiplier %g, terminal logistics-cost deduction %d: ', ...
                                'mean cost %.4g CNY, unserved energy %.4g MWh, curtailment rate %.3f.'], sS, mc.Hm, iv, tn, mean(T.cost), ...
                                mean(T.shedMWh), mean(T.curRate));
                            if mean(T.cost) < best
                                best = mean(T.cost);
                                mpc = mc;
                            end
                        end
                    end
                end
            end
            logMsg(R0.fid, 'M2 validation tuning: S = %d, H_MPC = %d d, inventory-value multiplier %g, terminal logistics-cost deduction %d, elapsed %.1f s.', mpc.S, ...
                mpc.Hm, getf(mpc, 'ironValueMult', 1), getf(mpc, 'terminalNet', false), toc(t0));
        end
        saveAtomic(fMpc, struct('mpc', mpc));
    end
    results.mpc = struct('S', mpc.S, 'Hm', mpc.Hm);
end

% ================= Method factories =================
fac.M0 = @(s) makeController('fixed', 'M0', w0);
if needM1
    gF = models.M1{1}.gammaFinal;
    % All learning methods use the validation-selected decision rule (common random numbers; see "Decision-rule selection" and makeDecisionController).
    fac.M1 = @(s) makeDecisionController(dec, 'M1', models.M1{sIdx(s)}, lib, struct('K', p.ctdf.K, ...
        'key', sprintf('M1_s%d', s)));
    fac.M3 = @(s) makeDecisionController(dec, 'M3', models.M3{sIdx(s)}, lib, struct('K', p.exp.stepwiseK, ...
        'riskMode', 'stepwise', 'gammaEval', gF, 'Tcap', p.exp.stepwiseTcapCtrl, 'key', sprintf('M3_s%d', s)));
    fac.M4 = @(s) makeDecisionController(dec, 'M4', models.M4{sIdx(s)}, lib, struct('K', p.ctdf.K, ...
        'key', sprintf('M4_s%d', s)));
end
ctxByMethod = struct();
if ~isempty(mpc)
    fac.M2 = @(s) makeController('mpc', 'M2', mpc);
    if any(strcmp(requestedMethods, 'M2o'))
        % Perfect-foresight MPC (upper-bound comparator, used only to illustrate information value and the MPC model's own ceiling): same LP, one scenario,
        % with perfect-foresight forecasts (p.forecast.mode = 'oracle', affecting only this method's episodes); the first Hf days all use actual daily energy.
        mpcO = mpc;
        mpcO.S = 1;
        mpcO.Hf = max(1, min(mpc.Hm - 1, p.forecast.Hmax - 1));
        ctxO = ctx;
        ctxO.p.forecast.mode = 'oracle';
        fac.M2o = @(s) makeController('mpc', 'M2o', mpcO);
        ctxByMethod.M2o = ctxO;
    end
end

% ================= Decision-layer diagnostics (validation years only; opts.only = {'diagGPI'}) =================
if want('diagGPI')
    R = newRunDir(root, 'diagGPI', stamp, p, struct('common', R0.dir, 'lambda', lam));
    t0 = tic;
    dg = runDiagGPI(C, models.M1{1}, lib, w0, lam, yrVal, seeds(1), runCacheDir(R.dir, 'episodes', true));
    save(fullfile(R.dir, 'results.mat'), 'dg');
    writetable(dg.closedSummary, fullfile(R.dir, 'diag_closed_summary.csv'), 'Encoding', 'UTF-8');
    writetable(dg.closed, fullfile(R.dir, 'diag_closed_episodes.csv'), 'Encoding', 'UTF-8');
    writetable(dg.probe, fullfile(R.dir, 'diag_probe.csv'), 'Encoding', 'UTF-8');
    for v = 1:height(dg.closedSummary)
        r = dg.closedSummary(v, :);
        logMsg(R.fid, 'Diagnostic A %s: cost %.4g CNY, unserved energy %.4g MWh, event starvation %.3f, pF %.3f, curtailment rate %.3f, decision time %.2f s/day.', ...
            r.variant{1}, r.cost, r.shedMWh, r.eventF, r.pF, r.curRate, r.decTime);
    end
    ps = dg.probeSummary;
    logMsg(R.fid, ['Diagnostic B (%d states, %d candidates, M0 index %g): median Spearman correlation of Q rankings %.2f, between-candidate dispersion / sampling standard error %.2f, ', ...
        'fraction with M0 ranked first by value %.2f, median rank %g; median R range across candidates %.3f, median minimum R %.3f. Elapsed %.1f s.'], ...
        ps.nStates, ps.nCand, ps.iM0, ps.medianSpearman, ps.medianSNR, ps.fracM0Top1, ps.medianRankM0, ...
        ps.medianRrange, ps.medianRmin, toc(t0));
    fclose(R.fid);
    results.diagGPI = dg;
end
if want('diagGPI2')
    R = newRunDir(root, 'diagGPI2', stamp, p, struct('common', R0.dir, 'lambda', lam));
    t0 = tic;
    dg2 = runDiagGPI2(C, models.M1{1}, lib, ref, lam, yrVal, seeds(1), runCacheDir(R.dir, 'episodes', true));
    save(fullfile(R.dir, 'results.mat'), 'dg2');
    writetable(dg2.closedSummary, fullfile(R.dir, 'diag2_closed_summary.csv'), 'Encoding', 'UTF-8');
    writetable(dg2.probe, fullfile(R.dir, 'diag2_probe.csv'), 'Encoding', 'UTF-8');
    writetable(dg2.meanQ, fullfile(R.dir, 'diag2_meanQ.csv'), 'Encoding', 'UTF-8');
    for v = 1:height(dg2.closedSummary)
        r = dg2.closedSummary(v, :);
        logMsg(R.fid, 'Diagnostic A2 %s: cost %.4g CNY, unserved energy %.4g MWh, event starvation %.3f, pF %.3f, curtailment rate %.3f, decision time %.2f s/day.', ...
            r.variant{1}, r.cost, r.shedMWh, r.eventF, r.pF, r.curRate, r.decTime);
    end
    ps = dg2.probeSummary;
    logMsg(R.fid, ['Diagnostic B2 (%d states, %d candidates): median Spearman correlation of Q rankings under CRN %.2f, dispersion / standard error %.2f, median M0 rank %g; ', ...
        'Spearman correlation between mean Q and realized validation-year cost rankings %.2f, M0 rank by mean Q %g. Elapsed %.1f s.'], ps.nStates, ps.nCand, ...
        ps.medianSpearmanCRN, ps.medianSNRCRN, ps.medianRankM0, ps.spearmanMeanQvsTrue, ps.rankM0byMeanQ, toc(t0));
    fclose(R.fid);
    results.diagGPI2 = dg2;
end
if want('diagGPI3')
    R = newRunDir(root, 'diagGPI3', stamp, p, struct('common', R0.dir, 'lambda', lam));
    t0 = tic;
    dg3 = runDiagGPI3(C, models.M1{1}, lib, ref, lam, yrTrain, yrVal, seeds(1), runCacheDir(R.dir, 'episodes', true));
    save(fullfile(R.dir, 'results.mat'), 'dg3');
    writetable(dg3.closedSummary, fullfile(R.dir, 'diag3_closed_summary.csv'), 'Encoding', 'UTF-8');
    writetable(dg3.calib, fullfile(R.dir, 'diag3_calib.csv'), 'Encoding', 'UTF-8');
    for v = 1:height(dg3.closedSummary)
        r = dg3.closedSummary(v, :);
        logMsg(R.fid, 'Diagnostic 3 %s: cost %.4g CNY, unserved energy %.4g MWh, event starvation %.3f, pF %.3f, curtailment rate %.3f, decision time %.2f s/day.', ...
            r.variant{1}, r.cost, r.shedMWh, r.eventF, r.pF, r.curRate, r.decTime);
    end
    cs = dg3.calibSummary;
    logMsg(R.fid, ['Diagnostic 3 calibration (%d training-year states): Spearman correlation between empirical training- and validation-year rankings %.2f; pre-calibration mean model values vs empirical training-year rankings: ', ...
        'Spearman %.2f; M0 empirical training-year rank %g; value dispersion: empirical %.3g, model %.3g. Elapsed %.1f s.'], cs.nStates, ...
        cs.spearmanTrainVsVal, cs.spearmanQmodVsTrain, cs.rankM0Train, cs.scaleQtrue, cs.scaleQmod, toc(t0));
    fclose(R.fid);
    results.diagGPI3 = dg3;
end
if want('diagGPI4')
    R = newRunDir(root, 'diagGPI4', stamp, p, struct('common', R0.dir));
    t0 = tic;
    dg4 = runDiagGPI4(C, models.M1{1}, lib, ref, yrTrain, seeds(1), runCacheDir(fullfile(root, 'diagGPI3', stamp), 'episodes', true));
    save(fullfile(R.dir, 'results.mat'), 'dg4');
    writetable(dg4.components, fullfile(R.dir, 'diag4_components.csv'), 'Encoding', 'UTF-8');
    writetable(dg4.truth, fullfile(R.dir, 'diag4_truth.csv'), 'Encoding', 'UTF-8');
    writetable(dg4.model, fullfile(R.dir, 'diag4_model.csv'), 'Encoding', 'UTF-8');
    for k = 1:height(dg4.components)
        r = dg4.components(k, :);
        logMsg(R.fid, 'Diagnostic 4 %s: Spearman %.2f, dispersion ratio (model/empirical) %.2f, level ratio %.2f, fraction of empirical cost dispersion %.2f, empirical daily mean %.4g.', ...
            r.component{1}, r.spearman, r.spreadRatio, r.levelRatio, r.shareOfTrueSpread, r.trueDailyMean);
    end
    hr = dg4.headroom;
    logMsg(R.fid, 'Diagnostic 4 improvement potential: yearly hindsight-optimal candidate saves %.2f%% relative to M0 (M0 annual mean %.4g CNY, hindsight optimum %.4g CNY); fraction of years when M0 is optimal %.2f (%d years).', ...
        hr.savingPct, hr.M0mean, hr.oracleYearMean, hr.fracYearsM0Best, hr.nYears);
    logMsg(R.fid, 'Diagnostic 4 completed (%d training-year states), elapsed %.1f s.', dg4.nStates, toc(t0));
    fclose(R.fid);
    results.diagGPI4 = dg4;
end
if want('diagShed')
    R = newRunDir(root, 'diagShed', stamp, p, struct('common', R0.dir));
    t0 = tic;
    ds5 = runDiagShed(C, ref, [yrTrain(:); yrVal(:)]', seeds(1), runCacheDir(R.dir, 'episodes', true));
    save(fullfile(R.dir, 'results.mat'), 'ds5');
    writetable(ds5.byYear, fullfile(R.dir, 'diagShed_byYear.csv'), 'Encoding', 'UTF-8');
    q5 = ds5.summary;
    logMsg(R.fid, ['Unserved-energy sources (%d years): total retrofitted plant output %.0f MW, backup supply %.0f MW; mean annual load %.2f TWh, M0 mean annual unserved energy %.3f TWh ', ...
        '(%.2f%% of load); capacity lower bound accounts for %.1f%% of actual unserved energy; peak shortfall: mean %.0f MW, maximum %.0f MW; required plant energy %.2f TWh, surplus renewable energy %.2f TWh; elapsed %.1f s.'], ...
        q5.years, q5.plantPmaxMW, q5.backupPmaxMW, q5.meanLoadTWh, q5.meanShedM0TWh, q5.shedShareOfLoadPct, ...
        q5.capShedShareOfShedPct, q5.meanPeakDeficitMW, q5.maxPeakDeficitMW, q5.mustTWh, q5.surplusTWh, toc(t0));
    s5 = ds5.split;
    logMsg(R.fid, ['Unserved-energy decomposition: share occurring on plant iron-shortage days %.1f%%, energy attributable to iron shortage %.1f%%; mean annual unserved-load days %.1f, including %.1f without iron shortage; ', ...
        'unserved energy as a share of required plant energy on unserved-load days %.1f%%; share of unserved energy on days with zero required plant energy %.1f%%.'], s5.shedOnIronShortDaysPct, ...
        s5.ironAttributablePct, s5.shedDaysPerYear, s5.shedDaysWithoutIronShortPerYear, s5.shedToMustOnShedDaysPct, ...
        s5.shedOnZeroMustDaysPct);
    fclose(R.fid);
    results.diagShed = ds5;
end
if want('diagMPC')
    % Improvement-potential check: compare stochastic MPC (unrestricted by the policy library) with M0 on validation years × normal conditions × nominal mass.
    R = newRunDir(root, 'diagMPC', stamp, p, struct('common', R0.dir));
    t0 = tic;
    specsV = makeEvalSpecs(p, yrVal, seeds(1), {'normal'}, C.cNominal);
    epD = runCacheDir(R.dir, 'episodes', true);
    [~, T0] = evalEpisodes(ctx, C.W, specsV, makeController('fixed', 'M0', w0), [], epD);
    [~, T2] = evalEpisodes(ctx, C.W, specsV, makeController('mpc', 'M2', mpc), [], epD);
    vm = {'cost', 'shedMWh', 'eventF', 'pF', 'curRate'};
    for v = {'M0', 'M2'}
        if strcmp(v{1}, 'M0'), Tm = T0; else, Tm = T2; end
        logMsg(R.fid, 'Improvement-potential check %s: cost %.4g CNY, unserved energy %.4g MWh, event starvation %.3f, pF %.3f, curtailment rate %.3f.', v{1}, ...
            mean(Tm.(vm{1})), mean(Tm.(vm{2})), mean(Tm.(vm{3}), 'omitnan'), mean(Tm.(vm{4})), mean(Tm.(vm{5})));
    end
    logMsg(R.fid, 'Improvement-potential checks completed (MPC: S = %d, H = %d d), elapsed %.1f min.', mpc.S, mpc.Hm, toc(t0) / 60);
    T0.variant = repmat({'M0'}, height(T0), 1);
    T2.variant = repmat({'M2'}, height(T2), 1);
    writetable([T0; T2], fullfile(R.dir, 'diagMPC_episodes.csv'), 'Encoding', 'UTF-8');
    fclose(R.fid);
    results.diagMPC = struct('M0', T0, 'M2', T2);
end
if want('diagMass')
    R = newRunDir(root, 'diagMass', stamp, p, struct('common', R0.dir));
    t0 = tic;
    dm = runDiagMass(C, ref, yrVal, seeds(1), getf(opts, 'massPMult', []), getf(opts, 'massC', []));
    save(fullfile(R.dir, 'results.mat'), 'dm');
    writetable(dm.share, fullfile(R.dir, 'diagMass_share.csv'), 'Encoding', 'UTF-8', 'WriteRowNames', true);
    sm = dm.summary;
    logMsg(R.fid, ['Mass distribution (%d years, %d unserved-load days): total mass %.0f kt; reduction capacity %.0f t/d, actual reduction: mean %.0f t/d, unserved-load days %.0f t/d; ', ...
        'mean flux %.0f t/d, delta^D %.0f t/d; silo capacity: plants %.0f kt, hubs %.0f kt, reduction stations %.0f kt; elapsed %.1f s.'], sm.years, sm.shedDays, ...
        sm.totalKt, sm.rhoMaxSumTpd, sm.rhoActualMeanTpd, sm.rhoActualOnShedDaysTpd, sm.PhiTpd, sm.deltaDTpd, ...
        sm.plantCapFeKt, sm.hubCapFeKt, sm.stationCapFeKt, toc(t0));
    logMsg(R.fid, '  Reference policy: %s; power multiplier %s, circulating mass %s t.', dm.refName, mat2str(getf(opts, 'massPMult', 1)), mat2str(getf(opts, 'massC', C.cNominal)));
    nmR = dm.share.Properties.RowNames;
    for k = 1:numel(nmR)
        logMsg(R.fid, '  %s: all days %.1f%%, unserved-load days %.1f%%, 3 days before unserved load %.1f%%, mean %.0f kt.', nmR{k}, ...
            100 * dm.share.allDays(k), 100 * dm.share.shedDays(k), 100 * dm.share.pre3Days(k), dm.share.meanKt(k));
    end
    fclose(R.fid);
    results.diagMass = dm;
end
if want('diagSizing')
    R = newRunDir(root, 'diagSizing', stamp, p, struct('common', R0.dir));
    t0 = tic;
    dz = runDiagSizing(C, yrVal, seeds(1), getf(opts, 'sizingMults', [1, 1.5, 2, 3]), fullfile(R.dir, 'episodes'), ...
        getf(opts, 'sizingCs', []));
    save(fullfile(R.dir, 'results.mat'), 'dz');
    writetable(dz.table, fullfile(R.dir, 'diagSizing.csv'), 'Encoding', 'UTF-8');
    for k = 1:height(dz.table)
        r = dz.table(k, :);
        logMsg(R.fid, ['Reduction power ×%g (%.0f MW, %.0f t/d), circulating mass %.0f kt: best-candidate cost %.4g CNY, unserved energy %.4g MWh, event starvation %.3f, pF %.3f, ', ...
            'curtailment rate %.3f, rust blockage %.4g MWh; all-candidate mean cost %.4g CNY, unserved energy %.4g MWh.'], r.mult, r.pRedMW, r.rhoMaxTpd, r.cKt, ...
            r.bestCost, r.bestShedMWh, r.bestEventF, r.bestPF, r.bestCurRate, r.bestRustBlockMWh, r.meanCost, r.meanShedMWh);
    end
    logMsg(R.fid, 'Reduction-power scale scan completed, elapsed %.1f min.', toc(t0) / 60);
    fclose(R.fid);
    results.diagSizing = dz;
end
if all(ismember(lower(only), {'diaggpi', 'diaggpi2', 'diaggpi3', 'diaggpi4', 'diagshed', 'diagmpc', 'diagmass', 'diagsizing'}))
    fclose(R0.fid);
    return;                                      % Diagnostics-only runs do not overwrite results_all.mat or table exports.
end
mk = @(names) struct('name', names, 'factory', cellfun(@(n) fac.(n), names, 'UniformOutput', false));

% ================= E2 critical circulating-mass scan =================
% When resuming, read results directly (loadDone) for experiment blocks with results.mat; do not recompute or replot. Completed E1/E2/E3/E5 evaluation episodes
% are cached in the experiment's episodes/ directory; completed E6 variants in variants/ (runCacheDir; clear same-name old directories first for non-resumed runs).
if want('E2')
    [done, e2] = loadDone(resume, root, 'E2', stamp, 'e2', R0.fid);
    if ~done
        R = newRunDir(root, 'E2', stamp, p, struct('common', R0.dir, 'seeds', seeds));
        t0 = tic;
        names2 = intersect(p.exp.e2Methods, fieldnames(fac), 'stable');
        ex2 = [];
        if isfield(p.exp, 'e2Extra') && ~isempty(p.exp.e2Extra)
            for q = 1:numel(p.exp.e2Extra)
                if isfield(fac, p.exp.e2Extra(q).name)
                    ex2 = [ex2, struct('name', p.exp.e2Extra(q).name, 'factory', fac.(p.exp.e2Extra(q).name), ...
                        'cList', p.exp.e2Extra(q).c)]; %#ok<AGROW>
                end
            end
        end
        e2 = runE2CriticalMass(C, mk(names2), yrTest, seeds, runCacheDir(R.dir, 'episodes', resume), ex2);
        for m = 1:height(e2.designOpt)
            d2 = e2.designOpt(m, :);
            logMsg(R.fid, 'E2 %s optimal configuration (operating cost + circulating-iron financing cost): mass %.0f kt, annualized %.4g CNY (operating %.4g, iron financing %.4g).', ...
                d2.method{1}, d2.cOpt / 1e3, d2.totalAnnual, d2.opAnnual, d2.ironCapitalAnnual);
        end
        if ~isempty(e2.extra.paired)
            for m = 1:height(e2.extra.paired)
                q2 = e2.extra.paired(m, :);
                logMsg(R.fid, 'E2 %s vs %s (mass %.0f kt, %d pairs): cost %.4g vs %.4g CNY, difference %+.2f%%, paired t-test p = %.3g.', ...
                    q2.method{1}, q2.ref{1}, q2.c / 1e3, q2.n, q2.cost, q2.refCost, 100 * q2.dRel, q2.pValue);
            end
            writetable(e2.extra.paired, fullfile(R.dir, 'E2_extra_paired.csv'), 'Encoding', 'UTF-8');
        end
        writetable(e2.designOpt, fullfile(R.dir, 'E2_designOpt.csv'), 'Encoding', 'UTF-8');
        for m = 1:numel(e2.knee)
            k = e2.knee(m);
            logMsg(R.fid, 'E2 %s: breakpoint (two-segment linear) %.0f t [%.0f, %.0f], (maximum curvature) %.0f t [%.0f, %.0f]; deviations from the geometric-tail estimate %.1f%% / %.1f%%.', ...
                k.method, k.twoSeg, k.twoSegCI(1), k.twoSegCI(2), k.curv, k.curvCI(1), k.curvCI(2), 100 * k.devTwoSeg, ...
                100 * k.devCurv);
        end
        for m = 1:numel(e2.local)
            logMsg(R.fid, 'E2 %s: at c >= M_crit, %d local starvation events, %d negative local rust margins, %d local rust blockages (%d episodes).', ...
                e2.local(m).method, e2.local(m).localFe, e2.local(m).localOx, e2.local(m).localRB, e2.local(m).episodes);
        end
        save(fullfile(R.dir, 'results.mat'), 'e2');
        writetable(e2.summary, fullfile(R.dir, 'E2_summary.csv'), 'Encoding', 'UTF-8');
        F05_criticalRidges(e2, S, fullfile(R.dir, 'F05_criticalMass'));
        logMsg(R.fid, 'E2 completed, elapsed %.1f s.', toc(t0));
        fclose(R.fid);
    end
    results.e2 = e2;
end

% ================= E3 normal and extreme-condition comparisons =================
if want('E3')
    [done, e3] = loadDone(resume, root, 'E3', stamp, 'e3', R0.fid);
    if ~done
        R = newRunDir(root, 'E3', stamp, p, struct('common', R0.dir, 'seeds', seeds, 'lambda', lam));
        t0 = tic;
        names = intersect(p.exp.e3Methods, fieldnames(fac), 'stable');
        m3 = mk(names);
        [m3.ctx] = deal([]);
        for m = 1:numel(m3)
            if isfield(ctxByMethod, m3(m).name)
                m3(m).ctx = ctxByMethod.(m3(m).name);
            end
            m3(m).seeds = seeds;
            if isfield(p.exp.e3MethodSeeds, m3(m).name)
                m3(m).seeds = intersect(seeds, p.exp.e3MethodSeeds.(m3(m).name), 'stable');
            end
        end
        e3 = runE3Comparison(C, m3, yrTest, seeds, runCacheDir(R.dir, 'episodes', resume));
        save(fullfile(R.dir, 'results.mat'), 'e3');
        writetable(e3.summary, fullfile(R.dir, 'E3_summary.csv'), 'Encoding', 'UTF-8');
        writetable(e3.paired, fullfile(R.dir, 'E3_paired.csv'), 'Encoding', 'UTF-8');
        writetable(e3.episodes,fullfile(R.dir,'E3_episodes.csv'),'Encoding','UTF-8');
        F07_parallelMetrics(e3, S, fullfile(R.dir, 'F07_parallelMetrics'));
        F08_dailyCostBox(e3, S, fullfile(R.dir, 'F08_dailyCost'));
        F09_droughtWaterfall(e3, p, S, fullfile(R.dir, 'F09_droughtWaterfall'));
        F13_policyHexbin(e3, S, fullfile(R.dir, 'F13_policyResponse'));
        F16_corrMatrix(e3, S, fullfile(R.dir, 'F16_corrMatrix'));
        F01_corridorMap(flowsByYear(e3, yrTest), p, S, fullfile(R.dir, 'F01_corridorMap'));
        logMsg(R.fid, 'E3 completed (methods %s), elapsed %.1f s.', strjoin(names, '、'), toc(t0));
        fclose(R.fid);
    end
    results.e3 = e3;
end

% ================= E4 long-horizon prediction accuracy =================
if want('E4')
    [done, e4] = loadDone(resume, root, 'E4', stamp, 'e4', R0.fid);
    if ~done
        R = newRunDir(root, 'E4', stamp, p, struct('common', R0.dir, 'seeds', seeds));
        t0 = tic;
        tabs = cell(1, numel(seeds));
        rawTabs = cell(1,numel(seeds));
        for si = 1:numel(seeds)
            e4s = runE4Horizon(C, gtTest, struct('M1', models.M1{si}, 'M3', models.M3{si}, 'M4', models.M4{si}), ...
                seeds(si));
            e4s.table.Seed = repmat(seeds(si), height(e4s.table), 1);
            tabs{si} = e4s.table;
            rawTabs{si}=e4s.raw;
            if si == 1
                e4 = e4s;
            end
        end
        e4.allSeeds = vertcat(tabs{:});
        e4.raw=vertcat(rawTabs{:});
        [e4.table,e4.metadata]=summarizePredictionAccuracy(e4.raw);
        save(fullfile(R.dir, 'results.mat'), 'e4');
        writetable(e4.table, fullfile(R.dir, 'E4_table.csv'), 'Encoding', 'UTF-8');
        writetable(e4.allSeeds,fullfile(R.dir,'E4_per_seed.csv'),'Encoding','UTF-8');
        writetable(e4.raw,fullfile(R.dir,'E4_per_state.csv'),'Encoding','UTF-8');
        F10_horizonBubbles(e4, S, fullfile(R.dir, 'F10_horizonAccuracy'));
        for q = 1:height(e4.table)
            t4 = e4.table(q, :);
            rk = NaN;
            if ismember('RiskErr', t4.Properties.VariableNames), rk = t4.RiskErr; end
            logMsg(R.fid, 'E4 %s gamma = %.2f: distribution distance %.3f [%.3f, %.3f], value error %.3f, conservation error %.2e, samples with negative inventory %.1f%%, starvation-probability error %.3f.', ...
                t4.Method{1}, t4.gamma, t4.W1, t4.W1lo, t4.W1hi, t4.ValueErr, t4.ConsErr, 100 * t4.NegFrac, rk);
        end
        logMsg(R.fid, 'E4 completed, elapsed %.1f s (Fig. F10 aggregates states and seeds within weather years, then computes intervals across years).', toc(t0));
        fclose(R.fid);
    end
    results.e4 = e4;
end

% ================= E5 component contributions =================
if want('E5')
    [done, e5] = loadDone(resume, root, 'E5', stamp, 'e5', R0.fid);
    if ~done
        R = newRunDir(root, 'E5', stamp, p, struct('common', R0.dir, 'seeds', seeds, 'lambda', lam));
        t0 = tic;
        abl = struct('name', {'full', 'noNull', 'noTerminal', 'gauss', 'noCurr'}, ...
            'label', {'CTDF-WM', '速度投影', '终端投影（训练相同，仅推理不同）', 'Dirichlet 源', '时域课程'}, ...
            'factory', {@(s) setLam(models.M1{sIdx(s)}, lam), @(s) setLam(models.noNull{sIdx(s)}, lam), ...
            @(s) setLam(models.M1{sIdx(s)}, lam), @(s) setLam(models.gauss{sIdx(s)}, lam), ...
            @(s) setLam(models.noCurr{sIdx(s)}, lam)}, ...
            'terminalProj', {[], [], false, [], []});
        e5 = runE5Elements(C, gtTest, abl, lib, yrTest, ablSeeds, runCacheDir(R.dir, 'episodes', resume));
        save(fullfile(R.dir, 'results.mat'), 'e5');
        writetable(e5.raw, fullfile(R.dir, 'E5_raw.csv'), 'Encoding', 'UTF-8');
        writetable(e5.predictionRaw,fullfile(R.dir,'E5_prediction_per_state.csv'),'Encoding','UTF-8');
        F11_elementGain(e5, S, fullfile(R.dir, 'F11_elements'));
        logMsg(R.fid, 'E5 completed, elapsed %.1f s.', toc(t0));
        fclose(R.fid);
    end
    results.e5 = e5;
end

% ================= Conservation and model-property checks (Supplementary Table 4) =================
if want('checks')
    [done, vp] = loadDone(resume, root, 'checks', stamp, 'vp', R0.fid);
    if ~done
        R = newRunDir(root, 'checks', stamp, p, struct('common', R0.dir));
        t0 = tic;
        vp = checkModelProperties(models.M1{1}, ctx, lib, ds, gtTest, th);
        save(fullfile(R.dir, 'results.mat'), 'vp');
        ps = vp.table.Pass;
        if iscell(ps)
            nFail = nnz(cellfun(@(v) isequal(v, false), ps));
            nUnknown = nnz(cellfun(@(v) isnumeric(v) && isscalar(v) && isnan(v), ps));
        else
            nFail = nnz(ps == 0);
            nUnknown = nnz(isnan(ps));
        end
        logMsg(R.fid, 'Supplementary Table 4 checks completed, elapsed %.1f s; failed items %d, unevaluated items %d.', toc(t0), nFail, nUnknown);
        fclose(R.fid);
    end
    results.vp = vp;
end

% ================= E1 retrofit versus retirement =================
if want('E1')
    [done, e1] = loadDone(resume, root, 'E1', stamp, 'e1', R0.fid);
    if ~done
        R = newRunDir(root, 'E1', stamp, p, struct('common', R0.dir, 'seeds', seeds, 'method', p.exp.e1Method));
        t0 = tic;
        if ~isfield(fac, p.exp.e1Method)
            error('runExperiments:e1Method', 'The method %s specified for E1 is unavailable.', p.exp.e1Method);
        end
        o1 = struct('epDir', runCacheDir(R.dir, 'episodes', resume), 'altType', true);
        if isfield(results, 'e2') && ~isempty(results.e2)
            o1.e2 = results.e2;                      % Reliability—retained-value curves (E2 mass points)
        end
        e1 = runE1Retirement(C, fac.(p.exp.e1Method), yrTest, seeds, o1);
        save(fullfile(R.dir, 'results.mat'), 'e1');
        writetable(e1.res.costs, fullfile(R.dir, 'E1_costs.csv'), 'Encoding', 'UTF-8');
        F17_retireHeatmap(e1, S, fullfile(R.dir, 'F17_retirement'));
        logMsg(R.fid, 'E1 (%s): replacement power %.0f MW, retained asset value %.3f × 10^8 CNY (capacity %.3f, energy %.3f), curtailment rate %.2f%% → %.2f%%, matched = %d; elapsed %.1f s.', ...
            p.exp.e1Method, e1.res.P, e1.res.RV / 1e8, e1.res.capValue / 1e8, e1.res.enValue / 1e8, ...
            100 * e1.res.curRateRet, 100 * e1.res.curRateRetro, e1.res.matched, toc(t0));
        logMsg(R.fid, 'E1 accounting horizons: common horizon %.0f years, %.3f × 10^8 CNY; plant remaining-life horizon %.3f × 10^8 CNY.', ...
            e1.res.detail.Nrem, e1.res.RV / 1e8, e1.res.RVplant / 1e8);
        if isfield(e1, 'resAlts')
            for k = 1:numel(e1.resAlts)
                ra = e1.resAlts{k};
                logMsg(R.fid, 'E1 replacement option %s: replacement power %.0f MW, retained asset value %.3f × 10^8 CNY, matched = %d.', ...
                    ra.type, ra.P, ra.RV / 1e8, ra.matched);
            end
        end
        if isfield(e1, 'acct')
            logE1Comprehensive(R.fid, e1.acct, R.dir);
        end
        if isfield(e1, 'resForesight')
            rf = e1.resForesight;
            logMsg(R.fid, ['E1 replacement with limited foresight (rolling %g days, stored-energy value %.2f × backup fuel and carbon cost, selected within the evaluation period): replacement power %.0f MW ', ...
                '(perfect foresight %.0f MW), retained asset value %.3f × 10^8 CNY (perfect foresight %.3f × 10^8 CNY), matched = %d.'], rf.foresight.days, ...
                rf.foresight.vMult, rf.P, e1.res.P, rf.RV / 1e8, e1.res.RV / 1e8, rf.matched);
            if isfield(e1, 'acctForesight')
                logMsg(R.fid, 'E1 comprehensive accounting under limited foresight follows (same accounting conventions as above).');
                logE1Comprehensive(R.fid, e1.acctForesight, []);
            end
        end
        if isfield(e1, 'curve') && ~isempty(e1.curve)
            writetable(e1.curve, fullfile(R.dir, 'E1_reliability_curve.csv'), 'Encoding', 'UTF-8');
            for q = 1:height(e1.curve)
                cq = e1.curve(q, :);
                logMsg(R.fid, ['E1 reliability curve: mass %.0f kt, retrofit unserved load %.3f%%, replacement power %.0f MW, retained asset value %.2f × 10^8 CNY ', ...
                    '(core %.2f, core + design 2030 %.2f, all 2030 %.2f), matched = %d.'], cq.c / 1e3, 100 * cq.eueShare, ...
                    cq.Prep, cq.RV / 1e8, cq.RVcore / 1e8, cq.RVdesign2030 / 1e8, cq.RVall2030 / 1e8, cq.matched);
            end
            F24_reliabilityValue(e1, S, fullfile(R.dir, 'F24_reliabilityValue'));
        end
        fclose(R.fid);
    end
    results.e1 = e1;
end

% ================= E6 sensitivity =================
if want('E6')
    [done, e6] = loadDone(resume, root, 'E6', stamp, 'e6', R0.fid);
    if ~done
        R = newRunDir(root, 'E6', stamp, p, struct('common', R0.dir, 'seeds', seeds, 'refId', ref.id));
        t0 = tic;
        e6 = runE6Sensitivity(p, C.W, ref.id, yrTest, seeds, runCacheDir(R.dir, 'variants', resume));
        save(fullfile(R.dir, 'results.mat'), 'e6');
        writetable(e6.tornado, fullfile(R.dir, 'E6_tornado.csv'), 'Encoding', 'UTF-8');
        F12_sensSurface(e6, S, fullfile(R.dir, 'F12_sensSurface'));
        F14_breakeven(e6, p, S, fullfile(R.dir, 'F14_breakeven'));
        F18_tornadoHeatmap(e6, S, fullfile(R.dir, 'F18_tornado'));
        logMsg(R.fid, 'E6 completed: break-even distance: rail %.0f km, waterway %.0f km; elapsed %.1f s.', e6.breakeven.dRail, ...
            e6.breakeven.dWater, toc(t0));
        if isfield(e6.breakeven, 'firm')
            bf = e6.breakeven.firm;
            logMsg(R.fid, ['E6 seasonal firm-supply accounting (UHV investment recovery based on %g annual utilization hours, equivalent %.3f CNY/kWh; rust-return tariff multiplier %.2f): ', ...
                'break-even distance: rail %.0f km, waterway %.0f km; at %s annual line-utilization hours: rail %s km, waterway %s km.'], bf.uhvHours, bf.uhv, ...
                bf.backhaulFrac, bf.dRail, bf.dWater, mat2str(bf.hours), mat2str(round(bf.dRailH)), mat2str(round(bf.dWaterH)));
        end
        fclose(R.fid);
    end
    results.e6 = e6;
end

% ================= E7 scaling and learning diagnostics =================
if want('E7')
    [done, e7] = loadDone(resume, root, 'E7', stamp, 'e7', R0.fid);
    if ~done
        R = newRunDir(root, 'E7', stamp, p, struct('common', R0.dir));
        t0 = tic;
        pE7 = p;
        pE7.ctdf.chosenMode = dec.mode;          % Use the validation-selected decision mode for timing.
        e7 = runE7Scaling(pE7, p.seed + 7);
        save(fullfile(R.dir, 'results.mat'), 'e7');
        writetable(e7.table, fullfile(R.dir, 'E7_scaling.csv'), 'Encoding', 'UTF-8');
        writetable(e7.repetitions,fullfile(R.dir,'E7_repetitions.csv'),'Encoding','UTF-8');
        F19_scaling(e7, S, fullfile(R.dir, 'F19_scaling'));
        if needM1
            F15_gradVarSurface(models.M1{1}, S, fullfile(R.dir, 'F15_learningDiag'));
        end
        logMsg(R.fid, 'E7 completed, elapsed %.1f s.', toc(t0));
        fclose(R.fid);
    end
    results.e7 = e7;
end

% ================= Weather-data figures F02—F04 =================
if want('figW')
    R = newRunDir(root, 'figW', stamp, p, struct('common', R0.dir));
    mh = [];
    if isfield(p.weather, 'era5') && strcmpi(p.weather.source, 'csv')
        fr = fullfile(p.weather.era5.dataDir, 'fit_report.mat');
        if isfile(fr)
            Lr = load(fr, 'rep');
            if isfield(Lr.rep, 'monthHourW')
                mh = Lr.rep.monthHourW;
            end
        end
    end
    F02_resourceSurface(mh, C.W, p, S, fullfile(R.dir, 'F02_windSurface'));
    F03_yearRidges(C.W, p, S, fullfile(R.dir, 'F03_yearRidges'));
    F04_reLoadJoint(C.W, p, S, fullfile(R.dir, 'F04_reLoadJoint'));
    logMsg(R.fid, 'Weather-data figures F02–F04 completed.');
    fclose(R.fid);
end

% ================= F20 (state-vector schematic), F06 (test-year SOC and node margins) =================
if want('fig02') || want('fig03')
    R = newRunDir(root, 'figs', stamp, p, struct('common', R0.dir));
    if want('fig02')
        seg = buildSegment(C.W(yrTest(1)), 1, 3, p);
        env = IronRustEnv(ctx);
        env.reset(p.seed, C.cNominal, p.exp.initSOC, struct('seg', seg));
        x0 = env.x;
        env.step(policyAct(env.getObs(), w0, ctx));
        F20_stateVector(ctx, x0, env.x, S, fullfile(R.dir, 'F20_stateVector'));
    end
    if want('fig03')
        nm = p.exp.e1Method;
        if ~isfield(fac, nm)
            nm = 'M0';
        end
        sp = makeEvalSpecs(p, yrTest(1), seeds(1), {'normal'}, C.cNominal, struct('keepTrace', true));
        ep = runEpisode(ctx, C.W, sp, fac.(nm)(seeds(1)));
        yrLab = sprintf('测试年（第 %d 年）', yrTest(1));
        if isfield(p.weather, 'era5') && strcmpi(p.weather.source, 'csv')
            yrLab = sprintf('%d 年', p.weather.era5.years(yrTest(1)));
        end
        F06_socHeatmap(ep.trace, p, S, fullfile(R.dir, 'F06_socHeatmap'), yrLab);
    end
    fclose(R.fid);
end

% ================= Table export =================
Rt = newRunDir(root, 'tables', stamp, p, struct('common', R0.dir));
files = exportTables(results, p, Rt.dir);
logMsg(Rt.fid, 'Exported %d table files.', numel(files));
fclose(Rt.fid);
logMsg(R0.fid, 'All experiments completed, total elapsed %.1f min.', toc(tAll) / 60);
fclose(R0.fid);
save(fullfile(R0.dir, 'results_all.mat'), 'results', '-v7.3');
end

function m = setLam(m, lam)
m.cfg.lambda = lam;
end

function fl = flowsByYear(e3, years)
% Annual route freight for F01: proposed method (first method if M1 absent), normal conditions, averaged over seeds for each test year; mean daily dispatch × 365 (t/year).
fl = [];
if ~isfield(e3, 'daily') || isempty(e3.daily)
    return;
end
D = e3.daily(strcmp({e3.daily.scenario}, 'normal'));
ms = unique({D.method}, 'stable');
main = 'M1';
if ~any(strcmp(ms, main))
    main = ms{1};
end
D = D(strcmp({D.method}, main));
F = zeros(numel(D(1).flow), numel(years));
for k = 1:numel(years)
    s = [D.year] == years(k);
    if any(s)
        F(:, k) = mean([D(s).flow], 2) * 365;
    end
end
fl = struct('F', F, 'years', years, 'method', main);
end

function m = trainNamed(nm, ds, nrm, ctx, lib, cfg, s, gtVal, verbose, ckptFile)
% Train learning models by name (M1, M3, M4, and E5 single-component ablations); settings in Supplementary Note 5; ckptFile is the checkpoint file for resuming training.
switch nm
    case 'M1'
        m = trainCTDF(ds, nrm, ctx, lib, cfg, struct('seed', s, 'tag', 'M1', 'gtVal', gtVal, 'verbose', verbose, ...
            'ckptFile', ckptFile));
    case 'M3'
        m = stepwiseWM(ds, nrm, ctx, lib, cfg, struct('seed', s, 'verbose', verbose, 'ckptFile', ckptFile));
    case 'M4'
        cfg.sourceType = 'gaussian';
        cfg.useNullSpaceProj = false;
        cfg.useTerminalProj = false;
        m = trainCTDF(ds, nrm, ctx, lib, cfg, struct('seed', s, 'tag', 'M4', 'gtVal', gtVal, 'verbose', verbose, ...
            'ckptFile', ckptFile));
    case 'noNull'
        cfg.useNullSpaceProj = false;
        m = trainCTDF(ds, nrm, ctx, lib, cfg, struct('seed', s, 'tag', 'E5-noNull', 'verbose', verbose, ...
            'ckptFile', ckptFile));
    case 'gauss'
        cfg.sourceType = 'gaussian';
        m = trainCTDF(ds, nrm, ctx, lib, cfg, struct('seed', s, 'tag', 'E5-gauss', 'verbose', verbose, ...
            'ckptFile', ckptFile));
    case 'noCurr'
        cfg.useGammaCurriculum = false;
        m = trainCTDF(ds, nrm, ctx, lib, cfg, struct('seed', s, 'tag', 'E5-noCurr', 'verbose', verbose, ...
            'ckptFile', ckptFile));
    otherwise
        error('runExperiments:model', 'Unknown model %s.', nm);
end
end

function m = refreshDecisionCfg(m, c)
% Decision-time settings (λ, K, GPI mode, ϑ, GPU) do not affect training; apply current parameters after loading cached models.
f = {'lambda', 'lambdaGrid', 'K', 'gpiMode', 'varthetaDays', 'useGPU'};
for k = 1:numel(f)
    if isfield(c, f{k})
        m.cfg.(f{k}) = c.(f{k});
    end
end
end

function fp = modelFingerprint(p)
% All parameters affecting datasets, ground-truth samples, and training results (remove fields affecting only evaluation, plotting, and economic accounting; checkpoint/resume settings
% ckptEvery and blockEpisodes do not affect results and are also removed, leaving existing cache fingerprints unchanged).
fp = rmfield(p, intersect(fieldnames(p), {'exp', 'plot', 'mpc', 'retire', 'caseName'}));
fp.ctdf = rmfield(fp.ctdf, intersect(fieldnames(fp.ctdf), {'lambda', 'lambdaGrid', 'K', 'gpiMode', 'varthetaDays', ...
    'useGPU', 'ckptEvery'}));
fp.data = rmfield(fp.data, intersect(fieldnames(fp.data), {'useParfor', 'chunkCols', 'blockEpisodes'}));
fp.plant = rmfield(fp.plant, intersect(fieldnames(fp.plant), {'remainLife', 'newCapex', 'retrofitFrac', 'bookValueFrac'}));
fp.station = rmfield(fp.station, intersect(fieldnames(fp.station), {'capexRedPerKwFe', 'capexElPerKw', 'life'}));
fp.transport = rmfield(fp.transport, intersect(fieldnames(fp.transport), {'uhvCostPerKwh', 'uhvCostPer1000km'}));
fp.source = sourceFingerprint(fileparts(fileparts(mfilename('fullpath'))),p);
fp.expSeeds = p.exp.seeds;
% The path-risk reference depends on smoothing even though network fitting does not.
fp.expGTRisk = struct('schemaVersion',3,'varthetaDays',p.ctdf.varthetaDays);
fp.expGT = [p.exp.gtStates, p.exp.gtValStates, p.exp.gtR, p.exp.gtSamples, p.exp.gtTcap, p.exp.exactW1Max, ...
    p.exp.warmup, p.exp.evalDays, p.exp.initSOC];
end

function [dirOut, hit] = locateCache(cacheRoot, fp, stamp)
% Find a matching-fingerprint cache directory under cacheRoot (newest first); if none exists, create one and save the fingerprint.
if ~exist(cacheRoot, 'dir')
    mkdir(cacheRoot);
end
d = dir(cacheRoot);
d = d([d.isdir] & ~ismember({d.name}, {'.', '..'}));
[~, ord] = sort([d.datenum], 'descend');
for k = ord(:)'
    f = fullfile(cacheRoot, d(k).name, 'fingerprint.mat');
    if isfile(f)
        L = load(f, 'fp');
        if isequaln(L.fp, fp)
            dirOut = fullfile(cacheRoot, d(k).name);
            hit = true;
            return;
        end
    end
end
for k = ord(:)'
    f = fullfile(cacheRoot, d(k).name, 'fingerprint.mat');
    if isfile(f)
        L = load(f, 'fp');
        if isfield(L.fp, 'source') && isfield(fp, 'source') && ...
                isequaln(rmfield(L.fp, 'source'), rmfield(fp, 'source')) && trainingSourceMatches(L.fp.source, fp.source)
            dirOut = fullfile(cacheRoot, d(k).name);
            hit = true;
            fprintf('Model cache: evaluation or plotting code changed, while training code and parameters are unchanged; reusing %s.\n', dirOut);
            return;
        end
    end
end
dirOut = fullfile(cacheRoot, stamp);
if isfolder(dirOut) || isfile(dirOut)
    error('runExperiments:cacheCollision', ...
        'Unmatched cache directory %s already exists; refusing to relabel old artifacts. Use a new run stamp.',dirOut);
end
mkdir(dirOut);
save(fullfile(dirOut, 'fingerprint.mat'), 'fp');
hit = false;
end

function stamp = latestStamp(d)
% Resuming: timestamp of the latest run under d (results/common); directory names use yyyyMMdd_HHmmss, so select the lexicographically greatest.
names = {};
s = dir(d);
if ~isempty(s)
    names = {s([s.isdir]).name};
    names = names(~cellfun('isempty', regexp(names, '^\d{8}_\d{6}$', 'once')));
end
if isempty(names)
    error('runExperiments:resume', 'Cannot resume: no resumable run (timestamp directory) exists under %s. Set resume = false to start a new run.', d);
end
names = sort(names);
stamp = names{end};
end

function checkResume(fc, p, stamp)
% Verify parameters before resuming: p saved in common/<timestamp>/config.mat must exactly match current p.
if ~isfile(fc)
    error('runExperiments:resume', 'Cannot resume run %s: parameter file %s was not found. Set resume = false to start a new run.', stamp, fc);
end
L = load(fc, 'p');
if isfield(L, 'p') && ~isequaln(L.p, p) && isequaln(modelParamKey(L.p), modelParamKey(p))
    warning('runExperiments:resumeEvalParams', ['Resuming: only evaluation or accounting parameters changed (experiment settings, plotting, MPC, retirement comparisons, ' ...
        'investment, lifetime, etc.); model parameters are unchanged. Completed experiment blocks retain their original results; unfinished blocks use the new parameters.']);
    return;
end
if ~isfield(L, 'p') || ~isequaln(L.p, p)
    error('runExperiments:resume', ['Cannot resume run %s: current parameters differ from those saved in %s. Parameters have changed, so this run cannot be resumed. ' ...
        'Set resume = false to start a new run (model caches are still reused automatically when model-relevant parameters are unchanged).'], ...
        stamp, fc);
end
end

function [tf, v] = loadDone(resume, root, expName, stamp, vname, fid)
% Read completed experiment-block results in resume mode: return true if <root>/<experiment>/<timestamp>/results.mat exists and is readable
% (the caller then skips the block without recomputing or replotting); warn and return false if unreadable (rerun the block).
tf = false;
v = [];
f = fullfile(root, expName, stamp, 'results.mat');
if ~resume || ~isfile(f)
    return;
end
try
    L = load(f, vname);
    v = L.(vname);
    tf = true;
    logMsg(fid, 'Resume: %s is complete; loading %s (no recomputation or replotting).', expName, f);
catch
    warning('runExperiments:resume', 'Resume: could not read %s (corrupt file or missing result variable); rerunning %s.', f, expName);
end
end

function d = runCacheDir(base, name, resume)
% Per-episode/per-variant result directories inside experiment directories (for resuming); clear same-name old directories in non-resume mode to avoid reusing another run's results.
d = fullfile(base, name);
if ~resume
    removeDir(d);
end
end

function saveAtomic(f, S, varargin)
% Atomic save: save each field of S as a same-name variable, first writing a temporary file in the same directory, then renaming to replace the destination (interruptions cannot leave a corrupt destination file).
[fd, nm] = fileparts(f);
tmp = fullfile(fd, [nm, '.tmp.mat']);
save(tmp, '-struct', 'S', varargin{:});
movefile(tmp, f, 'f');
end

function removeDir(d)
% Delete intermediate-result directories (ignore if absent).
if exist(d, 'dir')
    rmdir(d, 's');
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function tf = trainingSourceMatches(a, b)
% Compare only source code determining datasets, environment dynamics, behavior policies, models, and training (baselines, capacity, ctdf, data, env, policies,
% topo, utils) and external weather files; changes to evaluation, accounting, configuration files, and plotting code do not affect trained models.
tf = false;
if ~isstruct(a) || ~isstruct(b) || ~isfield(a, 'sourceFiles') || ~isfield(b, 'sourceFiles')
    return;
end
[na, ha] = trainingFiles(a);
[nb, hb] = trainingFiles(b);
tf = isequal(na, nb) && isequal(ha, hb) && isequaln(getf(a, 'weatherSHA256', ''), getf(b, 'weatherSHA256', ''));
end

function [n, h] = trainingFiles(s)
keep = {'baselines', 'capacity', 'ctdf', 'data', 'env', 'policies', 'topo', 'utils'};
top = cellfun(@firstPart, s.sourceFiles, 'UniformOutput', false);
m = ismember(top, keep);
n = s.sourceFiles(m);
h = s.sourceHashes(m);
n = strrep(n, '\', '/');
[n, ix] = sort(n);
h = h(ix);
end

function t = firstPart(r)
r = strrep(r, '\', '/');
i = find(r == '/', 1);
if isempty(i)
    t = '';
else
    t = r(1:i - 1);
end
end

function k = modelParamKey(p)
% Same parameter subset as modelFingerprint (excluding source-code fingerprints), used to determine whether parameter changes affect models when resuming.
k = rmfield(p, intersect(fieldnames(p), {'exp', 'plot', 'mpc', 'retire', 'caseName'}));
k.ctdf = rmfield(k.ctdf, intersect(fieldnames(k.ctdf), {'lambda', 'lambdaGrid', 'K', 'gpiMode', 'varthetaDays', ...
    'useGPU', 'ckptEvery'}));
k.data = rmfield(k.data, intersect(fieldnames(k.data), {'useParfor', 'chunkCols', 'blockEpisodes'}));
k.plant = rmfield(k.plant, intersect(fieldnames(k.plant), {'remainLife', 'newCapex', 'retrofitFrac', 'bookValueFrac'}));
k.station = rmfield(k.station, intersect(fieldnames(k.station), {'capexRedPerKwFe', 'capexElPerKw', 'life'}));
k.transport = rmfield(k.transport, intersect(fieldnames(k.transport), {'uhvCostPerKwh', 'uhvCostPer1000km'}));
k.expSeeds = p.exp.seeds;
k.expGT = [p.exp.gtStates, p.exp.gtValStates, p.exp.gtR, p.exp.gtSamples, p.exp.gtTcap, p.exp.exactW1Max, ...
    p.exp.warmup, p.exp.evalDays, p.exp.initSOC];
end

function z = pickSafeZ(zGrid, zs, tol)
% Conservative safe-improvement threshold selection: choose the largest z among candidates whose validation criterion zs is within (1 + tol) of the minimum.
zGrid = zGrid(:);
zs = zs(:);
ok = isfinite(zs) & zs <= (1 + tol) * min(zs);
z = max(zGrid(ok));
end

function v = decisionScore(T, regs, base0, crit)
% Decision-rule criterion: 'mean' is mean cost over all validation episodes; 'worstRegime' is the maximum ratio of scenario-mean cost to M0 mean cost in that scenario.
if strcmpi(crit, 'worstRegime')
    rr = zeros(numel(regs), 1);
    for k = 1:numel(regs)
        rr(k) = mean(T.cost(strcmp(T.scenario, regs{k}))) / max(base0(k), eps);
    end
    v = max(rr);
else
    v = mean(T.cost);
end
end

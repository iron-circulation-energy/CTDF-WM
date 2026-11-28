function e7 = runE7Scaling(p, seed)
%RUNE7SCALING E7 single-decision time under scaling: plant counts from p.exp.scaleList.
%   At each scale, build a case with buildScaledCase and generate one weather year (for statistics and scenario library only); run a base-stock prototype for several days to obtain
%   typical states, then time separately:
%     M1: one risk-aware GPI decision (candidate count = uniform prototypes + nRandCand, K samples, nOde midpoint steps + terminal projection).
%         M1 and M3 use the same network architectures as the main text for timing; forward-computation time is independent of weight values;
%     M2: one stochastic MPC solve (same scenario-count and horizon rules, including model construction and solution time).
%     M3: one-step stochastic network with the same architecture, executing stepwise GPI using stepwiseK/stepwiseTcapCtrl.
%   Repeat for p.exp.timingReps days at each scale and take the mean.
%   Output means by scale, actual budgets and times per repetition/method, synthetic topologies, and network settings.

reps = p.exp.timingReps;
% Decision mode matches the formal experiments (validation-selected p.ctdf.chosenMode; value-calibration offsets do not affect timing)
decMode = 'central';
if isfield(p.ctdf, 'chosenMode') && strcmpi(p.ctdf.chosenMode, 'distributed')
    decMode = 'distributed';
elseif ~isfield(p.ctdf, 'chosenMode') && strcmpi(p.ctdf.gpiMode, 'distributed')
    decMode = 'distributed';
end
budgets=[reps,p.ctdf.K,p.exp.stepwiseK,p.exp.stepwiseTcapCtrl];
if any(~isfinite(budgets))||any(budgets<1)||any(budgets~=floor(budgets))
    error('runE7Scaling:budget','Timing repetitions, sample counts and stepwise cap must be positive integers.');
end
rows = cell(0, 12);
raw=cell(0,11);
for nPl = p.exp.scaleList(:)'
    ps = buildScaledCase(p, nPl);
    ps.weather.source = 'synthetic'; % timing fixture, never publication weather
    ps.weather.Y = 1;
    ps.weather.train = 1;
    ps.weather.val = 1;
    ps.weather.test = 1;
    ps.stats.bootB = 50;
    ps.stats.cNominalMode = 'eps';   % Synthetic scaled cases use nominal mass from their own statistics (fixed design-point mass applies only to haoji)
    Wsc = genWeatherYears(ps, ps.seed);
    C = buildCase(ps, Wsc);
    lib = policyLibrary(ps, C.topo, C.stats, ps.seed);
    ctx = C.ctx;
    warm = 5;
    seg = buildSegment(Wsc(1), 100, warm + reps + 2, ps);
    env = IronRustEnv(ctx);
    env.reset(seed, C.cNominal, ps.exp.initSOC, struct('seg', seg));
    w0 = jointPolicy(lib, lib.alignedIds(:, 4));
    for t = 1:warm
        env.step(policyAct(env.getObs(), w0, ctx));
    end
    cfg = ps.ctdf;
    cfg.nMat = C.idx.n;
    [net, meta] = buildVelocityNet(ctx.L.D, lib.dimEmb, cfg, seed);
    fn = fieldnames(net);
    ema = struct();
    for m = 1:numel(fn)
        ema.(fn{m}) = extractdata(net.(fn{m}));
    end
    nm = struct('n', C.idx.n, 'matScale', C.idx.n, 'mu', zeros(ctx.L.D - C.idx.n, 1), ...
        'sd', ones(ctx.L.D - C.idx.n, 1), 'cRef', C.cNominal, 'D', ctx.L.D);
    model = struct('ema', ema, 'meta', meta, 'cfg', cfg, 'norm', nm, 'gammaFinal', cfg.gammaStages(end), ...
        'useGPU', (ischar(cfg.useGPU) && strcmpi(cfg.useGPU, 'auto')) || isequal(cfg.useGPU, true));
    model1=model;
    model1.gammaFinal=0; % an untrained one-step model, evaluated at the declared successor discount
    mpc = mpcSetup(ctx, Wsc, 1);
    rsM1 = RandStream('twister', 'Seed', seed + nPl);
    rsM2 = RandStream('twister', 'Seed', seed + nPl + 104729);
    rsM3 = RandStream('twister', 'Seed', seed + nPl + 209759);
    tM1 = zeros(reps, 1);
    tM2 = zeros(reps, 1);
    tM3 = zeros(reps, 1);
    nVar = 0;
    for r = 1:reps
        obs = env.getObs();
        t0 = tic;
        [~,g1]=gpiSelectCRN(model, obs, ctx, lib, struct('rs', rsM1, 'mode', decMode, 'K', cfg.K));
        tM1(r) = toc(t0);
        t0 = tic;
        [~, mi] = stochasticMPC(obs, ctx, mpc, rsM2);
        tM2(r) = toc(t0);
        t0=tic;
        [~,g3]=gpiSelectCRN(model1,obs,ctx,lib,struct('rs',rsM3,'mode',decMode, ...
            'riskMode','stepwise','K',ps.exp.stepwiseK,'Tcap',ps.exp.stepwiseTcapCtrl, ...
            'gammaEval',model.gammaFinal));
        tM3(r)=toc(t0);
        raw(end+1,:)={nPl,r,'M1',tM1(r),cfg.K,Inf,g1.nEval,cfg.nOde,NaN,model.gammaFinal,decMode}; %#ok<AGROW>
        raw(end+1,:)={nPl,r,'M2',tM2(r),NaN,mpc.Hm,1,NaN,mpc.S,mpc.gamma,'scenario_programme'}; %#ok<AGROW>
        raw(end+1,:)={nPl,r,'M3',tM3(r),ps.exp.stepwiseK,ps.exp.stepwiseTcapCtrl,g3.nEval, ...
            cfg.nOde,NaN,model.gammaFinal,decMode}; %#ok<AGROW>
        nVar = mi.nVar;
        env.step(policyAct(obs, w0, ctx));
    end
    rows(end + 1, :) = {nPl, C.idx.n, ctx.L.D, size(lib.candidates, 2), mean(tM1), mean(tM2),mean(tM3), nVar, ...
        mpc.Hm,cfg.K,ps.exp.stepwiseK,ps.exp.stepwiseTcapCtrl}; %#ok<AGROW>
end
e7.table = cell2table(rows, 'VariableNames', {'nPlants', 'nMat', 'D', 'nCand', 'tM1', 'tM2','tM3', 'nVarM2', 'HmM2', ...
    'KM1','KM3','TcapM3'});
e7.repetitions=cell2table(raw,'VariableNames',{'nPlants','Repeat','Method','Seconds','K','Tcap', ...
    'nEvaluated','nOde','ScenarioCount','gamma','DecisionRule'});
e7.timingScope=struct('type','synthetic_forward_timing_fixture','networksTrained',false, ...
    'topology','generated scaled topology','weather','synthetic one-year fixture', ...
    'statePath','shared reference-policy states; timed decisions are not executed', ...
    'measurement','tic/toc decision calls including sampling/model transfer or MPC assembly and solve; setup excluded', ...
    'interpretation','descriptive forward workload, not trained-controller latency or a runtime guarantee');
end

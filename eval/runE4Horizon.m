function e4 = runE4Horizon(C, gt, models, seed)
%RUNE4HORIZON E4 long-horizon prediction accuracy: compare M1, M3, M4 for γ ∈ gt.gammas.
%   M1, M4: sample once using the stage target network trained to that γ in the γ curriculum (model.stage(g).ema);
%   M3: roll out the one-step model for T ~ Geometric(1 − γ) steps (truncated at p.exp.stepwiseTcap), applying terminal projection at every step;
%   compare against ground-truth samples from groundTruthSM:
%     W1        Retained for column-name compatibility; distanceMethod distinguishes exact empirical W1 from sqrt(D)-scaled sliced distance;
%     valueErr  |Q̃ − Q| / |Q|，Q = mean r(X)/(1 − γ)，r = −1ᵀz/C_ref；
%     consErr   Maximum relative conservation error of final samples max|1ᵀx − c|/c; negFrac fraction of samples with negative components.
%   models: struct with M1, M3, M4 fields (skip missing methods).
%   Output e4.raw: records by state/year/seed/γ; e4.table: aggregate over seeds, then states, then weather years;
%   95% CIs are based on weather-year means; CI is NaN when source years are absent or fewer than two years are available.

p = C.p;
ctx = C.ctx;
rs = RandStream('twister', 'Seed', seed + 401);
mS = size(gt.S0, 2);
ctx.p=p;
rawTables = {};
names = intersect({'M1', 'M3', 'M4'}, fieldnames(models), 'stable');
for g = 1:numel(gt.gammas)
    gam = gt.gammas(g);
    for a = 1:numel(names)
        mdl = models.(names{a});
        if isempty(mdl)
            continue;
        end
        gi = [];
        if ~strcmp(names{a}, 'M3')
            gi = find(abs([mdl.stage.gamma] - gam) < 1e-9, 1);
            if isempty(gi)
                continue;                      % This model was not trained to this γ (e.g., the horizon-curriculum ablation).
            end
        end
        plan=predictionSamplingPlan(p,gt,g,names{a});
        K=plan.modelSamples;
        samples=zeros(size(gt.S0,1),K,mS);
        for q = 1:mS
            switch names{a}
                case 'M3'
                    rv = riskValue(mdl, gt.S0(:, q), gt.c0(q), gt.emb0(:, q), ctx, rs, ...
                        struct('mode', 'stepwise', 'gammaEval', gam, 'Tcap', p.exp.stepwiseTcap, 'K', K, 'keepSamples', true));
                    smp = rv.samples(:, :, 1);
                otherwise
                    smp = sampleGHM(mdl, gt.S0(:, q), gt.c0(q), gt.emb0(:, q), K, rs, mdl.stage(gi).ema);
            end
            samples(:,:,q)=smp;
        end
        rawTables{end+1}=predictionAccuracyRows(samples,gt,g,mdl,ctx,seed,names{a},plan); %#ok<AGROW>
    end
end
if isempty(rawTables)
    error('runE4Horizon:noModels','No model stage matches the requested discounts.');
end
e4.raw=vertcat(rawTables{:});
[e4.table,e4.metadata]=summarizePredictionAccuracy(e4.raw);
e4.Tloop = C.Tl.mean;
e4.truncMass = nan(size(gt.gammas));
if isfield(gt,'truncMass'), e4.truncMass=gt.truncMass; end
e4.note='All reference samples retained; exactW1Max selects the distance algorithm only. Tail mismatches are reported without truncating either comparison sample set.';
end

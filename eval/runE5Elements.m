function e5 = runE5Elements(C, gt, abl, lib, years, seeds, epDir)
%RUNE5ELEMENTS E5 component contributions: CTDF-WM and four single-component ablations, measuring gains from
%   velocity null-space projection, terminal projection, Dirichlet source, and γ curriculum. For each model and seed:
%     Conservation error      max|1ᵀx − c| of final samples (with or without terminal projection under that setting), in t (also report relative preprojection error);
%     Negative-sample fraction  Fraction of samples with negative material components (< −1e−9·c);
%     Distribution distance      Empirical W1 or scaled_sliced distance at final γ (model coordinates; algorithm listed separately);
%     Supply-interruption risk      Closed-loop supply-interruption probability pF with this model's risk-aware GPI (conditions p.exp.e5Scenarios, test years × seeds).
%   abl: structure array with name, label, factory (@(seed) model), terminalProj (logical or []).
%   Optional epDir: per-episode cache directory for resuming (see evalEpisodes; controller name is abl(a).name).
%   Outputs e5.table (Supplementary Table 3, means across weather years and 95% confidence intervals), e5.raw (per-seed results),
%   predictionRaw (per-state prediction records), and predictionSummary (aggregate first across seeds, then states, then years).

if nargin < 7
    epDir = '';
end
p = C.p;
ctx = C.ctx;
ctx.p=p;
gi = numel(gt.gammas);
raw = {};
episodeTables={};
predictionTables={};
for a = 1:numel(abl)
    for s = seeds(:)'
        model = abl(a).factory(s);
        if ~isempty(abl(a).terminalProj)
            model.cfg.useTerminalProj = logical(abl(a).terminalProj);
        end
        rs = RandStream('twister', 'Seed', 1000 * s + a);
        plan=predictionSamplingPlan(p,gt,gi,abl(a).name);
        [smp, rawX] = sampleGHM(model, gt.S0, gt.c0, gt.emb0, plan.modelSamples, rs);
        P=predictionAccuracyRows(smp,gt,gi,model,ctx,s,abl(a).name,plan,rawX);
        P.Label=repmat({abl(a).label},height(P),1);
        predictionTables{end+1}=P; %#ok<AGROW>
        PS=summarizePredictionAccuracy(P);
        if isfield(C, 'decision') && ~isempty(C.decision)
            % Same decision rule as M1 (common random numbers; distributed/centralized mode and value calibration chosen on validation data); calibrate each ablation separately
            ctrl = makeDecisionController(C.decision, abl(a).name, model, lib, struct('K', p.ctdf.K, ...
                'terminalProj', abl(a).terminalProj, 'key', sprintf('%s_s%d', abl(a).name, s)));
        else
            ctrl = makeController('gpi', abl(a).name, model, lib, struct('terminalProj', abl(a).terminalProj));
        end
        specs = makeEvalSpecs(p, years, s, p.exp.e5Scenarios, C.cNominal);
        [~, T] = evalEpisodes(ctx, C.W, specs, ctrl, [], epDir);
        T.element=repmat({abl(a).name},height(T),1);
        episodeTables{end+1}=T; %#ok<AGROW>
        raw(end + 1, :) = {abl(a).name, abl(a).label, s, max(P.ConsErrT), max(P.RawConsRel), ...
            PS.NegFrac, PS.W1, mean(T.pF), mean(T.shedMWh), mean(T.cost), PS.distanceMethod}; %#ok<AGROW>
    end
end
R = cell2table(raw, 'VariableNames', {'Name', 'Label', 'Seed', 'ConsErrT', 'RawConsRel', 'NegFrac', 'W1', ...
    'pF', 'ShedMWh', 'Cost', 'DistanceMethod'});
e5.raw = R;
e5.predictionRaw=vertcat(predictionTables{:});
[e5.predictionSummary,e5.predictionMetadata]=summarizePredictionAccuracy(e5.predictionRaw);
methods=unique(e5.predictionSummary.distanceMethod);
e5.DistanceMethod="mixed";
if numel(methods)==1, e5.DistanceMethod=methods; end
e5.episodes=vertcat(episodeTables{:});
e5.annualSummary=statsUtils('summaryTable',e5.episodes,{'element','scenario'},{'pF','eventF','shedMWh','cost'});
annualOverall=statsUtils('summaryTable',e5.episodes,{'element'},{'pF','shedMWh'});
e5.note='Prediction and closed-loop intervals use weather years; exact and sliced distances are reported separately; noTerminal removes the projection at inference.';
rows = cell(0, 14);
for a = 1:numel(abl)
    sel = strcmp(R.Name, abl(a).name);
    pred=e5.predictionSummary(strcmp(e5.predictionSummary.Method,abl(a).name),:);
    mw=NaN; lw=NaN; hw=NaN; dm="mixed";
    if height(pred)==1
        mw=pred.W1; lw=pred.W1lo; hw=pred.W1hi; dm=pred.distanceMethod;
    end
    annual=annualOverall(strcmp(annualOverall.element,abl(a).name),:);
    rows(end + 1, :) = {abl(a).name, abl(a).label, max(R.ConsErrT(sel)), max(R.RawConsRel(sel)), ...
        100 * mean(R.NegFrac(sel)), mw, lw, hw, annual.pF_mean, annual.pF_lo, annual.pF_hi, ...
        annual.shedMWh_mean, nnz(sel), dm}; %#ok<AGROW>
end
e5.table = cell2table(rows, 'VariableNames', {'Name', 'Label', 'ConsErrT', 'RawConsRel', 'NegPct', 'W1', 'W1lo', ...
    'W1hi', 'pF', 'pFlo', 'pFhi', 'ShedMWh', 'nSeeds', 'DistanceMethod'});
end

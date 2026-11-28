function dg = runDiagGPI3(C, model, lib, ref, lam, yrTrain, yrVal, seed, epDir)
%RUNDIAGGPI3 Value-calibration diagnostics: calibrate on training years and check on validation years (no training or model-parameter changes).
%   Calibration (training years only):
%     Q^true_w  Actual mean daily cost of each candidate fixed policy over training years × normal operation × nominal mass, converted to the same value convention as Q̃:
%               −(mean daily cost / C_ref) / (1 − γ);
%     Q̄^mod_w   Mean CTDF-WM estimate Q̃_w with common random numbers at states along M0 trajectories (training years);
%     b_w = Q^true_w − Q̄^mod_w. Select argmax_w [Q̃_w(s) + b_w]: observed training-year outcomes determine each candidate's value level,
%     while the world model supplies only state-dependent relative advantages (control-variate calibration).
%   Checks (validation years only): M0, M1cal (daily reselection), M1calH (held for H days).
%   Also report agreement between observed training- and validation-year rankings, and between uncalibrated model mean values and observed training-year rankings.

p = C.p;
ctx = C.ctx;
W = C.W;
c = C.cNominal;
K = p.ctdf.K;
H = C.Tl.H;
w0 = ref.w;
cands = lib.candidates;
nC = size(cands, 2);
E0 = embeddingsFromIds(lib, cands);
gamma = model.gammaFinal;

% ---------- 1 Observed training-year outcomes ----------
t0 = tic;
specsTr = makeEvalSpecs(p, yrTrain, seed, {'normal'}, c);
costTr = zeros(nC, 1);
for m = 1:nC
    ctrl = makeController('fixed', sprintf('cand%02d', m), jointPolicy(lib, cands(:, m)));
    [~, T] = evalEpisodes(ctx, W, specsTr, ctrl, [], epDir);
    costTr(m) = mean(T.cost) / p.exp.evalDays;
end
Qtrue = -(costTr / ctx.Cref) / (1 - gamma);
fprintf('Diagnostic 3: empirical training-year evaluation completed (%d candidates × %d years, %.1f min).\n', nC, numel(yrTrain), toc(t0) / 60);

% ---------- 2 Mean model values at training-year states ----------
t0 = tic;
yrsS = yrTrain(round(linspace(1, numel(yrTrain), min(4, numel(yrTrain)))));
rsS = RandStream('twister', 'Seed', 9001);
Qsum = zeros(nC, 1);
nS = 0;
for y = yrsS(:)'
    sp = makeEvalSpecs(p, y, seed, {'normal'}, c);
    [seg, cap] = buildEvalSegment(ctx, W, sp);
    env = IronRustEnv(ctx);
    env.reset(sp.seed, sp.c, sp.initSOC, struct('seg', seg, 'capSched', cap, 'initMode', 'deterministic'));
    for t = 1:sp.len
        obs = env.getObs();
        if t > sp.warmup && mod(t - sp.warmup, 15) == 1
            rv = riskValueCRN(model, obs.s, obs.c, E0, ctx, rsS, K);
            Qsum = Qsum + rv.Q(:);
            nS = nS + 1;
        end
        env.step(policyAct(obs, w0, ctx));
    end
end
Qmod = Qsum / max(nS, 1);
b = Qtrue - Qmod;
fprintf('Diagnostic 3: mean model values computed (%d states, %.1f min).\n', nS, toc(t0) / 60);
valCost = ref.table.MeanCost(:);
dg.calib = table((1:nC)', costTr, Qtrue, Qmod, b, valCost, 'VariableNames', ...
    {'cand', 'trainDailyCost', 'Qtrue', 'Qmod', 'offset', 'valEpisodeCost'});
dg.calibSummary = struct('nStates', nS, 'spearmanTrainVsVal', spearman(-costTr, -valCost), ...
    'spearmanQmodVsTrain', spearman(Qmod, Qtrue), 'rankM0Train', rankOf(Qtrue, find(all(cands == w0.id(:), 1), 1)), ...
    'scaleQtrue', std(Qtrue), 'scaleQmod', std(Qmod));

% ---------- 3 Validation-year closed loop ----------
specsV = makeEvalSpecs(p, yrVal, seed, {'normal'}, c);
vars = struct('name', {'M0', 'M1cal', 'M1calH'}, ...
    'ctrl', {makeController('fixed', 'M0', w0), ...
    makeController('gpicrn', 'M1cal', model, lib, struct('lambda', lam, 'K', K, 'holdDays', 1, 'offset', b')), ...
    makeController('gpicrn', 'M1calH', model, lib, struct('lambda', lam, 'K', K, 'holdDays', H, 'offset', b'))});
Tall = {};
for v = 1:numel(vars)
    t0 = tic;
    [~, T] = evalEpisodes(ctx, W, specsV, vars(v).ctrl, [], epDir);
    T.variant = repmat({vars(v).name}, height(T), 1);
    Tall{end + 1} = T; %#ok<AGROW>
    fprintf('Diagnostic 3: %s completed (%d episodes, %.1f min).\n', vars(v).name, height(T), toc(t0) / 60);
end
Ecl = vertcat(Tall{:});
dg.closed = Ecl;
nm = {vars.name}';
mcols = {'cost', 'shedMWh', 'eventF', 'pF', 'curRate', 'rustBlockMWh', 'decTime'};
S = zeros(numel(nm), numel(mcols));
for v = 1:numel(nm)
    sel = strcmp(Ecl.variant, nm{v});
    for k = 1:numel(mcols)
        S(v, k) = mean(Ecl.(mcols{k})(sel), 'omitnan');
    end
end
dg.closedSummary = [table(nm, 'VariableNames', {'variant'}), array2table(S, 'VariableNames', mcols)];
dg.offset = b;
end

function k = rankOf(q, i)
[~, ord] = sort(q, 'descend');
k = find(ord == i, 1);
if isempty(k)
    k = NaN;
end
end

function r = spearman(a, b)
ra = rankv(a);
rb = rankv(b);
a = ra - mean(ra);
b = rb - mean(rb);
r = sum(a .* b) / max(sqrt(sum(a .^ 2) * sum(b .^ 2)), eps);
end

function r = rankv(x)
[~, o] = sort(x(:));
r = zeros(numel(x), 1);
r(o) = 1:numel(x);
end

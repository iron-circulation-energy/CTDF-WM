function dg = runDiagGPI(C, model, lib, w0, lam, years, seed, epDir)
%RUNDIAGGPI CTDF-WM decision-layer diagnostics (validation years only, no training or model-parameter changes).
%   A Closed-loop comparison: validation years × normal conditions × nominal circulating mass, comparing
%       M0          Fixed reference policy (lowest validation cost in the candidate set)
%       M1dist      Paper setting: distributed best response, K = p.ctdf.K, λ = tuned value
%       M1cen       Centralized: select the joint candidate maximizing Q̃ − λR each day
%       M1cenK4     Centralized with 4 times K (test sampling noise in value estimates)
%     The centralized candidate set includes M0 itself; reliable value ranking should make M1cen no worse than M0.
%   B Value-ranking probe: sample one state every probeEvery days along the M0 trajectory (first validation year); estimate Q̃ and R for all candidates
%     using two independent random streams and report: Spearman correlation between rankings (ranking reproducibility),
%     ratio of cross-candidate Q̃ dispersion to sampling standard error, M0's candidate rank, and the cross-candidate range of R (whether the risk term saturates).
%   epDir: per-episode cache directory (resumable execution). Output dg: closed (episode table), closedSummary, probe (state table), probeSummary.

p = C.p;
ctx = C.ctx;
W = C.W;
c = C.cNominal;
K = p.ctdf.K;
specs = makeEvalSpecs(p, years, seed, {'normal'}, c);

% ---------- A Closed-loop comparison ----------
vars = struct('name', {'M0', 'M1dist', 'M1cen', 'M1cenK4'}, ...
    'ctrl', {makeController('fixed', 'M0', w0), ...
    makeController('gpi', 'M1dist', model, lib, struct('lambda', lam, 'K', K, 'mode', 'distributed')), ...
    makeController('gpi', 'M1cen', model, lib, struct('lambda', lam, 'K', K, 'mode', 'central')), ...
    makeController('gpi', 'M1cenK4', model, lib, struct('lambda', lam, 'K', 4 * K, 'mode', 'central'))});
Tall = {};
for v = 1:numel(vars)
    t0 = tic;
    [~, T] = evalEpisodes(ctx, W, specs, vars(v).ctrl, [], epDir);
    T.variant = repmat({vars(v).name}, height(T), 1);
    Tall{end + 1} = T; %#ok<AGROW>
    fprintf('Diagnostic A: %s completed (%d episodes, %.1f min).\n', vars(v).name, height(T), toc(t0) / 60);
end
E = vertcat(Tall{:});
dg.closed = E;
nm = {vars.name}';
mcols = {'cost', 'shedMWh', 'eventF', 'pF', 'curRate', 'rustBlockMWh', 'decTime'};
S = zeros(numel(nm), numel(mcols));
for v = 1:numel(nm)
    sel = strcmp(E.variant, nm{v});
    for k = 1:numel(mcols)
        S(v, k) = mean(E.(mcols{k})(sel), 'omitnan');
    end
end
dg.closedSummary = [table(nm, 'VariableNames', {'variant'}), array2table(S, 'VariableNames', mcols)];

% ---------- B Value-ranking probe ----------
probeEvery = 12;
sp = specs(1);
[seg, cap] = buildEvalSegment(ctx, W, sp);
env = IronRustEnv(ctx);
env.reset(sp.seed, sp.c, sp.initSOC, struct('seg', seg, 'capSched', cap, 'initMode', 'deterministic'));
cands = lib.candidates;
nC = size(cands, 2);
E0 = embeddingsFromIds(lib, cands);
iM0 = find(all(cands == w0.id(:), 1), 1);
if isempty(iM0)
    iM0 = NaN;
end
rs1 = RandStream('twister', 'Seed', 7001);
rs2 = RandStream('twister', 'Seed', 7002);
ropt = struct('K', K, 'mode', 'ghm');
rows = {};
for t = 1:sp.len
    obs = env.getObs();
    if t > sp.warmup && mod(t - sp.warmup, probeEvery) == 1
        r1 = riskValue(model, obs.s, obs.c, E0, ctx, rs1, ropt);
        r2 = riskValue(model, obs.s, obs.c, E0, ctx, rs2, ropt);
        q1 = r1.Q(:);
        q2 = r2.Q(:);
        rho = spearman(q1, q2);
        se = std(q1 - q2) / sqrt(2);                      % Sampling standard error of a single estimate (averaged across candidates)
        spread = std((q1 + q2) / 2);                      % Cross-candidate value dispersion
        qm = (q1 + q2) / 2;
        [~, ord] = sort(qm, 'descend');
        rk = NaN;
        if isfinite(iM0)
            rk = find(ord == iM0, 1);
        end
        Rm = (r1.R(:) + r2.R(:)) / 2;
        [mf, ~] = computeMargins(obs.s, ctx);
        rows(end + 1, :) = {t - sp.warmup, rho, spread / max(se, eps), rk, nC, min(Rm), max(Rm), ...
            candName(lib, cands(:, ord(1))), ord(1), min(mf)}; %#ok<AGROW>
    end
    a = policyAct(obs, w0, ctx);
    env.step(a);
end
dg.probe = cell2table(rows, 'VariableNames', {'day', 'spearmanQ', 'snrQ', 'rankM0', 'nCand', 'Rmin', 'Rmax', ...
    'topName', 'topIdx', 'minMuFe'});
P = dg.probe;
dg.probeSummary = struct('nStates', height(P), 'medianSpearman', median(P.spearmanQ, 'omitnan'), ...
    'medianSNR', median(P.snrQ, 'omitnan'), 'fracM0Top1', mean(P.rankM0 == 1), ...
    'medianRankM0', median(P.rankM0, 'omitnan'), 'medianRrange', median(P.Rmax - P.Rmin, 'omitnan'), ...
    'medianRmin', median(P.Rmin, 'omitnan'), 'iM0', iM0, 'nCand', nC);
end

function s = candName(lib, id)
if all(id == id(1)) && id(1) <= numel(lib.names)
    s = lib.names{id(1)};
else
    s = ['mix[' sprintf('%d', id) ']'];
end
end

function r = spearman(a, b)
ra = rankv(a);
rb = rankv(b);
r = corr1(ra, rb);
end

function r = rankv(x)
[~, o] = sort(x(:));
r = zeros(numel(x), 1);
r(o) = 1:numel(x);
end

function r = corr1(a, b)
a = a - mean(a);
b = b - mean(b);
r = sum(a .* b) / max(sqrt(sum(a .^ 2) * sum(b .^ 2)), eps);
end

function e3 = runE3Comparison(C, methods, years, seeds, epDir)
%RUNE3COMPARISON E3 comparison under normal and extreme conditions.
%   Conditions: normal, drought (p.exp.droughtDays consecutive low-wind/solar days), outage (p.exp.outageDays days of railway disruption),
%   stationOut (p.exp.stationOutDays days of reduction-station failure); total circulating iron mass is nominal cNominal; all methods share test years,
%   seed windows, and forecast information. See runEpisode for metrics. Compare methods using paired t-tests (matched by year, seed, and condition; M1 versus each other method).
%   Save daily trajectories for drought and outage episodes of the first test year and first seed (Figure 3).
%   methods: structure array with name, factory (@(seed) controller), and optional seeds (method-specific seed subset; paired tests use common seeds only).
%   Optional epDir: per-episode cache directory for resuming (see evalEpisodes); load completed episodes directly, including trajectories.
%   Output e3: episodes, summary (method × condition), paired (paired-test table), traces (trajectories by method × condition).

if nargin < 5
    epDir = '';
end
p = C.p;
scen = {'normal', 'drought', 'outage', 'stationOut'};
Tall = {};
traces = struct('method', {}, 'scenario', {}, 'trace', {}, 'ext', {});
daily = struct('method', {}, 'scenario', {}, 'year', {}, 'seed', {}, 'd', {}, 'flow', {});
for m = 1:numel(methods)
    sm = seeds;
    if isfield(methods(m), 'seeds') && ~isempty(methods(m).seeds)
        sm = methods(m).seeds;
    end
    scenM = scen;
    if isfield(p.exp,'e3MethodScenarios') && isfield(p.exp.e3MethodScenarios,methods(m).name)
        scenM = intersect(scen,p.exp.e3MethodScenarios.(methods(m).name),'stable');
    end
    for s = sm(:)'
        ctrl = methods(m).factory(s);
        specs = makeEvalSpecs(p, years, s, scenM, C.cNominal);
        for q = 1:numel(specs)
            specs(q).keepTrace = (specs(q).year == years(1)) && (s == seeds(1)) && ...
                any(strcmpi(specs(q).scenario, {'drought', 'outage'}));
        end
        ctxM = C.ctx;
        if isfield(methods(m), 'ctx') && ~isempty(methods(m).ctx)
            ctxM = methods(m).ctx;                  % Some methods use different information conditions (M2o perfect-foresight upper bound)
        end
        [R, T] = evalEpisodes(ctxM, C.W, specs, ctrl, [], epDir);
        T.method = repmat({methods(m).name}, height(T), 1);
        Tall{end + 1} = T; %#ok<AGROW>
        for q = 1:numel(R)
            daily(end + 1) = struct('method', methods(m).name, 'scenario', R(q).spec.scenario, ...
                'year', R(q).spec.year, 'seed', s, 'd', R(q).daily, 'flow', R(q).lineFlow); %#ok<AGROW>
            if ~isempty(R(q).trace)
                traces(end + 1) = struct('method', methods(m).name, 'scenario', R(q).spec.scenario, ...
                    'trace', R(q).trace, 'ext', R(q).ext); %#ok<AGROW>
            end
        end
    end
end
E = vertcat(Tall{:});
metrics = {'pF', 'pShed', 'shedMWh', 'curRate', 'rustBlockMWh', 'cost', 'decTime', 'eventF','eventShed', ...
    'injectedShedMWh','injectedAnyShed','injectedSafeDays','followupShedMWh','followupAnyShed','injectedWarningLeadDays'};
e3.episodes = E;
e3.summary = statsUtils('summaryTable', E, {'method', 'scenario'}, metrics);
% Paired tests: M1 versus other methods
rows = cell(0, 12);
names = unique(E.method, 'stable');
ref = 'M1';
if any(strcmp(names, ref))
    for m = 1:numel(names)
        if strcmp(names{m}, ref)
            continue;
        end
        for sc = scen
            A = E(strcmp(E.method, ref) & strcmp(E.scenario, sc{1}), :);
            B = E(strcmp(E.method, names{m}) & strcmp(E.scenario, sc{1}), :);
            [tf, loc] = ismember([A.year, A.seed], [B.year, B.seed], 'rows');
            A = A(tf, :);
            B = B(loc(tf), :);
            if isempty(A), continue; end
            for k = 1:numel(metrics)
                [pv, dm, ny, lo, hi] = statsUtils('clusterPaired', A.(metrics{k}), B.(metrics{k}), A.year);
                va=A.(metrics{k}); vb=B.(metrics{k}); ok=isfinite(va)&isfinite(vb);
                ma=NaN; mb=NaN;
                if any(ok)
                    [~,~,gy]=unique(A.year(ok));
                    ma=mean(accumarray(gy,va(ok),[],@mean)); mb=mean(accumarray(gy,vb(ok),[],@mean));
                end
                rows(end + 1, :) = {ref, names{m}, sc{1}, metrics{k}, dm, pv, nnz(ok), ny, lo, hi, ma, mb}; %#ok<AGROW>
            end
        end
    end
end
e3.paired = cell2table(rows, 'VariableNames', {'MethodA', 'MethodB', 'Scenario', 'Metric', 'MeanDiff', 'pValue', 'nPairs','nYears','DiffLo','DiffHi','MatchedMeanA','MatchedMeanB'});
e3.inference = 'Year-clustered paired t intervals; nPairs are episodes, nYears are independent weather clusters. M3 only compared on its observed matched subset.';
e3.metricScope = 'pShed/eventShed/shedMWh and injected/followup: unserved load; pF/eventF: plant iron starvation.';
e3.traces = traces;
e3.daily = daily;          % Per-episode daily series and daily mean route shipments (Figures F01, F08, F13, F16)
end

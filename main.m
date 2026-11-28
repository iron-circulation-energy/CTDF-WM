function out = main(opts)
%MAIN Run the full workflow with one command: data download/import, unit tests, model training, proposed method, comparators, national assessment, and paper figures/tables.
%
%   main                                  Run every stage of the paper case; rerun after interruption to resume unfinished work.
%   main(struct('case', 'smoke'))         Small synthetic case for a quick environment and full-workflow check
%   main(struct('stages', {{'download', 'import'}}))   Run only the listed stages.
%   main(struct('restart', true))         Discard existing progress and start a new run (reuse downloaded data and trained models).
%
%   Stages (dependencies in parentheses):
%     download     Download hourly ERA5 data: Haoji corridor sites and national representative points, resumable.
%     import       Import data: wind/solar capacity factors and load indices, bias correction, daily CSV, weather-process fitting, source records;
%                  national-assessment input tables (download)
%     tests        Unit tests
%     train        Dataset, reference successor distribution, CTDF-WM, comparators, single-component ablations, λ and stochastic MPC tuning (import, tests)
%     proposed     Proposed method: critical circulating mass and event risk, E2 circulating-mass scan, E1 retrofit versus retirement, E6 sensitivity, weather and schematic figures (train)
%     comparison   Comparators: E3 normal/extreme conditions, E4 long-horizon prediction, E5 component contributions, E7 scaling, conservation and model-property checks (train)
%     national     Assessment of 31 provincial-level administrative regions and national figures (import)
%     figures      Export supplementary tables, draw main-text multipanel Figs. 2—6, and collect numbered supplementary figures in results/paper/<timestamp>/ (proposed, comparison).
%
%   opts fields: case ('paper' default | 'smoke'), stages (subset of stages), restart (default false),
%              verbose (training output, default true), cache ('use' default | 'refresh' | 'off', see runExperiments),
%              redoExp (experiment blocks to recompute, e.g., {'E2','E3','E5'}; back up old results as results_prev.mat, retaining per-episode caches).
%
%   Resuming: write results/main_progress_<case>.mat immediately after each completed stage. If a stage fails, retain completed stages,
%   and continue stages that do not depend on it; after resolving the issue (e.g., restored network), rerun main to resume unfinished work. Stages are also internally resumable:
%   cache downloads by site/year, data collection by chunk, reference distributions by state, training by checkpoint, and evaluation by episode, avoiding a restart from scratch after interruption.
%   Parameter changes automatically start a new run; reuse downloaded data and models with matching fingerprints directly.
%
%   Output out: progress (progress record), summary (stage status table), paperDir (paper figure/table directory).

if nargin < 1
    opts = struct();
end
root = setupPaths();
caseName = lower(char(getf(opts, 'case', 'paper')));
switch caseName
    case 'paper'
        pBase = params_paper();
        n = params_national();
        order = {'download', 'import', 'tests', 'train', 'proposed', 'comparison', 'national', 'figures'};
    case 'smoke'
        pBase = params_default('smoke');
        pBase.exp.resultsRoot = fullfile(root, 'results', 'smoke');
        n = [];
        order = {'tests', 'train', 'proposed', 'comparison', 'figures'};
    otherwise
        error('main:case', 'Unknown case %s; choose paper or smoke.', caseName);
end
deps = struct('download', {{}}, 'import', {{'download'}}, 'tests', {{}}, 'train', {{'import', 'tests'}}, ...
    'proposed', {{'train'}}, 'comparison', {{'train'}}, 'national', {{'import'}}, ...
    'figures', {{'proposed', 'comparison'}});
stages = getf(opts, 'stages', order);
if ischar(stages) || isstring(stages)
    stages = cellstr(stages);
end
bad = setdiff(stages, order);
if ~isempty(bad)
    error('main:stages', 'Unknown or inapplicable stages for this case: %s. Available stages: %s.', strjoin(bad, ', '), strjoin(order, ', '));
end
stages = order(ismember(order, stages));

resRoot = pBase.exp.resultsRoot;
if ~exist(resRoot, 'dir')
    mkdir(resRoot);
end
progFile = fullfile(resRoot, sprintf('main_progress_%s.mat', caseName));
pr = loadProgress(progFile);
if ~isempty(pr) && ~getf(opts, 'restart', false) && ~isequaln(pr.pBase, pBase) && ...
        isequaln(mainModelKey(pr.pBase), mainModelKey(pBase))
    % Only evaluation, accounting, or plotting parameters changed (e.g., retirement comparator or plotting settings), with model-related parameters unchanged: retain progress, cached models, and completed tuning.
    fprintf('Only evaluation, accounting or plotting parameters changed; reusing the previous progress, models and tuning results.\n');
    pr.pBase = pBase;
    if isfield(pr, 'p') && isstruct(pr.p) && ~isempty(pr.p)
        for f = {'retire', 'plot', 'mpc', 'exp'}               % prepareRealData does not modify these fields.
            if isfield(pBase, f{1})
                pr.p.(f{1}) = pBase.(f{1});
            end
        end
    end
    saveProgress(progFile, pr);
end
if getf(opts, 'restart', false) || isempty(pr) || ~isequaln(pr.pBase, pBase)
    if ~isempty(pr) && ~getf(opts, 'restart', false)
        fprintf('Parameters differ from the previous run; starting a new run and reusing downloaded data and models with matching fingerprints.\n');
    end
    pr = newProgress(pBase, order);
    if strcmp(caseName, 'smoke')
        pr.p = pBase;
        pr.done.download = true;
        pr.done.import = true;
    end
    saveProgress(progFile, pr);
end

% Recompute specified experiment blocks (opts.redoExp, e.g., {'E2','E3','E5'}): rename their existing results.mat to results_prev.mat as a backup,
% and mark their stages incomplete; retain per-episode caches and directly read unaffected methods (e.g., M0, M2).
redoExp = cellstr(getf(opts, 'redoExp', {}));
if ~isempty(redoExp) && ~isempty(pr) && ~isempty(pr.stamp)
    stageOf = struct('capacity', 'proposed', 'E1', 'proposed', 'E2', 'proposed', 'E6', 'proposed', ...
        'E3', 'comparison', 'E4', 'comparison', 'E5', 'comparison', 'E7', 'comparison', 'checks', 'comparison');
    for k = 1:numel(redoExp)
        ex = redoExp{k};
        fr = fullfile(pr.p.exp.resultsRoot, ex, pr.stamp, 'results.mat');
        if isfile(fr)
            movefile(fr, fullfile(pr.p.exp.resultsRoot, ex, pr.stamp, 'results_prev.mat'), 'f');
            fprintf('Recomputing %s: existing results renamed to results_prev.mat.\n', ex);
        end
        if isfield(stageOf, ex)
            pr.done.(stageOf.(ex)) = false;
        end
    end
    saveProgress(progFile, pr);
end

logFile = fullfile(resRoot, sprintf('main_%s.log', caseName));
diary(logFile);
diaryGuard = onCleanup(@() diary('off'));
fprintf('\n==== main（%s）%s ====\n', caseName, char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss')));
fprintf('Progress file: %s\n', progFile);
if exist('gurobi', 'file') >= 2
    fprintf('LP solver: Gurobi (%s)\n', which('gurobi'));
else
    fprintf(['LP solver: MATLAB linprog. Gurobi was not found on the path. If installed, run ', ...
        'matlab\\gurobi_setup.m in the Gurobi installation directory and savepath, then rerun main.\n']);
end
try
    g = gpuDevice;
    fprintf('GPU: %s (used automatically for training)\n', g.Name);
catch
    fprintf('GPU: no available GPU detected; training uses the CPU.\n');
end

ro = struct('skipTests', true, 'verbose', getf(opts, 'verbose', true), 'cache', getf(opts, 'cache', 'use'));
status = repmat({''}, numel(stages), 1);
elapsed = nan(numel(stages), 1);
message = repmat({''}, numel(stages), 1);
paperDir = '';
for s = 1:numel(stages)
    st = stages{s};
    if pr.done.(st) && ~strcmp(st, 'figures')
        status{s} = '已完成';
        continue;
    end
    waiting = deps.(st)(ismember(deps.(st), order));
    waiting = waiting(~cellfun(@(d) pr.done.(d), waiting));
    if ~isempty(waiting)
        status{s} = '等待';
        message{s} = ['需先完成 ', strjoin(waiting, '、')];
        fprintf('\n---- %s: waiting for %s ----\n', st, strjoin(waiting, '、'));
        continue;
    end
    fprintf('\n---- Stage %s ----\n', st);
    t0 = tic;
    try
        switch st
            case 'download'
                pr.download = downloadWeather(pr.pBase, n);
            case 'import'
                [pr.p, pr.dataReport] = prepareRealData(pr.pBase);
                paperProtocolPreflight(pr.p, [], struct('mode', 'prepared', 'throwOnError', true));
                natLoadInputs(n);
            case 'tests'
                tdir = fullfile(root, 'tests');
                listed = strtrim(splitlines(fileread(fullfile(tdir, 'TEST_MANIFEST.txt'))));
                listed = listed(~cellfun(@isempty, listed));
                present = dir(fullfile(tdir, 'Test*.m'));
                stray = setdiff(erase({present.name}, '.m'), listed);
                if ~isempty(stray)
                    warning('main:strayTests', ['Skipped legacy tests in the tests folder that do not belong to this version: %s. ' ...
                        'Remove these files or extract the current source into an empty folder.'], strjoin(stray, ', '));
                end
                tr = runtests(fullfile(tdir, strcat(listed, '.m')));
                disp(table(tr));
                failed = {tr([tr.Failed] | [tr.Incomplete]).Name};
                if ~isempty(failed)
                    error('main:tests', 'Unit tests failed: %s', strjoin(failed, '; '));
                end
            case 'train'
                pr = runBlocks(pr, {'train'}, ro, progFile);
            case 'proposed'
                pr = runBlocks(pr, {'capacity', 'E2', 'E1', 'E6', 'figW', 'fig02', 'fig03'}, ro, progFile);
            case 'comparison'
                pr = runBlocks(pr, {'E3', 'E4', 'E5', 'E7', 'checks'}, ro, progFile);
            case 'national'
                N = natLoadInputs(n);
                Cl = natClimate(N, n);
                R = natAssess(n, N, Cl);
                R.sustain = natSustain(R, n);
                R.mc = natMonteCarlo(n, N, Cl, R);
                save(fullfile(n.outDir, 'national_results.mat'), 'R');
                natFigures(R, N, n);
                if ~Cl.complete
                    error('main:nationalPartial', ['National ERA5 downloads are incomplete; interim results use %d years. ', ...
                        'Rerun main to resume downloads and update the national assessment.'], numel(Cl.years));
                end
            case 'figures'
                [pr, paperDir] = collectOutputs(pr, n, ro, progFile, order);
        end
        pr.done.(st) = true;
        status{s} = '本次完成';
    catch err
        status{s} = '未完成';
        message{s} = err.message;
        fprintf(2, 'Stage %s incomplete: %s\n', st, err.message);
        if getf(opts, 'debug', false)
            rethrow(err);
        end
    end
    elapsed(s) = toc(t0);
    pr.history(end + 1, :) = {st, status{s}, elapsed(s), message{s}, char(datetime('now'))};
    saveProgress(progFile, pr);
end

summary = table(stages(:), status, round(elapsed / 60, 2), message, ...
    'VariableNames', {'阶段', '状态', '用时_min', '说明'});
fprintf('\n==== Run summary ====\n');
disp(summary);
if all(ismember(status, {'已完成', '本次完成'}))
    fprintf('All stages completed. Paper figures and tables: %s\n', paperDir);
    if getf(opts, 'showFigures', true) && usejava('desktop') && ~isempty(paperDir) && isfolder(fullfile(paperDir, 'figures'))
        showFigures(fullfile(paperDir, 'figures'));   % Keep result figures visible (do not open when opts.showFigures = false).
    end
else
    fprintf('Some stages remain incomplete; resolve the issues above and rerun main to resume.\n');
end
out = struct('progress', pr, 'summary', summary, 'paperDir', paperDir);
end

% ======================================================================
function [pr, res] = runBlocks(pr, keys, ro, progFile)
% Call runExperiments with the same timestamp; create a run on the first call and resume by timestamp thereafter.
root = pr.p.exp.resultsRoot;
if isempty(pr.stamp)
    pr.stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    saveProgress(progFile, pr);
end
o = ro;
o.only = keys;
if isfile(fullfile(root, 'common', pr.stamp, 'config.mat')) && isfile(fullfile(root, 'common', pr.stamp, ...
        'source_fingerprint.mat'))
    o.resume = pr.stamp;
else
    if isfolder(fullfile(root, 'common', pr.stamp))
        pr.stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
        saveProgress(progFile, pr);
    end
    o.stamp = pr.stamp;
end
res = [];
try
    res = runExperiments(pr.p, o);
catch err
    if ~any(strcmp(err.identifier, {'runExperiments:sourceChanged', 'runExperiments:resume'}))
        rethrow(err);
    end
    % Computation code or parameters changed: rerun evaluation under a new timestamp, reusing model caches by fingerprint.
    fprintf('Code or parameters changed; continuing in a new run directory (model caches are reused by fingerprint).\n');
    pr.stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
    for f = {'train', 'proposed', 'comparison', 'figures'}
        pr.done.(f{1}) = false;
    end
    saveProgress(progFile, pr);
    o = rmfield(o, intersect(fieldnames(o), {'resume'}));
    o.stamp = pr.stamp;
    res = runExperiments(pr.p, o);
end
end

function [pr, paperDir] = collectOutputs(pr, n, ro, progFile, order)
% Export all supplementary tables, draw main-text multipanel Figs. 2—6, and copy numbered supplementary figures to results/paper/<timestamp>/.
keys = {'capacity', 'E1', 'E2', 'E3', 'E4', 'E5', 'E6', 'E7', 'checks', 'figW', 'fig02', 'fig03'};
[pr, res] = runBlocks(pr, keys, ro, progFile);
root = pr.p.exp.resultsRoot;
paperDir = fullfile(root, 'paper', pr.stamp);
figDir = fullfile(paperDir, 'figures');
tabDir = fullfile(paperDir, 'tables');
if ~exist(figDir, 'dir'), mkdir(figDir); end
if ~exist(tabDir, 'dir'), mkdir(tabDir); end
r = @(exp, name) fullfile(root, exp, pr.stamp, name);
natFig = '';
nat = [];
if ~isempty(n)
    natFig = n.figDir;
    fr = fullfile(n.outDir, 'national_results.mat');
    if isfile(fr)
        try
            L = load(fr, 'R');
            nat = struct('R', L.R, 'N', natLoadInputs(n));
        catch err
            warning('main:national', 'Could not read national assessment results: %s', err.message);
        end
    end
end
if isempty(res)
    L = load(fullfile(root, 'common', pr.stamp, 'results_all.mat'), 'results');
    res = L.results;
end
paperFigures(res, pr.p, figDir, nat);
nf = @(name) fullfile(natFig, name);
mainFigs = {'Fig2', 'Fig3', 'Fig4', 'Fig5', 'Fig6'};
map = {
    'SFig1',  r('E3', 'F01_corridorMap')
    'SFig2',  r('figW', 'F02_windSurface')
    'SFig3',  r('figW', 'F03_yearRidges')
    'SFig4',  r('figW', 'F04_reLoadJoint')
    'SFig5',  r('figs', 'F06_socHeatmap')
    'SFig6',  r('E3', 'F16_corrMatrix')
    'SFig7',  r('E7', 'F15_learningDiag')
    'SFig8',  r('E6', 'F18_tornado')
    'SFig9',  r('E6', 'F14_breakeven')
    'SFig10', nf('N01_storage_coal_map')
    'SFig11', nf('N02_iron_mass_map')
    'SFig12', nf('N05_capacity_check')
    'SFig13', r('figs', 'F20_stateVector')
    'SFig14', r('E3', 'F07_parallelMetrics')
    'SFig16', nf('N07_sustainability')
    'SFig17', nf('N08_mc_robustness')
    };
% Supplementary Fig. 15 is the CTDF-WM training and daily coordination schematic (drawn separately); former Supplementary Figs. 6, 9, 20—22 are incorporated into main-text Figs. 3d, 4c, 2a, 5c, 6d.
ext = {'.pdf', '.png', '.fig'};
rows = cell(size(map, 1), 3);
for k = 1:size(map, 1)
    [~, base] = fileparts(map{k, 2});
    try
        refreshFigure(map{k, 2}, 9);               % Standardize to bold 18-point Times New Roman, all English.
    catch err
        warning('main:refresh', 'Could not re-export %s: %s', base, err.message);
    end
    got = false;
    for e = 1:numel(ext)
        src = [map{k, 2}, ext{e}];
        if isfile(src)
            copyfile(src, fullfile(figDir, [map{k, 1}, '_', base, ext{e}]));
            got = true;
        end
    end
    rows(k, :) = {map{k, 1}, base, ternary(got, '已生成', '待生成')};
end
for k = 1:numel(mainFigs)
    got = isfile(fullfile(figDir, [mainFigs{k}, '.pdf']));
    rows(end + 1, :) = {mainFigs{k}, 'paperFigures', ternary(got, '已生成', '待生成')}; %#ok<AGROW>
end
T = cell2table(rows, 'VariableNames', {'编号', '源文件', '状态'});
writetable(T, fullfile(paperDir, 'figure_index.csv'), 'Encoding', 'UTF-8');
tabSrc = fullfile(root, 'tables', pr.stamp);
if isfolder(tabSrc)
    copyfile(fullfile(tabSrc, 'supp_table*'), tabDir);
end
if ~isempty(n)
    for f = {'national_results.csv', 'national_scenarios.csv', 'national_sustainability.csv', ...
            'national_mc_provinces.csv', 'national_mc_draws.csv'}
        if isfile(fullfile(n.outDir, f{1}))
            copyfile(fullfile(n.outDir, f{1}), tabDir);
        end
    end
end
nMiss = nnz(strcmp(T.('状态'), '待生成'));
fprintf('Paper outputs collected in %s (%d figures, %d pending).\n', paperDir, height(T) - nMiss, nMiss);
if any(strcmp(order, 'national')) && ~pr.done.national
    fprintf('Rerun main after the national assessment finishes to update Fig. 6 and Supplementary Figs. 12–14 automatically.\n');
end
end

function pr = newProgress(pBase, order)
pr.pBase = pBase;
pr.p = [];
pr.stamp = '';
for k = 1:numel(order)
    pr.done.(order{k}) = false;
end
pr.history = cell(0, 5);
end

function pr = loadProgress(f)
pr = [];
if isfile(f)
    try
        L = load(f, 'pr');
        pr = L.pr;
    catch
        warning('main:progress', 'Could not read the progress file; starting a new run: %s', f);
    end
end
end

function saveProgress(f, pr)
% Atomic save: write a temporary file, then rename, so power loss or interruption cannot leave a corrupt progress file.
tmp = [f, '.tmp.mat'];
save(tmp, 'pr');
movefile(tmp, f, 'f');
end

function v = ternary(c, a, b)
if c
    v = a;
else
    v = b;
end
end

function v = getf(s, f, d)
if isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = d;
end
end

function k = mainModelKey(p)
% Same parameter subset as runExperiments' modelParamKey: remove evaluation, plotting, MPC, retirement-comparator, and accounting fields.
k = rmfield(p, intersect(fieldnames(p), {'exp', 'plot', 'mpc', 'retire', 'caseName'}));
if isfield(k, 'ctdf')
    k.ctdf = rmfield(k.ctdf, intersect(fieldnames(k.ctdf), {'lambda', 'lambdaGrid', 'K', 'gpiMode', 'varthetaDays', ...
        'useGPU', 'ckptEvery'}));
end
if isfield(k, 'data')
    k.data = rmfield(k.data, intersect(fieldnames(k.data), {'useParfor', 'chunkCols', 'blockEpisodes'}));
end
if isfield(k, 'plant')
    k.plant = rmfield(k.plant, intersect(fieldnames(k.plant), {'remainLife', 'newCapex', 'retrofitFrac', 'bookValueFrac'}));
end
if isfield(k, 'station')
    k.station = rmfield(k.station, intersect(fieldnames(k.station), {'capexRedPerKwFe', 'capexElPerKw', 'life'}));
end
if isfield(k, 'transport')
    k.transport = rmfield(k.transport, intersect(fieldnames(k.transport), {'uhvCostPerKwh', 'uhvCostPer1000km'}));
end
if isfield(p, 'exp')
    k.expSeeds = p.exp.seeds;
    k.expGT = [p.exp.gtStates, p.exp.gtValStates, p.exp.gtR, p.exp.gtSamples, p.exp.gtTcap, p.exp.exactW1Max, ...
        p.exp.warmup, p.exp.evalDays, p.exp.initSOC];
end
end

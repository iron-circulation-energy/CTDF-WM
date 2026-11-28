function files = Fig6Panels()
%FIG6PANELS Generate the four panels of main-text Fig. 6 separately (a technology-route map, b LCOS curves, c scenario heatmap, d storage portfolio), saving each to its own file.
%   Read existing national assessment results only; do not recompute. Output to results\paper\<timestamp>\figures\Fig6a—Fig6d (.pdf/.png/.fig).
%   Usage: Fig6Panels
root = setupPaths();
f = fullfile(root, 'results', 'main_progress_paper.mat');
L = load(f, 'pr');
pr = L.pr;
n = params_national();
R = load(fullfile(n.outDir, 'national_results.mat'), 'R');
R = R.R;
N = natLoadInputs(n);
S = plotStyle(pr.p);
outDir = fullfile(pr.p.exp.resultsRoot, 'paper', pr.stamp, 'figures');
if ~exist(outDir, 'dir'), mkdir(outDir); end
jobs = {'Fig6a', @(o) N03_routeMap(R, N, S, o); 'Fig6b', @(o) N04_lcosCurves(R, S, o); ...
        'Fig6c', @(o) N06_scenarioWinners(R, S, o); 'Fig6d', @(o) N09_portfolioMix(R, S, o)};
files = {};
for k = 1:size(jobs, 1)
    o = fullfile(outDir, jobs{k, 1});
    try
        jobs{k, 2}(o);
        files{end + 1} = [o, '.pdf']; %#ok<AGROW>
        fprintf('Generated %s\n', o);
    catch err
        warning('Fig6Panels:fail', 'Failed to generate %s: %s (%s, line %d)', jobs{k, 1}, err.message, err.stack(1).name, err.stack(1).line);
    end
end
end
